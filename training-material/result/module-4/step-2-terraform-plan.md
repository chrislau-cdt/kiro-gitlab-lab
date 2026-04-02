---
step: 2
title: Run Terraform Plan
status: passed

---

## Execution

```bash
cd infra
terraform plan -out=tfplan
terraform show -json tfplan > plan.json
```

## Result

```
Plan: 4 to add, 0 to change, 0 to destroy.

Saved the plan to: tfplan
```

The plan succeeded and outputted `tfplan` binary and `plan.json` (766 KB). The 4 resources being added are:
- `aws_instance.runner`
- `aws_security_group.runner`
- `aws_security_group_rule.runner_all_ingress`
- `aws_security_group_rule.runner_egress`

## Notes

- Active AWS credentials were available (Module 0 infra is deployed). The guide's statement *"The plan should succeed"* is accurate when credentials are valid.
- The guide should mention that valid AWS credentials are required. Students with expired sessions will get an `ExpiredToken` error and need to re-authenticate before proceeding.
- As a credential-free alternative, `checkov -d ./infra --framework terraform` can catch most issues directly from source without needing a plan.
