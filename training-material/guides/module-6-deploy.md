# Module 6: Deploy - Image Push to ECR & Terraform Apply (60 min)

## Objective

Complete the deployment pipeline with ECR push and terraform apply, fixing all remaining security flaws in the application and infrastructure code.

## Prerequisites

- Module 5 completed

## Current State

The deployment pipeline has the following flaws:

- **`app:push-ecr` has a weak pipeline dependency**: Uses `dependencies` instead of `needs`, allowing the push to proceed without waiting for the image scan to pass
- **`tf:apply` has no manual approval gate**: Applies automatically without human review
- **`tf:apply` uses `-auto-approve`**: Bypasses the saved plan file
- **No environment protection rules**: No GitLab environment configured
- **EC2 security group open to internet**: All ingress rules use `0.0.0.0/0`
- **EKS public endpoint unrestricted**: `endpoint_public_access_cidrs = ["0.0.0.0/0"]`

## Steps

### Step 1: Fix app:push-ecr Job — `needs` vs `dependencies`

Open `.gitlab-ci.yml` and find the `app:push-ecr` job. The job currently uses `dependencies` which only downloads artifacts but does **not** gate execution — the push can start even if the image scan failed.

Change `dependencies: [app:build]` to `needs: [app:image-scan]`:

```yaml
# BEFORE — image scan result is not enforced
app:push-ecr:
  ...
  dependencies:
    - app:build

# AFTER — push is blocked until image scan passes
app:push-ecr:
  ...
  needs:
    - app:image-scan
  rules:
    - changes:
        - training-material/**
```

`needs` creates a DAG dependency — `app:push-ecr` will not start until `app:image-scan` completes successfully. This ensures a CRITICAL/HIGH vulnerability finding in the image scan blocks the push to ECR.

> **Note:** The `id_tokens` OIDC block should already be present from a prior commit. If it is missing, add it as shown:
>
> ```yaml
> id_tokens:
>   AWS_OIDC_TOKEN:
>     aud: https://gitlab.example.com
> script:
>   - >
>     export $(printf "AWS_ACCESS_KEY_ID=%s AWS_SECRET_ACCESS_KEY=%s AWS_SESSION_TOKEN=%s"
>     $(aws sts assume-role-with-web-identity
>     --role-arn $AWS_ROLE_ARN
>     --role-session-name "gitlab-${CI_JOB_ID}"
>     --web-identity-token $AWS_OIDC_TOKEN
>     --query "Credentials.[AccessKeyId,SecretAccessKey,SessionToken]"
>     --output text))
> ```

Key security properties of OIDC:
- **No stored secrets**: AWS credentials are never stored in CI/CD variables or the repository
- **Session naming**: `--role-session-name "gitlab-${CI_JOB_ID}"` provides audit trail in CloudTrail
- **Short-lived credentials**: STS tokens expire automatically (default 1 hour)

### Step 2: Verify tf:apply Has a Manual Gate and Plan File

Open `.gitlab-ci.yml` and verify the `tf:apply` job has all of the following. If any are missing, add them:

```yaml
tf:apply:
  stage: deploy
  image: hashicorp/terraform:1.9
  when: manual
  environment: production
  id_tokens:
    AWS_OIDC_TOKEN:
      aud: https://gitlab.example.com
  script:
    - >
      export $(printf "AWS_ACCESS_KEY_ID=%s AWS_SECRET_ACCESS_KEY=%s AWS_SESSION_TOKEN=%s"
      $(aws sts assume-role-with-web-identity
      --role-arn $AWS_ROLE_ARN
      --role-session-name "gitlab-${CI_JOB_ID}"
      --web-identity-token $AWS_OIDC_TOKEN
      --query "Credentials.[AccessKeyId,SecretAccessKey,SessionToken]"
      --output text))
    - cd infra
    - terraform init
    - terraform apply tfplan
  dependencies:
    - tf:plan
  rules:
    - changes:
        - infra/**
```

Verify each property is present:

| Property | What it does |
| --- | --- |
| `when: manual` | Requires a human to click Play in the GitLab UI — infra is never applied automatically |
| `environment: production` | Enables GitLab environment protection rules (required approvers, deployment freeze windows) |
| `terraform apply tfplan` | Applies the exact plan reviewed in `tf:plan` — not a fresh plan, not `-auto-approve` |
| `dependencies: [tf:plan]` | Downloads the `tfplan` artifact so the same binary plan file is applied |
| `id_tokens` | OIDC authentication — no static AWS credentials stored |

