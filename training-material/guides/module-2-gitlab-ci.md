# Module 2: GitLab CI Workflow Definition (60 min)

## Objective

Design and implement a dual-track GitLab CI pipeline with proper security practices, OIDC authentication, and Kaniko-based container builds.

## Prerequisites

- Module 1 completed

## Introduction: Dual-Track Pipeline Design

This project has two independent codebases that deploy separately:

- **Application track** (`training-material/`) — TypeScript API → Docker image → ECR → EKS
- **Terraform track** (`infra/`) — HCL configs → plan → apply → AWS infrastructure

A well-designed CI pipeline runs these tracks in parallel using path-based triggers — app changes don't trigger Terraform jobs and vice versa. Both tracks share the same security principles:

- **No static AWS credentials** — use OIDC federation with short-lived STS tokens
- **No privileged containers** — use Kaniko instead of docker:dind
- **Manual gates for destructive actions** — `terraform apply` requires human approval
- **Artifacts flow between stages** — plan files, image tarballs, and scan reports are passed downstream

The pipeline stages flow like this:

```
security-scan → test → build → image-scan → deploy
```

In this module, you'll fix the flawed `.gitlab-ci.yml` to implement this design.

## Current State

Open `training-material/.gitlab-ci.yml` and review it. The file has these flaws:

| Lines | Flaw |
|-------|------|
| 2–5 | Missing `security-scan` and `image-scan` stages |
| 12–13 | Hardcoded AWS credentials (your Module 1 secret-scanner should have flagged these) |
| 30–43 | Uses `docker:dind` instead of Kaniko (requires privileged mode) |
| 47–55 | `app:deploy` uses static credentials, no OIDC |
| 92–104 | `tf:plan` doesn't export plan as JSON for Checkov |
| 108–119 | `tf:apply` uses `-auto-approve` with no manual gate |

## Steps

### Step 1: Add Missing Stages (line 2–5)

The pipeline only has `test`, `build`, `deploy`. Replace the `stages` block at the top:

```yaml
# BEFORE (line 2–5):
stages:
  - test
  - build
  - deploy

# AFTER:
stages:
  - security-scan
  - test
  - build
  - image-scan
  - deploy
```

### Step 2: Remove Hardcoded AWS Credentials (line 7–13)

In Module 1, your secret-scanner hook should have flagged `AKIAIOSFODNN7EXAMPLE` in this file. Now fix it — remove the hardcoded keys from the `variables` block and keep only the legitimate variables:

```yaml
# BEFORE (line 7–13):
variables:
  AWS_REGION: "ap-southeast-1"
  ECR_REGISTRY: "${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"
  ECR_REPO: "gitlab-kiro-hotel-reservation-app"
  # FLAW: Using hardcoded credentials instead of OIDC
  AWS_ACCESS_KEY_ID: "AKIAIOSFODNN7EXAMPLE"
  AWS_SECRET_ACCESS_KEY: "wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY"

# AFTER:
variables:
  AWS_REGION: "ap-southeast-1"
  ECR_REGISTRY: "${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"
  ECR_REPO: "gitlab-kiro-hotel-reservation-app"
```

`AWS_ACCOUNT_ID` and `AWS_ROLE_ARN` come from GitLab CI/CD variables (configured in Module 0, Step 12). They are never hardcoded in the YAML.

### Step 3: Add OIDC id_tokens Configuration

Jobs that need AWS access must request an OIDC token. Add this block to each AWS-accessing job (`app:push-ecr`, `tf:plan`, `tf:apply`):

```yaml
id_tokens:
  AWS_OIDC_TOKEN:
    aud: https://gitlab.example.com
```

> **Note:** The `aud` value must match your GitLab URL. If you used the setup script, this was updated automatically. If you set up manually, replace `https://gitlab.example.com` with your actual GitLab URL (e.g. `https://184.32.248.241`).

You can see a working example already in the file — the `app:deploy-eks` job (line 60–62) already has this configured correctly.

### Step 4: Add Assume-Role-with-Web-Identity Script

Each AWS-accessing job needs to exchange the OIDC token for temporary AWS credentials. Add this as the first line in the `script` block of `app:push-ecr`, `tf:plan`, and `tf:apply`:

```yaml
script:
  - >
    export $(printf "AWS_ACCESS_KEY_ID=%s AWS_SECRET_ACCESS_KEY=%s AWS_SESSION_TOKEN=%s"
    $(aws sts assume-role-with-web-identity
    --role-arn $AWS_ROLE_ARN
    --role-session-name "gitlab-${CI_JOB_ID}"
    --web-identity-token $AWS_OIDC_TOKEN
    --query "Credentials.[AccessKeyId,SecretAccessKey,SessionToken]"
    --output text))
```

Again, `app:deploy-eks` (line 68–75) already demonstrates this pattern — use it as a reference.

### Step 5: Replace docker:dind Build with Kaniko (line 30–43)

Replace the entire `app:build` job. The old version uses `docker:dind` which requires privileged mode — a security risk in CI.

