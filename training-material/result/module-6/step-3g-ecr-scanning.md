---
step: 3g
title: Verify ECR Has Immutable Tags and Image Scanning
status: passed
---

## Execution

Reviewed `infra/ecr.tf` for `aws_ecr_repository.hotel_app`.

## Verification

| Property | Expected | Actual | Result |
| --- | --- | --- | --- |
| Immutable tags | `IMMUTABLE` | `IMMUTABLE` | ✅ |
| Scan on push | `scan_on_push = true` | `scan_on_push = true` | ✅ |
| Encryption at rest | `AES256` or `KMS` | `AES256` | ✅ |

All three properties are correctly configured. `AES256` uses the AWS-managed ECR encryption key and satisfies Checkov.

## Result

No changes needed.

## Guide Update

The original guide had two errors:

1. **Wrong repository name**: Used `name = "restaurant-api"` — the actual resource uses `"${var.project_name}-hotel-reservation-app"`. This would create a new unrelated repository.
2. **Non-existent KMS resource**: Showed `kms_key = aws_kms_key.ecr.arn` which does not exist in this codebase, causing a `Reference to undeclared resource` error.

The guide has been corrected to show `encryption_type = "AES256"` matching the actual configuration, with customer-managed KMS noted as an optional production upgrade.
