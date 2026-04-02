---
step: 4
title: Fix the Security Issues
status: passed
---

## Execution

Applied the fixed `ec2-runner.tf` from the guide, then ran `terraform validate`:

```bash
terraform validate
```

```
Success! The configuration is valid.
```

## Changes Applied

- Moved instance to private subnet (`aws_subnet.private[0]`) — no public IP
- Added explicit security group assignment (`vpc_security_group_ids`)
- Added IAM instance profile (created `aws_iam_role.runner_instance`, `aws_iam_instance_profile.runner`)
- Enabled EBS encryption (`encrypted = true`)
- Enforced IMDSv2 (`metadata_options` block with `http_tokens = "required"`)
- Enabled detailed monitoring (`monitoring = true`)
- Added `ebs_optimized = true`
- Security group now has a description and uses `name_prefix` with lifecycle
- Replaced wide-open `aws_security_group_rule.runner_all_ingress` with no ingress rules
- Replaced `aws_security_group_rule.runner_egress` with `aws_vpc_security_group_egress_rule` (different resource type)

## Issues Found in Guide

### 1. Missing `ebs_optimized = true`

CKV_AWS_135 ("Ensure that EC2 is EBS optimized") fails on the insecure config (Step 3), but the guide's fixed `aws_instance.runner` block does **not** include `ebs_optimized = true`. Without it, CKV_AWS_135 would still fail after applying the guide's fix verbatim.

The fix applied here adds `ebs_optimized = true` as required.

### 2. Broken code block formatting

The guide's Step 4 code opens a fenced `hcl` block for `aws_instance.runner` and closes it after that resource. All remaining resources (`aws_security_group`, `aws_vpc_security_group_egress_rule`, IAM resources) appear **outside any code fence** with broken indentation. This makes the step unparseable for copy-paste.

All resources should be in a single fenced `hcl` block.

### 3. Resource type change not explained

The guide replaces `aws_security_group_rule.runner_egress` with `aws_vpc_security_group_egress_rule.runner_egress` (a different Terraform resource type), but provides no explanation of why. Students may not understand that these are different resources and that the old `aws_security_group_rule` type is being removed, not just renamed.
