---
step: 3a
title: Verify DynamoDB Encryption and Point-in-Time Recovery
status: passed
---

## Execution

Reviewed `infra/dynamodb.tf` for both `aws_dynamodb_table.hotels` and `aws_dynamodb_table.reservations`.

## Verification

Both tables already have:

```hcl
server_side_encryption {
  enabled = true
}

point_in_time_recovery {
  enabled = true
}
```

`enabled = true` activates AWS-managed server-side encryption at rest. `point_in_time_recovery` enables continuous backups for restore to any second in the last 35 days.

## Result

No changes needed. Both tables are already correctly configured.

## Guide Update

The original guide showed `kms_key_arn = aws_kms_key.dynamodb.arn` — referencing a resource that does not exist in this codebase. Following that example would produce a `Reference to undeclared resource` Terraform error.

The guide has been corrected to use `enabled = true` only, with customer-managed KMS noted as an optional production upgrade requiring a separate `aws_kms_key` resource.
