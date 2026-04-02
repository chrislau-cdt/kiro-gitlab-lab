---
step: 4
title: Run Checkov Locally
status: passed
---

## Execution

```bash
docker run --rm \
  -v /path/to/infra:/infra \
  bridgecrew/checkov:latest \
  -d /infra --framework terraform --compact
```

## Result

```
terraform scan results:
Passed checks: 93, Failed checks: 17, Skipped checks: 0
```

## Actual Failed Checks (12 unique check IDs)

| Check ID | Resource | Description |
|----------|----------|-------------|
| CKV_AWS_119 | aws_dynamodb_table.hotels/reservations | DynamoDB Tables not encrypted using a KMS CMK |
| CKV_AWS_260 | aws_vpc_security_group_ingress_rule.gitlab_http | Security group allows ingress from 0.0.0.0/0 to port 80 |
| CKV_AWS_24 | aws_vpc_security_group_ingress_rule.gitlab_ssh | Security group allows ingress from 0.0.0.0/0 to port 22 |
| CKV_AWS_136 | aws_ecr_repository.hotel_app | ECR repository not encrypted using KMS |
| CKV_AWS_135 | aws_instance.gitlab | EC2 instance is not EBS optimized |
| CKV_AWS_130 | aws_subnet.public[0/1] | VPC subnets assign public IP by default |
| CKV_AWS_158 | aws_cloudwatch_log_group.vpc_flow_logs | CloudWatch Log Group not encrypted by KMS |
| CKV_AWS_338 | aws_cloudwatch_log_group.vpc_flow_logs | CloudWatch log group does not retain logs for at least 1 year |
| CKV_AWS_355 | aws_iam_role_policy.gitlab_ci_ecr/vpc_flow_logs | IAM policy allows "*" as resource for restrictable actions |
| CKV_AWS_290 | aws_iam_role_policy.gitlab_ci_ecr/vpc_flow_logs | IAM policy allows write access without constraints |
| CKV2_AWS_12 | aws_vpc.main | Default security group does not restrict all traffic |
| CKV_TF_1 | eks / aws_load_balancer_controller_irsa | Terraform module sources do not use a commit hash |

## Fix Applied

The guide's Step 4 expected findings table has been replaced with the actual Checkov output above.

The following inaccurate entries from the original guide were removed:

| Removed Check | Reason |
|---------------|--------|
| CKV_AWS_9 | Not a real Checkov check ID; PITR check is CKV_AWS_28 (and it passes — PITR is enabled) |
| CKV2_AWS_11 | Not failing — VPC flow logging IS enabled in the current infra |
| CKV_AWS_79 | Not failing — IMDSv2 is configured correctly |
| CKV_AWS_8 | Not failing — EBS encryption check passes |
| CKV_AWS_163 | Not failing — ECR scan on push is enabled |
| CKV_AWS_39 | Not failing — EKS public endpoint check passes |
| CKV_AWS_S3 | Not a valid Checkov check ID |
| CKV_AWS_136 (old description) | Description was "ECR image tags are mutable" — wrong. CKV_AWS_136 checks KMS encryption. Corrected. |
| CKV_AWS_260 (old description) | Description was "ingress on all ports" — wrong. Corrected to port 80. |