### Step 3: Fix Terraform Flaws Found by Checkov

Address all infrastructure security misconfigurations identified in earlier modules.

#### 3a: Verify DynamoDB Encryption and Point-in-Time Recovery

Open `infra/dynamodb.tf`. Both the `hotels` and `reservations` tables should already have the following blocks. If either is missing, add it:

```hcl
resource "aws_dynamodb_table" "hotels" {
  # ... existing config ...

  server_side_encryption {
    enabled = true
  }

  point_in_time_recovery {
    enabled = true
  }
}
```

Apply the same to `aws_dynamodb_table.reservations`.

`server_side_encryption { enabled = true }` activates AWS-managed encryption at rest. `point_in_time_recovery` enables continuous backups, allowing restore to any second in the last 35 days.

> **Production note:** For stronger key control (rotation policies, access auditing), use a customer-managed KMS key by adding `kms_key_arn = aws_kms_key.dynamodb.arn`. This requires creating the `aws_kms_key` resource first — out of scope for this module.

#### 3b: Restrict EC2 Security Group to Specific CIDRs

Open `infra/ec2-gitlab.tf`. The existing ingress rules use `cidr_ipv4 = "0.0.0.0/0"` for SSH, HTTP, and HTTPS. This exposes the GitLab instance to the entire internet.

First, add two new variables to `infra/variables.tf`:

```hcl
variable "allowed_cidr" {
  description = "CIDR block allowed to access HTTP/HTTPS on GitLab and EKS"
  type        = string
  default     = "0.0.0.0/0"
}

variable "admin_cidr" {
  description = "CIDR block allowed SSH access to the GitLab EC2 instance"
  type        = string
  default     = "0.0.0.0/0"
}
```

Then update the three ingress rules in `infra/ec2-gitlab.tf`:

```hcl
resource "aws_vpc_security_group_ingress_rule" "gitlab_ssh" {
  security_group_id = aws_security_group.gitlab.id
  description       = "SSH from admin CIDR"
  from_port         = 22
  to_port           = 22
  ip_protocol       = "tcp"
  cidr_ipv4         = var.admin_cidr
}

resource "aws_vpc_security_group_ingress_rule" "gitlab_http" {
  security_group_id = aws_security_group.gitlab.id
  description       = "HTTP from allowed CIDR"
  from_port         = 80
  to_port           = 80
  ip_protocol       = "tcp"
  cidr_ipv4         = var.allowed_cidr
}

resource "aws_vpc_security_group_ingress_rule" "gitlab_https" {
  security_group_id = aws_security_group.gitlab.id
  description       = "HTTPS from allowed CIDR"
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
  cidr_ipv4         = var.allowed_cidr
}
```

Finally, set your actual IP ranges in `infra/terraform.tfvars`:

```hcl
allowed_cidr = "203.0.113.0/24"   # your office/VPN CIDR
admin_cidr   = "203.0.113.5/32"   # your specific admin IP
```

> The defaults are `"0.0.0.0/0"` to preserve existing access until you override them. Do not leave defaults in production.

#### 3c: Verify IMDSv2 Is Enforced on EC2

Open `infra/ec2-gitlab.tf`. The `aws_instance.gitlab` resource should already have a `metadata_options` block. If it is missing, add it:

```hcl
resource "aws_instance" "gitlab" {
  # ... existing config ...

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
    instance_metadata_tags      = "enabled"
  }
}
```

`http_tokens = "required"` enforces IMDSv2 — all metadata API requests must use a session token. This prevents SSRF vulnerabilities from stealing instance credentials via the metadata endpoint (`169.254.169.254`).

#### 3d: Verify EBS Encryption Is Enabled

Open `infra/ec2-gitlab.tf`. The `root_block_device` block should already have `encrypted = true`. If it is missing, add it:

```hcl
root_block_device {
  volume_size = var.gitlab_volume_size
  volume_type = "gp3"
  encrypted   = true
}
```

This encrypts the root volume using the AWS-managed EBS key.

> **Production note:** For full key control, add `kms_key_id = aws_kms_key.ebs.arn`. Requires creating the `aws_kms_key` resource first.

