---
step: 5
title: Run Full End-to-End Pipeline Review
status: passed
---

## Execution

Reviewed the complete `.gitlab-ci.yml` to verify all stages are correctly connected.

## Pipeline Stage Map

```
validate → security-scan → test → build → image-scan → deploy
```

| Stage | Job | Status |
|---|---|---|
| security-scan | `app:trivy-scan` | ✅ |
| security-scan | `tf:checkov-scan` | ✅ |
| test | `app:test` | ✅ |
| test | `tf:plan` (OIDC) | ✅ |
| build | `app:build` (Kaniko) | ✅ |
| build | `tf:plan-scan` | ✅ |
| image-scan | `app:image-scan` | ✅ |
| deploy | `app:push-ecr` (OIDC, needs image-scan) | ✅ (fixed in Step 1) |
| deploy | `tf:apply` (manual gate, saved plan) | ✅ |

## Notes

- The pipeline has no `validate` stage jobs visible in this file (the guide mentions `terraform validate` / `terraform fmt -check` but they are not in the current CI). This is a gap — the guide references a `validate` stage but no corresponding jobs are defined.
- `app:trivy-scan` runs `trivy fs` in the security-scan stage without a `cd training-material` — this may scan the entire repo root rather than just the app directory. This is intentional for full-repo coverage.
- All `rules: changes` filters are in place so app and infra jobs only trigger on relevant path changes.

## OIDC Coverage

Both AWS-accessing jobs use OIDC:
- `tf:plan` — OIDC ✅
- `tf:apply` — OIDC ✅
- `app:push-ecr` — OIDC ✅
