# Module 4 Validation Summary

Executed: 2026-04-01
Checkov version: 3.2.513
Terraform version: 1.14.8

| Step | Description            | Status |
| ---- | ---------------------- | ------ |
| 1    | Add Insecure EC2       | passed |
| 2    | Run Terraform Plan     | passed |
| 3    | Scan Plan with Checkov | passed |
| 4    | Fix Security Issues    | passed |
| 5    | Re-scan and Verify     | passed |
| 6    | Add to CI Pipeline     | passed |

---

## Changes Applied to Guide

### Step 2 — Added credentials note

Added a note that valid AWS credentials are required and suggested `checkov -d ./infra --framework terraform` as a credential-free fallback.

### Step 3 — Corrected expected findings table

Replaced the inaccurate findings table with the actual Checkov results from a `terraform_plan` scan:

- Removed **CKV_AWS_8** (targets `aws_launch_configuration`, not `aws_instance`)
- Removed **CKV_AWS_23** (passes for runner SG in plan scan context)
- Removed **CKV_AWS_260** (only evaluates `aws_vpc_security_group_ingress_rule`, not `aws_security_group_rule`)
- Added **CKV_AWS_88** — EC2 should not have a public IP
- Added **CKV2_AWS_41** — No IAM role attached to instance
- Added **CKV2_AWS_5** — Security group not attached to any resource

Added a note that pre-existing findings from Module 0 infrastructure will appear and are out of scope.

### Step 4 — Fixed code and added missing attribute

- Added `ebs_optimized = true` to the fixed `aws_instance.runner` block (required to resolve CKV_AWS_135)
- Placed all resources in a single fenced `hcl` code block (previously broken — resources after `aws_instance` were outside any code fence)
- Added explanation for the `aws_security_group_rule` → `aws_vpc_security_group_egress_rule` resource type change

### Step 5 — Corrected "all checks pass" claim

Changed guide statement from "All checks should now pass" to "All checks for the `ec2-runner.tf` resources should now pass" — pre-existing findings from other infra files remain and are expected.

### Step 6 — Removed duplicate `tf:plan`, fixed `dependencies`, added `when: always`

- Removed `tf:plan` from Step 6 entirely (already defined in Module 2 in `stage: test`)
- Changed `needs` to `dependencies` for consistency with the rest of the pipeline
- Added `when: always` to artifacts so scan results are preserved when Checkov exits non-zero
