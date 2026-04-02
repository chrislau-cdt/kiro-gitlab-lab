# Module 5: Container Build, Image Scan & Plan Analysis (60 min)

## Objective

Fix the Dockerfile, implement Kaniko build, and add Trivy image scanning.

## Prerequisites

- Module 4 completed

## Current State

The Dockerfile has the following flaws:

- **Uses `node:18` full image**: Large base image with many known CVEs
- **No multi-stage build**: Build dependencies are included in the final image
- **Runs as root**: No `USER` directive, container runs with root privileges
- **Copies everything**: No `.dockerignore`, includes tests and unnecessary files
- **Uses npm instead of bun**: Inconsistent with the project's runtime

## Steps

### Step 1: Fix the Dockerfile with Multi-Stage Build

Replace the existing Dockerfile with a secure multi-stage build:

```dockerfile
FROM oven/bun:1-alpine AS builder
WORKDIR /app
COPY package.json bun.lock* ./
RUN bun install --frozen-lockfile
COPY tsconfig.json ./
COPY src/ ./src/

FROM oven/bun:1-alpine
RUN addgroup -S appgroup && adduser -S appuser -G appgroup
WORKDIR /app
COPY --from=builder /app/node_modules ./node_modules
COPY --from=builder /app/package.json ./
COPY --from=builder /app/src ./src
USER appuser
EXPOSE 3000
CMD ["bun", "run", "src/index.ts"]
```

Key improvements:

- **Multi-stage build**: The `builder` stage installs dependencies and compiles; the final stage only contains runtime artifacts
- **Alpine base**: `oven/bun:1-alpine` is significantly smaller than `node:18`, reducing the attack surface
- **Non-root user**: `appuser` is created and used via the `USER` directive
- **Selective copy**: Only `node_modules`, `package.json`, and `src/` are copied to the final image
- **Frozen lockfile**: `--frozen-lockfile` ensures reproducible builds

### Step 2: Verify the Kaniko Build Job

The `app:build` job using Kaniko was configured in **Module 2, Step 5**. Verify that it is present and correct in `.gitlab-ci.yml`:

```yaml
app:build:
  stage: build
  image:
    name: gcr.io/kaniko-project/executor:latest
    entrypoint: [""]
  script:
    - /kaniko/executor
      --context $CI_PROJECT_DIR/training-material
      --dockerfile $CI_PROJECT_DIR/training-material/Dockerfile
      --destination $ECR_REGISTRY/$ECR_REPO:$CI_COMMIT_SHORT_SHA
      --destination $ECR_REGISTRY/$ECR_REPO:latest
      --tar-path image.tar
      --no-push
  artifacts:
    paths:
      - image.tar
    expire_in: 1 hour
  rules:
    - changes:
        - training-material/**
```

> **Important:** The `--destination` flags are required even though `--no-push` is used. They tag the image so that the `app:push-ecr` job in the `deploy` stage can reference and push the correct image to ECR. Omitting them produces an untagged image that cannot be pushed.

Why Kaniko over docker:dind:

- **No privileged mode**: Kaniko does not require Docker daemon privileges, eliminating a significant security risk
- **No Docker socket mounting**: Avoids exposing the host Docker daemon to the CI job
- **Rootless execution**: Builds containers without root-level access
- **Better caching**: Kaniko supports layer-level caching with remote registries

### Step 3: Verify and Update app:image-scan Job

The `app:image-scan` job already exists in `.gitlab-ci.yml`. Verify it is present and ensure `when: always` and `expire_in` are set on the artifacts block:

```yaml
app:image-scan:
  stage: image-scan
  image: aquasec/trivy:latest
  script:
    - trivy image --input image.tar
      --exit-code 1 --severity CRITICAL,HIGH
      --format json --output trivy-image-results.json
    - trivy image --input image.tar
      --format spdx-json --output sbom.json
  artifacts:
    paths:
      - trivy-image-results.json
      - sbom.json
    when: always
    expire_in: 1 week
  dependencies:
    - app:build
  rules:
    - changes:
        - training-material/**
```

Key details:

- `--input image.tar` scans the locally built image tarball (no registry push needed)
- `--exit-code 1` fails the pipeline if CRITICAL or HIGH vulnerabilities are found
- `--format spdx-json --output sbom.json` generates a Software Bill of Materials (SBOM) in SPDX format
- `dependencies: [app:build]` downloads the `image.tar` artifact from the build stage
- `when: always` on artifacts preserves results even when Trivy exits non-zero (i.e. when findings exist)

> **Note:** Use `dependencies` rather than `needs` here. Both download artifacts from `app:build`, but `dependencies` is appropriate for sequential stages and is consistent with the rest of the pipeline. Using `needs` in this context can cause unintended parallel execution behaviour.

### Step 4: Compare Image Sizes

Save the original Dockerfile before overwriting, then compare sizes:

```bash
# Keep a copy of the original for comparison
cp Dockerfile Dockerfile.old   # run before applying Step 1 changes

# After applying the new Dockerfile (Step 1):
docker build -t app-old -f Dockerfile.old .
docker images app-old --format "{{.Size}}"

docker build -t app-new -f Dockerfile .
docker images app-new --format "{{.Size}}"
```

Expected results (actual measured values):

| Image     | Base                | Approximate Size |
| --------- | ------------------- | ---------------- |
| `app-old` | `node:18`           | ~1.2 GB          |
| `app-new` | `oven/bun:1-alpine` | ~125 MB          |

The smaller image has:

- Fewer packages installed, reducing the number of potential CVEs
- Faster pull times in CI/CD and deployment
- Reduced storage costs in ECR

You can also compare the CVE counts using Docker:

```bash
# Scan old image
docker run --rm -v /var/run/docker.sock:/var/run/docker.sock \
  aquasec/trivy:latest image --severity CRITICAL,HIGH --format table app-old

# Scan new image
docker run --rm -v /var/run/docker.sock:/var/run/docker.sock \
  aquasec/trivy:latest image --severity CRITICAL,HIGH --format table app-new
```

The `node:18` image contains over 1000 CRITICAL and HIGH CVEs from system packages. The Alpine-based bun image reduces this to near zero at the OS and runtime layer.

> **Note:** After switching to the Alpine base, you may still see one remaining HIGH vulnerability from `lodash@4.17.20` (CVE-2021-23337, command injection via template). This comes from the application's `package.json`, not the base image. Fix it by upgrading to `lodash@4.17.21` in `package.json`. Application-level dependency CVEs are independent of the base image and will still cause Trivy to exit with code 1 in CI until resolved.

## Verification

- [ ] Docker build succeeds with the new multi-stage Dockerfile
- [ ] Image runs as non-root (`USER appuser`)
- [ ] Image size is significantly reduced compared to `node:18`
- [ ] Trivy image scan runs with reduced CVE count
- [ ] Kaniko build job is configured in `.gitlab-ci.yml`
- [ ] `app:image-scan` job is defined in the `image-scan` stage
- [ ] SBOM artifact (`sbom.json`) is generated
- [ ] `app:image-scan` depends on `app:build` via `dependencies`
- [ ] `when: always` is set on `app:image-scan` artifacts

## Reference

See `../../working-sample/Dockerfile` and `../../working-sample/.gitlab-ci.yml` for the complete working implementation.
