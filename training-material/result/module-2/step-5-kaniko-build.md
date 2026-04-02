# Step 5: Replace docker:dind Build with Kaniko

## Status: need update

## Issue

The module guide shows:

```yaml
app:build:
  script:
    - /kaniko/executor
      --context $CI_PROJECT_DIR/training-material
      --dockerfile $CI_PROJECT_DIR/training-material/Dockerfile
      --tar-path image.tar
      --no-push
  artifacts:
    paths:
      - image.tar
    expire_in: 1 hour
```

The correct reference includes additional `--destination` flags and no `expire_in`:

```yaml
app:build:
  script:
    - /kaniko/executor
      --context $CI_PROJECT_DIR/working-sample
      --dockerfile $CI_PROJECT_DIR/working-sample/Dockerfile
      --destination $ECR_REGISTRY/$ECR_REPO:$CI_COMMIT_SHORT_SHA
      --destination $ECR_REGISTRY/$ECR_REPO:latest
      --tar-path image.tar
      --no-push
  artifacts:
    paths:
      - image.tar
```

## Differences

1. Missing `--destination` flags for ECR registry tagging
2. `expire_in: 1 hour` is not in the correct reference

## Fix

Add `--destination` flags and remove `expire_in` from the module guide.
