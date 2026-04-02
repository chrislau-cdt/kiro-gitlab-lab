---
step: 3c
title: Verify IMDSv2 Is Enforced on EC2
status: passed
---

## Execution

Reviewed `infra/ec2-gitlab.tf` for the `metadata_options` block on `aws_instance.gitlab`.

## Verification

Already present and correctly configured:

```hcl
metadata_options {
  http_endpoint               = "enabled"
  http_tokens                 = "required"
  http_put_response_hop_limit = 1
  instance_metadata_tags      = "enabled"
}
```

`http_tokens = "required"` enforces IMDSv2 on all metadata requests. The existing config also includes `instance_metadata_tags = "enabled"` (not in the guide) which allows reading EC2 tags via the metadata endpoint.

## Result

No changes needed. IMDSv2 is already enforced.

## Guide Update

The guide was updated from "add this block" to "verify it is present, add if missing" to match the actual state. The guide example also now includes `instance_metadata_tags = "enabled"` to match what's in the codebase.
