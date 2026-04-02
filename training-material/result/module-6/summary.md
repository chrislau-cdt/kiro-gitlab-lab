# Module 6 Summary

## Overall Result

All 16 steps completed. Guide has been fully corrected to match the actual codebase — all accuracy issues identified during execution have been resolved.

## Step Results

| Step | Title | Status | Notes |
| --- | --- | --- | --- |
| 1 | Fix app:push-ecr — needs vs dependencies | **passed** | `dependencies` → `needs: [app:image-scan]` |
| 2 | Verify tf:apply manual gate | **passed** | Already correct |
| 3a | Verify DynamoDB encryption | **passed** | Already enabled |
| 3b | Restrict EC2 security group CIDRs | **passed** | Added vars; updated ingress rules |
| 3c | Verify IMDSv2 | **passed** | Already enforced |
| 3d | Verify EBS encryption | **passed** | Already enabled |
| 3e | Verify VPC flow logs | **passed** | Already configured |
| 3f | Restrict EKS endpoint CIDRs | **passed** | `["0.0.0.0/0"]` → `[var.allowed_cidr]` |
| 3g | Verify ECR scanning/immutable tags | **passed** | Already correct |
| 3h | S3 remote backend | **passed** | Informational only; local state kept |
| 4a | Remove hardcoded credentials | **passed** | Removed fake keys; SDK credential chain |
| 4b | Add logger and error handler | **passed** | `app.onError()` + `logger()` (Hono) |
| 4c | Add input validation | **passed** | Validated all fields + hotel existence check |
| 4d | Remove unused lodash | **passed** | Removed — not imported anywhere |
| 5 | Pipeline review | **passed** | All stages connected, OIDC on all AWS jobs |
| 6 | Commit fixes and redeploy to EKS | **passed** | Guide correct; prereqs live in Module 0 |

## Files Changed

| File | Change |
| --- | --- |
| `training-material/.gitlab-ci.yml` | `app:push-ecr`: `dependencies` → `needs: [app:image-scan]`; added `app:deploy-eks` job |
| `infra/ec2-gitlab.tf` | Security group ingress restricted to `var.allowed_cidr` / `var.admin_cidr` |
| `infra/variables.tf` | Added `allowed_cidr` and `admin_cidr` variables |
| `infra/eks.tf` | `endpoint_public_access_cidrs` → `[var.allowed_cidr]` |
| `infra/iam.tf` | Added IRSA role + DynamoDB policy for app pods; added `hotel_app_role_arn` output |
| `training-material/src/db/dynamodb.ts` | Removed hardcoded credentials; SDK credential chain |
| `training-material/src/index.ts` | Added `logger()` middleware and `app.onError()` handler |
| `training-material/src/routes/reservations.ts` | Added input validation + hotel existence check |
| `training-material/package.json` | Removed unused `lodash@4.17.20` |
| `training-material/k8s/namespace.yaml` | New — `hotel-app` namespace |
| `training-material/k8s/serviceaccount.yaml` | New — ServiceAccount with `$APP_ROLE_ARN` IRSA annotation |
| `training-material/k8s/deployment.yaml` | New — 2 replicas, `serviceAccountName`, `imagePullPolicy: Always` |
| `training-material/k8s/service.yaml` | New — LoadBalancer service port 80→3001 |

## Guide Accuracy Issues Found and Fixed

| Issue | Steps Affected | Fix Applied |
| --- | --- | --- |
| KMS references to non-existent resources (`aws_kms_key.dynamodb`, `.ebs`, `.ecr`) | 3a, 3d, 3g | Replaced with `enabled = true` / `AES256`; KMS noted as optional production upgrade |
| Wrong security group resource type (`aws_security_group` inline vs `aws_vpc_security_group_ingress_rule`) | 3b | Updated to match the codebase resource style |
| Variables `allowed_cidr`/`admin_cidr` referenced but not defined | 3b | Added variable definitions and `terraform.tfvars` example to the guide |
| Wrong EKS resource structure (raw `aws_eks_cluster` vs Terraform module v21) | 3f | Updated to use module argument syntax |
| Wrong ECR repository name (`restaurant-api` vs project variable) | 3g | Corrected to `${var.project_name}-hotel-reservation-app` |
| Wrong CloudWatch log group resource name (`flow_logs` vs `vpc_flow_logs`) | 3e | Corrected to match `infra/vpc.tf` |
| Wrong retention period (90 vs 30 days) | 3e | Corrected to 30 days |
| S3 backend missing prerequisites and wrong region/bucket | 3h | Added bucket + DynamoDB table creation commands; correct region; `init -migrate-state` |
| Step 1 framed as "replace the whole job" when OIDC was already in place | 1 | Refocused on the actual flaw: `dependencies` vs `needs` |
| Steps 3c/3d framed as "add this" when already in place | 3c, 3d | Changed to "verify it is present, add if missing" |
| Express.js examples in a Hono application | 4b, 4c | Updated to Hono APIs (`app.onError()`, Hono route handlers) |
| No EKS deployment step — guide ended at ECR push | — | Added Step 6 covering commit, pipeline watch, and verification |
| GitLab project setup and initial deploy not covered | — | Added to Module 0 (Steps 11–15) |

## Security Posture After Module 6

- No hardcoded secrets in source code — SDK credential provider chain
- All AWS access via OIDC short-lived tokens (no stored credentials in CI)
- Infrastructure changes require manual human approval before apply
- Applied plan = reviewed plan (no `-auto-approve`)
- ECR push blocked until image scan passes (`needs` dependency)
- EC2 metadata protected by IMDSv2
- EBS and DynamoDB encrypted at rest (AWS-managed keys)
- VPC traffic logged to CloudWatch Logs
- ECR images immutable + scanned on every push
- Security groups and EKS endpoint restricted to known CIDRs
- API input validated before reaching the database
- Error handler prevents stack trace leaks in production
- Vulnerable dependency (lodash) removed
