---
step: 2
title: Verify tf:apply Has a Manual Gate and Plan File
status: passed
---

## Execution

Reviewed the existing `tf:apply` job in `.gitlab-ci.yml` against all requirements.

## Verification

| Property | Expected | Actual | Result |
| --- | --- | --- | --- |
| Manual approval gate | `when: manual` | `when: manual` | ✅ |
| Environment protection | `environment: production` | `environment: production` | ✅ |
| OIDC authentication | `id_tokens: AWS_OIDC_TOKEN` | `id_tokens: AWS_OIDC_TOKEN` | ✅ |
| Saved plan file | `terraform apply tfplan` | `terraform apply tfplan` | ✅ |
| Plan artifact dependency | `dependencies: [tf:plan]` | `dependencies: [tf:plan]` | ✅ |
| No `-auto-approve` flag | Not present | Not present | ✅ |

## Result

All properties are already in place. No changes needed.

## Guide Update

The guide was updated from "replace the auto-approve deployment" to "verify all properties are present" — the framing now matches reality. A verification table was added so students know exactly what to check.