#### 3e: Verify VPC Flow Logs Are Configured

Open `infra/vpc.tf`. Flow logs should already be configured. If they are missing, add:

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

You will also need an IAM role granting `vpc-flow-logs.amazonaws.com` permission to write to CloudWatch Logs. Check `infra/vpc.tf` — the role and policy should already be present.

#### 3f: Restrict EKS Public Endpoint CIDRs

Open `infra/eks.tf`. Find the `module "eks"` block and update `endpoint_public_access_cidrs`:

```hcl
# BEFORE — exposes the Kubernetes API server to the entire internet
endpoint_public_access_cidrs = ["0.0.0.0/0"]

# AFTER — restrict to your IP range
endpoint_public_access_cidrs = [var.allowed_cidr]
```

`var.allowed_cidr` was added in Step 3b. Set it to your office/VPN CIDR in `terraform.tfvars` so the Kubernetes API is only reachable from known IPs.

> **Note:** This infra uses the `terraform-aws-modules/eks` module (v21). The `endpoint_public_access_cidrs` argument is a top-level module input — not inside a `vpc_config {}` block as it would be for a raw `aws_eks_cluster` resource.

#### 3g: Verify ECR Has Immutable Tags and Image Scanning

Open `infra/ecr.tf`. Verify these properties are set on `aws_ecr_repository.hotel_app`:

```hcl
resource "aws_ecr_repository" "hotel_app" {
  name                 = "${var.project_name}-hotel-reservation-app"
  image_tag_mutability = "IMMUTABLE"

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "AES256"
  }
}
```

| Property | Why it matters |
| --- | --- |
| `IMMUTABLE` | Prevents overwriting an existing tag — once `:abc123` is pushed it cannot be replaced, ensuring a known image digest |
| `scan_on_push = true` | ECR automatically runs a vulnerability scan on every push using the built-in Basic scanner |
| `encryption_type = "AES256"` | Encrypts images at rest using the AWS-managed ECR key |

> **Production note:** For stronger encryption control, use `encryption_type = "KMS"` with `kms_key = aws_kms_key.ecr.arn`. Requires creating the `aws_kms_key` resource first.

#### 3h: S3 Remote Backend (Production Recommendation)

For this training environment, Terraform state is stored locally (`terraform.tfstate`). For a real deployment, migrate to a remote S3 backend:

**Prerequisites — create these resources first (one-time setup):**

```bash
# State bucket
aws s3api create-bucket \
  --bucket gitlab-kiro-terraform-state \
  --region ap-southeast-1 \
  --create-bucket-configuration LocationConstraint=ap-southeast-1

aws s3api put-bucket-versioning \
  --bucket gitlab-kiro-terraform-state \
  --versioning-configuration Status=Enabled

# State lock table
aws dynamodb create-table \
  --table-name terraform-lock \
  --attribute-definitions AttributeName=LockID,AttributeType=S \
  --key-schema AttributeName=LockID,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST \
  --region ap-southeast-1
```

Then uncomment the backend block in `infra/provider.tf` and run `terraform init` to migrate state:

```hcl
backend "s3" {
  bucket         = "gitlab-kiro-terraform-state"
  key            = "infra/terraform.tfstate"
  region         = "ap-southeast-1"
  dynamodb_table = "terraform-lock"
  encrypt        = true
}
```

```bash
terraform init -migrate-state
```

S3 backend benefits:
- Remote state accessible by the whole team (not tied to one laptop)
- State locking via DynamoDB prevents concurrent `terraform apply` runs from corrupting state
- Encryption at rest for sensitive values in the state file

> **Skip this step** if working locally during the training workshop. Enabling it requires the S3 bucket and DynamoDB table to exist before `terraform init` will succeed.

### Step 4: Fix Application Flaws

#### 4a: Remove Hardcoded AWS Credentials from dynamodb.ts

Open `src/db/dynamodb.ts`. Remove the hardcoded `credentials` block and update the region to read from the environment:

