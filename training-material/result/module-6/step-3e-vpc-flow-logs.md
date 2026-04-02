---
step: 3e
title: Verify VPC Flow Logs Are Configured
status: passed
---

## Execution

Reviewed `infra/vpc.tf` for flow log configuration.

## Verification

Already fully configured:

```hcl
resource "aws_flow_log" "main" {
  vpc_id               = aws_vpc.main.id
  traffic_type         = "ALL"
  log_destination_type = "cloud-watch-logs"
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  iam_role_arn         = aws_iam_role.vpc_flow_logs.arn

  tags = {
    Name = "${var.project_name}-vpc-flow-logs"
  }
}

resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/flow-logs/${var.project_name}"
  retention_in_days = 30
}
```

The IAM role and policy for delivery to CloudWatch Logs are also present.

## Result

No changes needed. VPC flow logs are already configured.

## Guide Update

The original guide had two errors:

1. **Wrong resource name**: Used `aws_cloudwatch_log_group.flow_logs` — the actual resource is `aws_cloudwatch_log_group.vpc_flow_logs`. Referencing the wrong name would cause a `Reference to undeclared resource` error.
2. **Wrong retention period**: Guide said `retention_in_days = 90` — the codebase uses `30`.

Both have been corrected. The guide now matches `infra/vpc.tf` exactly.
