---
step: 3h
title: S3 Remote Backend (Production Recommendation)
status: passed
---

## Execution

Reviewed `infra/provider.tf`. The S3 backend block is present but commented out. Local state is used for this training environment.

## Current State

```hcl
# Using local state for simplicity. For production, use an S3 backend:
# backend "s3" {
#   bucket         = "gitlab-kiro-terraform-state"
#   key            = "infra/terraform.tfstate"
#   region         = "ap-southeast-1"
#   dynamodb_table = "terraform-lock"
#   encrypt        = true
# }
```

## Decision

Local state is kept. This step is informational for the training context.

## Result

No changes needed for the workshop environment.

## Guide Update

The original guide showed the backend block as a required step with incorrect values (`region = "us-east-1"`, `bucket = "terraform-state-restaurant-api"`). It also omitted the prerequisites that make enabling the backend possible:

1. The S3 bucket must be created before `terraform init` can use it
2. The DynamoDB lock table must exist before state locking works
3. Switching from local to remote state requires `terraform init -migrate-state` — it does not happen automatically

The guide has been corrected to:
- Use the correct region (`ap-southeast-1`) and bucket name (`gitlab-kiro-terraform-state`)
- Show the AWS CLI commands to pre-create the bucket and DynamoDB table
- Include the `terraform init -migrate-state` step
- Explicitly mark this step as skippable during the workshop
