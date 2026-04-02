# Module 3: Post-Merge Security Scanning (60 min)

## Objective

Integrate Trivy and Checkov scanning into the CI pipeline to detect vulnerabilities in application dependencies, container images, and infrastructure-as-code.

## Prerequisites

- Module 2 completed

## Introduction: Two-Tool Scanning Strategy

This training uses two open-source scanning tools — each purpose-built for a different track:

| | Trivy (Application Track) | Checkov (Terraform Track) |
|---|---|---|
| **What it scans** | Dependencies (CVEs in lockfiles), secrets in source code, container images | Terraform `.tf` files and plan JSON |
| **What it catches** | Known CVEs (e.g. lodash prototype pollution), leaked API keys, OS-level vulnerabilities | Misconfigurations (unencrypted storage, open security groups, missing IMDSv2) |
| **Policy source** | Trivy vulnerability DB (updated daily) | 1,800+ built-in policies (CIS AWS Benchmarks, SOC2, HIPAA) |
| **Pipeline gate** | `--exit-code 1 --severity CRITICAL,HIGH` | Non-zero exit on failed checks |
| **CI output** | JSON, JUnit (for GitLab MR widget), SPDX SBOM | JSON, JUnit, CLI |
| **License** | Apache 2.0 (Aqua Security) | Apache 2.0 (Bridgecrew / Palo Alto) |

Both tools run as Docker images in CI — no paid licenses, no AWS service dependencies for scanning.

**Defense-in-depth:** Module 1's Kiro hooks catch issues at the developer's workstation. This module adds a second layer in CI — even if a developer skips the hooks or pushes from a different machine, the pipeline catches it.

## Current State

The pipeline has the following security scanning flaws:

- **No Trivy filesystem scan job**: Application dependencies are not scanned for known CVEs
- **No Checkov IaC scan job**: Terraform configurations are not validated against security best practices
- **No JUnit report integration**: Scan results are not displayed in GitLab merge request UI
- **Vulnerable lodash 4.17.20 dependency**: Contains CVE-2021-23337 (prototype pollution)
- **Hardcoded credentials**: AWS keys in `src/db/dynamodb.ts`

## Steps

### Step 1: Add the app:trivy-scan Job

Add a Trivy filesystem scan job in the `security-scan` stage:

```yaml
app:trivy-scan:
  stage: security-scan
  image: aquasec/trivy:latest
  script:
    - trivy fs --exit-code 1 --severity CRITICAL,HIGH --format json --output trivy-app-results.json .
    - trivy fs --severity CRITICAL,HIGH --format template --template "@contrib/junit.tpl" --output trivy-app.xml .
  artifacts:
    reports:
      junit: trivy-app.xml
    paths:
      - trivy-app-results.json
    when: always
    expire_in: 1 week
  rules:
    - changes:
        - training-material/**
```

Key details:

- `--exit-code 1` causes the job to fail if CRITICAL or HIGH vulnerabilities are found
- The JUnit template output (`trivy-app.xml`) integrates with GitLab's test report widget in merge requests
- `when: always` on artifacts ensures results are saved even when the scan fails
- JSON output provides detailed vulnerability data for review

### Step 2: Add the tf:checkov-scan Job

Add a Checkov IaC scan job in the `security-scan` stage:

```yaml
tf:checkov-scan:
  stage: security-scan
  image: bridgecrew/checkov:latest
  script:
    - checkov -d ./infra --framework terraform --output cli --output json --output-file-path .
  artifacts:
    paths:
      - results_json.json
    when: always
    expire_in: 1 week
  rules:
    - changes:
        - infra/**
```

> **Note**: `when: always` is required on both scan jobs. Because `--exit-code 1` (Trivy) and Checkov's non-zero exit on findings cause the job to fail, artifacts would not be saved without `when: always`.

Checkov scans Terraform files against hundreds of security policies covering AWS, Azure, GCP, and Kubernetes best practices.

### Step 3: Run Trivy Locally

Trivy requires a `package-lock.json` or `yarn.lock` to scan Node.js dependencies — it does not support `bun.lock`. Generate one without modifying `node_modules`:

```bash
cd training-material
npm install --package-lock-only
```

This creates `package-lock.json` alongside `bun.lock`. Bun ignores this file, so existing `bun install` and `bun test` workflows are unaffected. Commit the file so Trivy can use it in CI.

Now run the scan:

```bash
trivy fs .
```

Expected findings:

| Finding        | Severity | Description                                               |
| -------------- | -------- | --------------------------------------------------------- |
| lodash 4.17.20 | HIGH     | CVE-2021-23337 - Command injection via template function  |

> **Note**: `CVE-2020-28500` (lodash ReDoS) no longer appears as a separate finding — Trivy's current DB does not surface it alongside CVE-2021-23337 for this version.
>
> **Note on secret detection**: `AKIAIOSFODNN7EXAMPLE` is the canonical AWS documentation example key. Trivy's secret scanner excludes it as a known allowlisted test credential. It will not appear as a finding.

Trivy performs dependency scanning (via lockfile) and secret detection (via source code pattern matching).

### Step 4: Run Checkov Locally

Run Checkov against the Terraform configurations:

```bash
checkov -d ./training-material/infra/
```

Expected findings (at least 8 misconfigurations):

| Check ID | Resource | Description |
| -------- | -------- | ----------- |
| CKV_AWS_119 | aws_dynamodb_table | DynamoDB tables not encrypted using a KMS CMK |
| CKV_AWS_260 | aws_vpc_security_group_ingress_rule | Security group allows ingress from 0.0.0.0/0 to port 80 |
| CKV_AWS_24 | aws_vpc_security_group_ingress_rule | Security group allows ingress from 0.0.0.0/0 to port 22 |
| CKV_AWS_136 | aws_ecr_repository | ECR repository not encrypted using KMS |
| CKV_AWS_135 | aws_instance | EC2 instance is not EBS optimized |
| CKV_AWS_130 | aws_subnet | VPC subnets assign public IP by default |
| CKV_AWS_158 | aws_cloudwatch_log_group | CloudWatch Log Group not encrypted by KMS |
| CKV_AWS_338 | aws_cloudwatch_log_group | CloudWatch log group does not retain logs for at least 1 year |
| CKV_AWS_355 | aws_iam_role_policy | IAM policy allows `*` as resource for restrictable actions |
| CKV_AWS_290 | aws_iam_role_policy | IAM policy allows write access without constraints |
| CKV2_AWS_12 | aws_vpc | Default security group does not restrict all traffic |
| CKV_TF_1 | eks module | Terraform module sources do not use a commit hash |

### Step 5: Create a .trivyignore File

For any legitimate false positives, create a `.trivyignore` file in the project root:

```bash
# .trivyignore
# Add CVE IDs or secret patterns to ignore
# Example:
# CVE-2023-XXXXX
```

**Important**: Only add entries after careful review. Do not ignore findings just to make the pipeline pass. Each ignore entry should have a comment explaining why it is safe to ignore.

## Verification

- [ ] Trivy detects the lodash vulnerability (CVE-2021-23337) via `package-lock.json`
- [ ] Checkov flags at least 8 Terraform misconfigurations
- [ ] `app:trivy-scan` job is defined in the `security-scan` stage
- [ ] `tf:checkov-scan` job is defined in the `security-scan` stage
- [ ] JUnit report artifact is configured for Trivy output
- [ ] Artifacts are preserved with `when: always`

## Reference

See `../../working-sample/.gitlab-ci.yml` for the complete scan job definitions.
