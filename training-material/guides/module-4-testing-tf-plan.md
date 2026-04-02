# Module 4: Terraform Plan Security — Adding an EC2 Instance (60 min)

## Objective

Practice adding a new EC2 instance to the shared `infra/` directory, intentionally introducing security issues, then using `terraform plan` + Checkov to detect and resolve them.

## Prerequisites

- Module 3 completed
- `infra/` directory deployed and working (Module 0)

## Scenario

The team needs a new EC2 instance to run a CI runner. A developer quickly adds it with several security misconfigurations. Your job is to:

1. Add the insecure EC2 resource
2. Run `terraform plan` and convert to JSON
3. Scan the plan with Checkov to find issues
4. Fix all security findings

## Steps

### Step 1: Add the Insecure EC2 Instance

Create `infra/ec2-runner.tf` with the following intentionally flawed configuration:

```hcl
resource "aws_instance" "runner" {
  ami                         = data.aws_ami.amazon_linux.id
  instance_type               = "t3.medium"
  subnet_id                   = aws_subnet.public[0].id
  associate_public_ip_address = true

  # No key_name — can't SSH in
  # No vpc_security_group_ids — uses default SG
  # No IAM instance profile — no SSM access

  root_block_device {
    volume_size = 30
    volume_type = "gp3"
    # Missing: encrypted = true
  }

  # Missing: metadata_options block (no IMDSv2 enforcement)
  # Missing: monitoring = true (no detailed monitoring)

  tags = {
    Name = "${var.project_name}-runner"
  }
}

resource "aws_security_group" "runner" {
  name   = "${var.project_name}-runner-sg"
  vpc_id = aws_vpc.main.id
  # Missing: description (Checkov flags this)

  tags = {
    Name = "${var.project_name}-runner-sg"
  }
}

resource "aws_security_group_rule" "runner_all_ingress" {
  type              = "ingress"
  from_port         = 0
  to_port           = 65535
  protocol          = "tcp"
  cidr_blocks       = ["0.0.0.0/0"]
  security_group_id = aws_security_group.runner.id
  # Flaw: allows ALL TCP ports from anywhere
}

resource "aws_security_group_rule" "runner_egress" {
  type              = "egress"
  from_port         = 0
  to_port           = 0
  protocol          = "-1"
  cidr_blocks       = ["0.0.0.0/0"]
  security_group_id = aws_security_group.runner.id
}
```

### Step 2: Run Terraform Plan

> **Note:** Active AWS credentials are required for this step. If your session from Module 0 has expired, re-authenticate before proceeding (e.g. re-run `aws configure` or refresh your OIDC session). As a credential-free alternative, you can scan the source files directly: `checkov -d ./infra --framework terraform` — this catches most issues without needing a plan.

```bash
cd infra
terraform plan -out=tfplan
terraform show -json tfplan > plan.json
```

The plan should succeed — Terraform doesn't check security best practices, only syntax and API validity.

### Step 3: Scan the Plan with Checkov

```bash
checkov -f plan.json --framework terraform_plan --compact
```

If you don't have Checkov installed locally:

```bash
pip install checkov
# or
brew install checkov
```

You should see failures for issues like:

| Check ID     | Description                                                              |
| ------------ | ------------------------------------------------------------------------ |
| CKV_AWS_79   | Ensure Instance Metadata Service Version 1 is not enabled                |
| CKV_AWS_88   | EC2 instance should not have a public IP                                 |
| CKV_AWS_126  | Ensure that detailed monitoring is enabled for EC2 instances             |
| CKV_AWS_135  | Ensure that EC2 is EBS optimized                                         |
| CKV2_AWS_41  | Ensure an IAM role is attached to EC2 instance                           |
| CKV2_AWS_5   | Ensure that Security Groups are attached to another resource             |

> **Note:** You will also see failures from other infrastructure files introduced in Module 0 (VPC, EKS, ECR, IAM). These are pre-existing findings and are out of scope for this module — focus only on the `ec2-runner.tf` resources.

### Step 4: Fix the Security Issues

Update `infra/ec2-runner.tf` to resolve all findings:

