---
step: 2
title: Verify Kaniko Build Job
status: passed
---

## Execution

Compared the guide's `app:build` YAML against the existing `.gitlab-ci.yml` and identified two issues.

## Issues Found

### 1. Guide omitted `--destination` flags

The guide's snippet was missing the `--destination` flags:

```yaml
# Guide (before fix) — missing destination flags
  script:
    - /kaniko/executor
      --context $CI_PROJECT_DIR/training-material
      --dockerfile $CI_PROJECT_DIR/training-material/Dockerfile
      --tar-path image.tar
      --no-push
```

The actual `.gitlab-ci.yml` correctly includes them:

```yaml
# Actual job in .gitlab-ci.yml
  script:
    - /kaniko/executor
      --context $CI_PROJECT_DIR/training-material
      --dockerfile $CI_PROJECT_DIR/training-material/Dockerfile
      --destination $ECR_REGISTRY/$ECR_REPO:$CI_COMMIT_SHORT_SHA
      --destination $ECR_REGISTRY/$ECR_REPO:latest
      --tar-path image.tar
      --no-push
```

The `--destination` flags are required even with `--no-push` because they embed the target registry tag into `image.tar`. Without them, `app:push-ecr` in the deploy stage cannot push the image.

### 2. Step framing was misleading

The guide said "Remove the existing docker:dind build job and replace it with Kaniko." The pipeline never had a `docker:dind` job — Kaniko was set up in **Module 2, Step 5**. Students would find no `docker:dind` job to remove.

## Actions Taken

### `guides/module-5-build-scan.md` — Step 2 rewritten

- Title changed from "Replace docker:dind Build with Kaniko" to "Verify the Kaniko Build Job"
- Step reframed as a verification of the job set up in Module 2
- Added `--destination` flags to the YAML example
- Added a note explaining why `--destination` is needed even with `--no-push`

### `guides/module-2-gitlab-ci.md` — Step 5 updated

- Added a note explaining the `--destination` flags' role in the push stage
- Added a module dependency note: "This job is the foundation for Module 5, Step 2 — ensure this configuration is complete before proceeding to Module 5"