```typescript
// BEFORE — insecure
const client = new DynamoDBClient({
  region: "ap-southeast-1",
  credentials: {
    accessKeyId: "AKIAIOSFODNN7EXAMPLE",
    secretAccessKey: "wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY",
  },
});

// AFTER — secure
const client = new DynamoDBClient({
  region: process.env.AWS_REGION || "ap-southeast-1",
  // Credentials resolved automatically via the SDK credential provider chain:
  // 1. AWS_ACCESS_KEY_ID / AWS_SECRET_ACCESS_KEY environment variables
  // 2. ~/.aws/credentials file (local dev)
  // 3. EC2 instance profile
  // 4. EKS pod IRSA (used in production — see k8s/serviceaccount.yaml)
});
```

Hardcoded credentials are a critical vulnerability (OWASP A02, CWE-798). Even placeholder keys like `AKIAIOSFODNN7EXAMPLE` are flagged by secret scanners (Trivy, GitLeaks) and train bad habits. The SDK credential provider chain resolves credentials automatically from the environment — no explicit `credentials` block is needed.

#### 4b: Add Logger and Error Handler to index.ts

Open `src/index.ts`. The application uses **Hono** — add the built-in `logger` middleware and `app.onError()` handler:

```typescript
import { Hono } from "hono";
import { logger } from "hono/logger";
import hotels from "./routes/hotels";
import reservations from "./routes/reservations";

const app = new Hono();

app.use("*", logger());

app.onError((err, c) => {
  console.error(`[ERROR] ${c.req.method} ${c.req.path}:`, err.message);
  return c.json(
    {
      error: "Internal Server Error",
      message: process.env.NODE_ENV === "development" ? err.message : undefined,
    },
    500
  );
});

app.get("/", (c) => {
  return c.json({ message: "Hotel Reservation API", version: "1.0.0" });
});

app.route("/hotels", hotels);
app.route("/reservations", reservations);
```

- `app.use("*", logger())` — logs every request/response to stdout, useful for debugging
- `app.onError()` — catches any unhandled error and returns a generic 500 JSON response; hides stack traces in production by checking `NODE_ENV`

#### 4c: Add Input Validation to the Reservations Route

Open `src/routes/reservations.ts`. The `POST /` handler currently accepts any body without validation. Replace the handler with the validated version:

```typescript
reservations.post("/", async (c) => {
  const body = await c.req.json<CreateReservationRequest>();
  const { hotelId, guestName, checkIn, checkOut } = body;

  if (!hotelId || typeof hotelId !== "string" || hotelId.trim().length === 0) {
    return c.json({ error: "hotelId is required" }, 400);
  }
  if (!guestName || typeof guestName !== "string" || guestName.trim().length === 0) {
    return c.json({ error: "guestName is required" }, 400);
  }
  if (!checkIn || isNaN(Date.parse(checkIn))) {
    return c.json({ error: "Valid checkIn date is required" }, 400);
  }
  if (!checkOut || isNaN(Date.parse(checkOut))) {
    return c.json({ error: "Valid checkOut date is required" }, 400);
  }
  if (new Date(checkOut) <= new Date(checkIn)) {
    return c.json({ error: "checkOut must be after checkIn" }, 400);
  }

  const hotel = await getHotel(hotelId);
  if (!hotel) {
    return c.json({ error: "Hotel not found" }, 404);
  }

  const reservation = await createReservation(body);
  return c.json({ reservation }, 201);
});
```

The `CreateReservationRequest` type has four fields: `hotelId`, `guestName`, `checkIn`, `checkOut`. This validation:

- Rejects missing or empty string fields with `400`
- Validates that `checkIn` and `checkOut` are parseable dates
- Enforces business logic: `checkOut` must be after `checkIn`
- Checks the hotel exists before creating the reservation

#### 4d: Remove the Unused lodash Dependency

First confirm lodash is not used anywhere in the source:

```bash
grep -r "lodash" training-material/src/ training-material/tests/
# (no output — safe to remove)
```

Remove it from `package.json`:

```bash
cd training-material
bun remove lodash
```

`lodash@4.17.20` has known HIGH severity CVEs (CVE-2021-23337, CVE-2020-8203 — prototype pollution). Since it is not imported anywhere in the codebase, removal is the correct action. Updating to a patched version would still keep an unused package in the dependency tree.

### Step 5: Run Full End-to-End Pipeline Review

Review the complete pipeline to ensure all stages connect properly:

```
validate -> security-scan -> test -> build -> image-scan -> deploy
```

Verify each stage:

