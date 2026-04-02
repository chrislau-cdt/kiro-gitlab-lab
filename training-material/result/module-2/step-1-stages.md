# Step 1: Add Missing Stages

## Status: need update

## Issue

The module guide specifies:

```yaml
stages:
  - validate
  - security-scan
  - test
  - build
  - image-scan
  - deploy
```

The correct reference has no `validate` stage:

```yaml
stages:
  - security-scan
  - test
  - build
  - image-scan
  - deploy
```

## Fix

Remove `validate` from the stages list in the module guide.
