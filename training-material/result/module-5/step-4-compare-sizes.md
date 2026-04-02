---
step: 4
title: Compare Image Sizes
status: passed
---

## Execution

Built both images and compared sizes and CVE counts using Trivy (`aquasec/trivy:0.58.1` via Docker).

```bash
docker build -t app-old -f Dockerfile.old .
docker build -t app-new -f Dockerfile .

docker images app-old --format "{{.Size}}"   # 1.19GB
docker images app-new --format "{{.Size}}"   # 124MB
```

## Image Size Results

| Image     | Base                | Actual Size | Guide Estimate (before fix) |
| --------- | ------------------- | ----------- | --------------------------- |
| `app-old` | `node:18`           | **1.19 GB** | ~900 MB                     |
| `app-new` | `oven/bun:1-alpine` | **124 MB**  | ~150 MB                     |

Size reduction: **~90%** (1.19 GB → 124 MB).

## CVE Scan Results

| Image     | CRITICAL | HIGH | Total |
| --------- | -------- | ---- | ----- |
| `app-old` | 180      | 941  | 1121  |
| `app-new` | 0        | 1    | 1     |

The single remaining HIGH CVE in `app-new` is from an application dependency:

| Library  | CVE            | Severity | Installed | Fixed   | Description                         |
| -------- | -------------- | -------- | --------- | ------- | ----------------------------------- |
| `lodash` | CVE-2021-23337 | HIGH     | 4.17.20   | 4.17.21 | Command injection via template      |

This CVE comes from `lodash` pinned at `4.17.20` in `package.json`. It is unrelated to the base image and will cause Trivy to exit with code 1 in CI until upgraded to `4.17.21`.

## Issues Found and Fixed

### 1. Size estimates were inaccurate

Guide stated ~900 MB for `node:18` and ~150 MB for `oven/bun:1-alpine`. Actual values are 1.19 GB and 124 MB respectively. Guide updated to ~1.2 GB and ~125 MB.

### 2. Trivy scan commands assumed local install

Guide's scan commands used `trivy image app-old` assuming Trivy is installed locally. Trivy is not in the project's toolchain — the correct approach is to run it via Docker. Guide updated to use the Docker invocation.

### 3. No mention of the remaining lodash CVE

The guide implied the new image would have "significantly fewer" CVEs without warning that application-level dependency CVEs remain. Students would see Trivy exit with code 1 in CI with no explanation. Guide updated with a note about CVE-2021-23337 and the fix (`lodash@4.17.21`).

### 4. `Dockerfile.old` not created before overwriting

The guide instructed students to build from `Dockerfile.old` but never told them to save the original Dockerfile before Step 1 overwrites it. Guide updated to add `cp Dockerfile Dockerfile.old` before applying Step 1 changes.

## Actions Taken

### `guides/module-5-build-scan.md` Step 4 updated

- Size estimates corrected to ~1.2 GB (old) and ~125 MB (new)
- Scan commands changed to use `docker run aquasec/trivy:latest` instead of bare `trivy` binary
- Added note about the lodash CVE and how to fix it (`lodash@4.17.21`)
- Added `cp Dockerfile Dockerfile.old` instruction before the build commands