```yaml
# BEFORE (line 30–43):
app:build:
  stage: build
  image: docker:latest
  services:
    - docker:dind
  script:
    - docker build -t hotel-app:$CI_COMMIT_SHORT_SHA ./training-material
    - docker save hotel-app:$CI_COMMIT_SHORT_SHA -o image.tar
  artifacts:
    paths:
      - image.tar
  rules:
    - changes: ["training-material/**"]

# AFTER:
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
  rules:
    - changes:
        - training-material/**
```

> **Note:** The `--destination` flags are required even with `--no-push`. They tag the image inside the tarball so `app:push-ecr` can push it without rebuilding.

### Step 6: Add Path-Based Triggering Rules

Most jobs already have `rules: changes`. Verify that every job has the correct path filter:

- Application jobs → `changes: ["training-material/**"]`
- Terraform jobs → `changes: ["infra/**"]`

This prevents app changes from triggering Terraform jobs and vice versa.

### Step 7: Fix tf:apply with Manual Approval (line 108–119)

Replace the entire `tf:apply` job:

```yaml
# BEFORE (line 108–119):
tf:apply:
  stage: deploy
  image: hashicorp/terraform:1.9
  # FLAW: No manual approval gate
  # FLAW: No environment protection
  script:
    - cd infra
    - terraform init
    - terraform apply -auto-approve
    # FLAW: Using -auto-approve instead of the plan file
  rules:
    - changes: ["infra/**"]

# AFTER:
tf:apply:
  stage: deploy
  image: hashicorp/terraform:1.9
  when: manual
  environment: production
  id_tokens:
    AWS_OIDC_TOKEN:
      aud: https://gitlab.example.com
  script:
    - >
      export $(printf "AWS_ACCESS_KEY_ID=%s AWS_SECRET_ACCESS_KEY=%s AWS_SESSION_TOKEN=%s"
      $(aws sts assume-role-with-web-identity
      --role-arn $AWS_ROLE_ARN
      --role-session-name "gitlab-${CI_JOB_ID}"
      --web-identity-token $AWS_OIDC_TOKEN
      --query "Credentials.[AccessKeyId,SecretAccessKey,SessionToken]"
      --output text))
    - cd infra
    - terraform init
    - terraform apply tfplan
  dependencies:
    - tf:plan
  rules:
    - changes:
        - infra/**
```

Key changes:
- `when: manual` — requires clicking "Play" in GitLab UI
- `environment: production` — enables environment protection rules
- `terraform apply tfplan` — applies the exact reviewed plan, not a fresh one
- `dependencies: [tf:plan]` — downloads the plan artifact
- OIDC replaces static credentials

### Step 8: Fix tf:plan with OIDC and JSON Export (line 92–104)

Replace the entire `tf:plan` job to add OIDC auth and JSON export (needed for Checkov in Module 4):

```yaml
# BEFORE (line 92–104):
tf:plan:
  stage: test
  image: hashicorp/terraform:1.9
  script:
    - cd infra
    - terraform init
    - terraform plan -out=tfplan
  artifacts:
    paths:
      - infra/tfplan
  rules:
    - changes: ["infra/**"]

# AFTER:
tf:plan:
  stage: test
  image: hashicorp/terraform:1.9
  id_tokens:
    AWS_OIDC_TOKEN:
      aud: https://gitlab.example.com
  script:
    - >
      export $(printf "AWS_ACCESS_KEY_ID=%s AWS_SECRET_ACCESS_KEY=%s AWS_SESSION_TOKEN=%s"
      $(aws sts assume-role-with-web-identity
      --role-arn $AWS_ROLE_ARN
      --role-session-name "gitlab-${CI_JOB_ID}"
      --web-identity-token $AWS_OIDC_TOKEN
      --query "Credentials.[AccessKeyId,SecretAccessKey,SessionToken]"
      --output text))
    - cd infra
    - terraform init
    - terraform plan -out=tfplan
    - terraform show -json tfplan > plan.json
  artifacts:
    paths:
      - infra/tfplan
      - infra/plan.json
  rules:
    - changes:
        - infra/**
```

Added: OIDC auth, and `terraform show -json` to produce `plan.json` for Checkov scanning in Module 4.

### Artifact Configuration Notes

Two artifact settings matter across the pipeline:

- **`expire_in`**: Optional on build outputs (`image.tar`, `tfplan`, `plan.json`). Set to `1 hour` if you want to keep storage bounded — downstream jobs consume these immediately.
- **`when: always`**: Required on any job that exits non-zero on findings (security scanners). Without it, GitLab discards artifacts on failure — meaning scan results are lost exactly when they're most needed. This applies to jobs added in Module 3.

## Verification

- [ ] Pipeline YAML validates in the GitLab pipeline editor (or via `gitlab-ci-lint`)
- [ ] All stages defined: `security-scan`, `test`, `build`, `image-scan`, `deploy`
- [ ] No hardcoded AWS credentials remain in the YAML
- [ ] OIDC `id_tokens` configured on `tf:plan`, `tf:apply`, and `app:push-ecr`
- [ ] Kaniko replaces docker:dind for `app:build`
- [ ] `tf:apply` requires manual approval and uses a saved plan file
- [ ] `tf:plan` exports `plan.json` for Checkov
- [ ] Path-based `rules:changes` in place for both tracks

## Reference

See `result/module-2/` for per-step validation notes.
