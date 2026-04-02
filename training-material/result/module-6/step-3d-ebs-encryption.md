---
step: 3d
title: Verify EBS Encryption Is Enabled
status: passed
---

## Execution

Reviewed `infra/ec2-gitlab.tf` for the `root_block_device` block on `aws_instance.gitlab`.

## Verification

Already present and correctly configured:

```hcl
root_block_device {
  volume_size = var.gitlab_volume_size
  volume_type = "gp3"
  encrypted   = true
}
```

`encrypted = true` encrypts the root EBS volume using the AWS-managed EBS key.

## Result

No changes needed. EBS encryption is already enabled.

## Guide Update

The original guide showed `kms_key_id = aws_kms_key.ebs.arn` — referencing a resource that does not exist. Following that example would produce a `Reference to undeclared resource` Terraform error.

The guide has been corrected to show only `encrypted = true`, with customer-managed KMS noted as an optional production upgrade.
