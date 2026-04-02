---
step: 3f
title: Restrict EKS Public Endpoint CIDRs
status: passed
---

## Execution

Reviewed `infra/eks.tf` for the `endpoint_public_access_cidrs` setting.

## Finding

The EKS cluster exposed the Kubernetes API server to the entire internet:

```hcl
# BEFORE — insecure
endpoint_public_access_cidrs = ["0.0.0.0/0"]
```

## Fix Applied

Updated to use `var.allowed_cidr` (added in Step 3b):

```hcl
# AFTER
endpoint_public_access_cidrs = [var.allowed_cidr]
```

Set `allowed_cidr` to your VPN/office CIDR in `terraform.tfvars` before running `terraform apply`.

## Guide Update

The original guide used a raw `aws_eks_cluster` resource with a `vpc_config {}` block:

```hcl
resource "aws_eks_cluster" "main" {
  vpc_config {
    public_access_cidrs = [var.allowed_cidr]
  }
}
```

This codebase uses the `terraform-aws-modules/eks` module (v21), where `endpoint_public_access_cidrs` is a top-level module argument — not nested inside `vpc_config`. Applying the guide's code verbatim would create a second EKS cluster resource and conflict with the module.

The guide has been corrected to show the module argument syntax.