1. **validate**: `terraform validate`, `terraform fmt -check`
2. **security-scan**: `app:trivy-scan`, `tf:checkov-scan`
3. **test**: `app:test`
4. **build**: `app:build` (Kaniko), `tf:plan`, `tf:plan-scan`
5. **image-scan**: `app:image-scan` (Trivy)
6. **deploy**: `app:push-ecr` (OIDC), `tf:apply` (manual gate)

Run the security tools one final time to confirm all issues are resolved:

```bash
# Trivy should find no CRITICAL/HIGH issues
trivy fs --severity CRITICAL,HIGH training-material/

# Checkov should pass all checks
checkov -d training-material/infra/
```

### Step 6: Commit All Fixes and Redeploy to EKS

> **Prerequisites:** The initial deployment was set up in Module 0 — GitLab project created, CI/CD variables configured, K8s manifests in place, and the flawed app already running on EKS. This step triggers a redeployment with all security fixes applied.

#### 6a: Commit and Push

Stage and push all changes made in Steps 1–5:

```bash
git add training-material/src/
git add training-material/package.json
git add training-material/.gitlab-ci.yml
git add infra/

git commit -m "fix: apply all module 6 security fixes"

git push gitlab main
```

#### 6b: Watch the Pipeline

Navigate to **Build → Pipelines** in your GitLab project. The pipeline will run all stages automatically:

```
security-scan → test → build → image-scan → deploy
```

Compared to the initial deployment in Module 0, you should now see:

- Trivy and Checkov scans pass with no CRITICAL/HIGH findings
- `app:push-ecr` is blocked until `app:image-scan` passes (`needs` dependency)
- `app:deploy-eks` rolls out the new fixed image
- `tf:apply` (manual gate) — click Play to apply infra changes from Steps 3b and 3f

#### 6c: Verify the Fixed Deployment

Once `app:deploy-eks` completes, verify the app now works end-to-end:

```bash
LB=$(kubectl get svc hotel-reservation-app -n hotel-app \
  -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')

# Health check
curl http://$LB/
# {"message":"Hotel Reservation API","version":"1.0.0"}

# Hotels — was failing in Module 0 due to fake credentials, now works via IRSA
curl http://$LB/hotels
# [{"hotelId":"...","name":"...","location":"...",...}]

# Input validation — was missing in Module 0, now returns 400
curl -X POST http://$LB/reservations \
  -H "Content-Type: application/json" \
  -d '{}'
# {"error":"hotelId is required"}
```

Before vs after Module 6:

| Endpoint | Module 0 (flawed) | Module 6 (fixed) |
| --- | --- | --- |
| `GET /` | 200 ✅ | 200 ✅ |
| `GET /hotels` | 500 ❌ fake creds | 200 ✅ IRSA works |
| `POST /reservations {}` | 500 ❌ no validation | 400 ✅ validated |
| Unhandled error | Stack trace leaked ❌ | Generic 500 JSON ✅ |

## Verification

- [ ] Complete pipeline runs from security-scan through deploy
- [ ] All Checkov checks pass on the fixed Terraform code
- [ ] All Trivy scans are clean (no CRITICAL/HIGH findings)
- [ ] OIDC authentication is used for all AWS-accessing jobs
- [ ] `tf:apply` requires manual approval and uses a saved plan file
- [ ] `app:push-ecr` uses OIDC, not static credentials
- [ ] Hardcoded credentials are removed from `dynamodb.ts`
- [ ] Error handler middleware is present in `index.ts`
- [ ] Input validation is added to reservations route
- [ ] lodash is updated or removed
- [ ] ECR has immutable tags and image scanning enabled
- [ ] Security groups are restricted to specific ports
- [ ] DynamoDB has encryption and point-in-time recovery
- [ ] EC2 uses IMDSv2 and encrypted EBS volumes
- [ ] VPC flow logs are enabled
- [ ] GitLab CI/CD variables configured (`AWS_ACCOUNT_ID`, `AWS_ROLE_ARN`, `EKS_CLUSTER_NAME`)
- [ ] Kubernetes manifests present in `training-material/k8s/`
- [ ] `app:deploy-eks` job runs after `app:push-ecr` and deploys to EKS
- [ ] Pods running in `hotel-app` namespace on EKS
- [ ] LoadBalancer service reachable and API returns 200

## Reference

See `../../working-sample/` for the complete working implementation including all fixes.
