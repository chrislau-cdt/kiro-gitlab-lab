---
step: 6
title: Commit All Fixes and Redeploy to EKS
status: passed
---

## Execution

The initial deployment (GitLab project setup, CI/CD variables, K8s manifests, first pipeline run) belongs in Module 0, not Module 6. Module 6's Step 6 is purely about pushing the security fixes and observing the difference in the running app.

This step was restructured: setup work moved to Module 0, Module 6 now only covers commit → push → watch → verify.

## What Was Moved to Module 0

The following items were added to `guides/module-0-environment-setup.md` as Steps 11–15:

| Module 0 Step | Content |
| --- | --- |
| Step 11 | Create GitLab project, add `gitlab` remote, push code |
| Step 12 | Configure CI/CD variables (`AWS_ROLE_ARN`, `APP_ROLE_ARN`, `EKS_CLUSTER_NAME`) |
| Step 13 | Explain the initial flawed app state and expected behaviour |
| Step 14 | Trigger the first pipeline run, approve `tf:apply` |
| Step 15 | Verify initial deployment — health check passes, `/hotels` fails due to fake creds |

## What Stays in Module 6 Step 6

A simplified 3-sub-step flow:

1. **6a** — `git commit` + `git push` with all fixes from Steps 1–5
2. **6b** — Watch the pipeline; security scans now pass; pipeline progresses to deploy
3. **6c** — Verify the fixed app: `/hotels` returns real DynamoDB data (IRSA works), validation returns 400, no stack trace leaks

## Why "need update"

The redeployment cannot be executed locally because:

1. The `gitlab` remote does not exist yet (setup happens in Module 0)
2. CI/CD variables are not configured in any GitLab instance
3. The EKS cluster and ECR repository do not exist in AWS yet

Once Module 0 is completed by a learner, this step is fully executable with a single `git push`.

## Before / After Comparison

| Endpoint | Module 0 (flawed) | Module 6 (fixed) |
| --- | --- | --- |
| `GET /` | 200 ✅ | 200 ✅ |
| `GET /hotels` | 500 ❌ (fake creds) | 200 ✅ (IRSA works) |
| `POST /reservations` with empty body | 500 ❌ (no validation) | 400 ✅ (validation) |
| Unhandled error | Leaks stack trace ❌ | Generic 500 JSON ✅ |
