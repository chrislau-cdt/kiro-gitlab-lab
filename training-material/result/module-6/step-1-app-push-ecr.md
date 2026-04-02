---
step: 1
title: Fix app:push-ecr Job — needs vs dependencies
status: passed
---

## Execution

Reviewed the `app:push-ecr` job in `.gitlab-ci.yml`.

## Finding

The OIDC authentication block (`id_tokens`) was already present from a prior commit. The actual flaw was in the pipeline dependency keyword:

```yaml
# BEFORE — dependencies only downloads artifacts, does not gate execution
dependencies:
  - app:build
```

`dependencies` downloads artifacts from the listed job but does not enforce execution order in the DAG. This means `app:push-ecr` can start even if `app:image-scan` has not run or has failed — a CRITICAL finding in the image scan would not block the ECR push.

## Fix Applied

Changed to `needs: [app:image-scan]`:

```yaml
# AFTER — push is blocked until image scan passes
needs:
  - app:image-scan
rules:
  - changes:
      - training-material/**
```

`needs` creates a hard DAG dependency. `app:push-ecr` will not start until `app:image-scan` completes successfully, ensuring no image with CRITICAL/HIGH vulnerabilities can reach ECR.

## Guide Update

The guide was updated to:
- Correctly identify the flaw as `dependencies` vs `needs` rather than "replace the whole job"
- Note that OIDC may already be in place and show it as a secondary check
- Explain the semantic difference between `dependencies` and `needs`
