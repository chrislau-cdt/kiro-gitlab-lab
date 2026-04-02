# Step 8: Add Artifact Passing Between Stages

## Status: need update

## Issue

The module guide shows `tf:plan` at `stage: build`:

```yaml
tf:plan:
  stage: build
```

The correct reference has `tf:plan` at `stage: test`:

```yaml
tf:plan:
  stage: test
```

Also the module guide includes `expire_in: 1 hour` on `tf:plan` artifacts, but the correct reference does not.

The module guide is also missing `id_tokens` and the OIDC auth script in the `tf:plan` job.

## Fix

1. Change `tf:plan` stage from `build` to `test`
2. Remove `expire_in: 1 hour`
3. Add `id_tokens` and assume-role script to `tf:plan`
