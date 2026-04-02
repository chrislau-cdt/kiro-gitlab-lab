---
step: 1
title: Add the Insecure EC2 Instance
status: passed
---

## Execution

Created `/infra/ec2-runner.tf` with the intentionally flawed configuration from the guide.

All resource references resolved successfully:
- `data.aws_ami.amazon_linux` — defined in `ec2-gitlab.tf`
- `aws_subnet.public[0]` — defined in `vpc.tf`
- `aws_vpc.main` — defined in `vpc.tf`
- `var.project_name` — defined in `variables.tf`

## Validation

```bash
terraform validate
```

```
Success! The configuration is valid.
```

## Result

File created without errors. `terraform validate` confirms all references are syntactically correct. The configuration is intentionally insecure as described in the guide — Terraform accepts it because it only checks syntax and API validity, not security posture.
