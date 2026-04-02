---
step: 5
title: Re-scan and Verify
status: passed
---

## Execution

```bash
terraform plan -out=tfplan
terraform show -json tfplan > plan.json
checkov -f plan.json --framework terraform_plan --compact
```

## Result

```
terraform_plan scan results:
Passed checks: 258, Failed checks: 26, Skipped checks: 0
```

Plan added 6 resources (up from 4 in the insecure version, due to added IAM role, policy attachment, and instance profile).

No failures for any `ec2-runner.tf` resource:
- `aws_instance.runner` — all checks pass
- `aws_security_group.runner` — all checks pass
- `aws_vpc_security_group_egress_rule.runner_egress` — all checks pass
- `aws_iam_role.runner_instance` — all checks pass
- `aws_iam_role_policy_attachment.runner_ssm` — all checks pass
- `aws_iam_instance_profile.runner` — all checks pass

All 26 remaining failures are pre-existing resources unrelated to `ec2-runner.tf`:

| Resource(s) | File |
| ----------- | ---- |
| `aws_cloudwatch_log_group.vpc_flow_logs` | `vpc.tf` |
| `aws_ecr_repository.hotel_app` | `ecr.tf` |
| `aws_iam_role_policy.gitlab_ci_ecr`, `aws_iam_role_policy.vpc_flow_logs` | `iam.tf` |
| `aws_instance.gitlab` | `ec2-gitlab.tf` |
| `aws_security_group.gitlab` | `vpc.tf` |
| `aws_subnet.public[0/1]` | `vpc.tf` |
| `aws_vpc_security_group_ingress_rule.gitlab_http/ssh` | `vpc.tf` |
| `module.aws_load_balancer_controller_irsa.*` | `eks.tf` |
| `module.eks.aws_cloudwatch_log_group.*` | `eks.tf` |
| `module.eks.aws_eks_cluster.*` | `eks.tf` |
| `module.eks.aws_security_group.*` | `eks.tf` |
| `aws_vpc.main` | `vpc.tf` |

## Issue

The guide states: *"All checks should now pass."*

This is incorrect. Pre-existing Checkov findings from Module 0 infrastructure (DynamoDB, ECR, VPC, IAM, EKS) will always be present and are not in scope for this module.

## Required Fix

Change the guide's statement to:

> "All checks for the `ec2-runner.tf` resources should now pass. The remaining failures are pre-existing findings from other infrastructure files introduced in Module 0 and are out of scope for this module."
