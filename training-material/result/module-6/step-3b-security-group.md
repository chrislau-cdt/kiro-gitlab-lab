---
step: 3b
title: Restrict EC2 Security Group to Specific CIDRs
status: passed
---

## Execution

Reviewed `infra/ec2-gitlab.tf`. All three ingress rules used `cidr_ipv4 = "0.0.0.0/0"`, exposing SSH, HTTP, and HTTPS to the entire internet.

## Fix Applied

**Step 1 — Added variables to `infra/variables.tf`:**

```hcl
variable "allowed_cidr" {
  description = "CIDR block allowed to access HTTP/HTTPS on GitLab and EKS"
  type        = string
  default     = "0.0.0.0/0"
}

variable "admin_cidr" {
  description = "CIDR block allowed SSH access to the GitLab EC2 instance"
  type        = string
  default     = "0.0.0.0/0"
}
```

**Step 2 — Updated ingress rules in `infra/ec2-gitlab.tf`:**

```hcl
resource "aws_vpc_security_group_ingress_rule" "gitlab_ssh" {
  description = "SSH from admin CIDR"
  cidr_ipv4   = var.admin_cidr
}
resource "aws_vpc_security_group_ingress_rule" "gitlab_http" {
  description = "HTTP from allowed CIDR"
  cidr_ipv4   = var.allowed_cidr
}
resource "aws_vpc_security_group_ingress_rule" "gitlab_https" {
  description = "HTTPS from allowed CIDR"
  cidr_ipv4   = var.allowed_cidr
}
```

Defaults remain `"0.0.0.0/0"` — students must set their actual IP ranges in `terraform.tfvars`.

## Guide Update

The original guide used an `aws_security_group` resource with inline `ingress {}` blocks — a different resource type from what this codebase uses. Applying the guide's code verbatim would create a duplicate security group resource and would not update the existing rules.

The guide has been corrected to use the `aws_vpc_security_group_ingress_rule` resources that match the existing `infra/ec2-gitlab.tf` structure. Variable declarations and a `terraform.tfvars` example were also added, since the guide referenced `var.allowed_cidr` and `var.admin_cidr` without showing where they come from.