```hcl
resource "aws_instance" "runner" {
  ami                    = data.aws_ami.amazon_linux.id
  instance_type          = "t3.medium"
  subnet_id              = aws_subnet.private[0].id
  vpc_security_group_ids = [aws_security_group.runner.id]
  iam_instance_profile   = aws_iam_instance_profile.runner.name
  ebs_optimized          = true

  root_block_device {
    volume_size = 30
    volume_type = "gp3"
    encrypted   = true
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
    instance_metadata_tags      = "enabled"
  }

  monitoring = true

  tags = {
    Name = "${var.project_name}-runner"
  }
}

resource "aws_security_group" "runner" {
  name_prefix = "${var.project_name}-runner-"
  vpc_id      = aws_vpc.main.id
  description = "Security group for CI runner instance"

  tags = {
    Name = "${var.project_name}-runner-sg"
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_vpc_security_group_egress_rule" "runner_egress" {
  security_group_id = aws_security_group.runner.id
  description       = "Allow all outbound traffic"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

# No ingress rules — runner only needs outbound access
# to pull jobs from GitLab and push to ECR

resource "aws_iam_role" "runner_instance" {
  name = "${var.project_name}-runner-instance-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "runner_ssm" {
  role       = aws_iam_role.runner_instance.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "runner" {
  name = "${var.project_name}-runner-instance-profile"
  role = aws_iam_role.runner_instance.name
}
```

What changed:

- Moved to private subnet — no public IP needed for a runner
- Added explicit security group assignment (`vpc_security_group_ids`)
- Added `ebs_optimized = true` to resolve CKV_AWS_135
- EBS encryption enabled (`encrypted = true`)
- IMDSv2 enforced via `metadata_options`
- Detailed monitoring enabled (`monitoring = true`)
- IAM instance profile with SSM for access — no SSH key needed
- Security group has a description and uses `name_prefix` with lifecycle
- Removed wide-open ingress rule — runner only needs egress
- Replaced `aws_security_group_rule` (legacy resource) with `aws_vpc_security_group_egress_rule` for the egress rule
- Added SSM role for secure access without SSH

### Step 5: Re-scan and Verify

```bash
terraform plan -out=tfplan
terraform show -json tfplan > plan.json
checkov -f plan.json --framework terraform_plan --compact
```

All checks for the `ec2-runner.tf` resources should now pass. Pre-existing findings from other infrastructure files (VPC, EKS, ECR, IAM) are out of scope for this module and will still appear in the output.

### Step 6: Add to CI Pipeline

The `tf:plan` job already exists in `.gitlab-ci.yml` from Module 2. Add only `tf:plan-scan` as a new job:

```yaml
tf:plan-scan:
  stage: build
  image: bridgecrew/checkov:latest
  script:
    - checkov -f infra/plan.json --framework terraform_plan --output cli --output json --output-file-path .
  artifacts:
    paths:
      - results_json.json
    when: always
    expire_in: 1 week
  dependencies:
    - tf:plan
  rules:
    - changes:
        - infra/**
```

> **Note:** `when: always` on artifacts ensures scan results are preserved even when Checkov exits with a non-zero code (i.e. when findings are detected). Without it, the JSON report is lost on failure.

## Verification

- [ ] Insecure `ec2-runner.tf` triggers Checkov failures
- [ ] All security issues are identified and understood
- [ ] Fixed version passes all Checkov checks for `ec2-runner.tf` resources
- [ ] `terraform plan` succeeds with the fixed configuration
- [ ] `tf:plan-scan` CI job is added to the pipeline

## Key Takeaways

- `terraform plan` only validates API correctness, not security
- Checkov plan scanning catches issues after variable interpolation and module expansion
- Common EC2 security issues: no IMDSv2, public IP, no IAM role, missing monitoring, EBS not optimized
- Private subnets + SSM is more secure than public subnets + SSH keys
- Use `aws_vpc_security_group_egress_rule` / `aws_vpc_security_group_ingress_rule` over the legacy `aws_security_group_rule` for cleaner Checkov compatibility
