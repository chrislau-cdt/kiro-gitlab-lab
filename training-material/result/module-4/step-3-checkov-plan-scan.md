---
step: 3
title: Scan the Plan with Checkov
status: passed
---

## Execution

```bash
checkov -f plan.json --framework terraform_plan --compact
```

Run via Docker (checkov v3.2.513):

```bash
docker run --rm \
  -v /path/to/infra:/infra \
  bridgecrew/checkov:latest \
  -f /infra/plan.json --framework terraform_plan --compact
```

## Result

```
terraform_plan scan results:
Passed checks: 250, Failed checks: 32, Skipped checks: 0
```

Failures for `ec2-runner.tf` resources specifically:

| Check ID    | Resource                    | Description                                              |
| ----------- | --------------------------- | -------------------------------------------------------- |
| CKV_AWS_79  | aws_instance.runner         | IMDSv2 not enforced (IMDS v1 still accessible)          |
| CKV_AWS_88  | aws_instance.runner         | EC2 instance should not have a public IP                 |
| CKV_AWS_126 | aws_instance.runner         | Detailed monitoring is not enabled                       |
| CKV_AWS_135 | aws_instance.runner         | EC2 instance is not EBS optimized                        |
| CKV2_AWS_41 | aws_instance.runner         | No IAM role attached to EC2 instance                     |
| CKV2_AWS_5  | aws_security_group.runner   | Security group not attached to any resource              |

## Issues with Guide's Expected Findings Table

| Guide Entry  | Actual Outcome | Problem |
|---|---|---|
| CKV_AWS_8    | **Not fired** | CKV_AWS_8 checks `aws_launch_configuration`, not `aws_instance`. EBS root block encryption is not evaluated by this check. |
| CKV_AWS_23   | **Passes** for runner SG | In plan scan context, `aws_security_group.runner` with no description still passes CKV_AWS_23. Behavior differs from a source-only scan. |
| CKV_AWS_260  | **Passes** for runner rule | CKV_AWS_260 evaluates `aws_vpc_security_group_ingress_rule`, not `aws_security_group_rule`. The runner uses `aws_security_group_rule` so the check doesn't apply. Additionally, the guide describes this check as "ingress from 0.0.0.0/0 to all ports" — but the actual check description is "ingress from 0.0.0.0:0 to port 80" specifically. |

Checks found that are **missing from the guide's table**:
- **CKV_AWS_88** — EC2 instance should not have a public IP (`associate_public_ip_address = true`)
- **CKV2_AWS_41** — No IAM role attached to the instance
- **CKV2_AWS_5** — Security group not attached to any resource (plan-time evaluation)

## Required Fix

Replace the guide's expected findings table with the actual results above. Remove CKV_AWS_8 (wrong resource type). Correct CKV_AWS_260's description to "ingress to port 80" and note it only applies to `aws_vpc_security_group_ingress_rule` resources. Add missing checks CKV_AWS_88, CKV2_AWS_41, and CKV2_AWS_5.
