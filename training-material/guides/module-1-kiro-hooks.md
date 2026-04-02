# Module 1: Kiro IDE Setup & Configuration (60 min)

## Objective

Set up Kiro IDE with project-specific configuration — steering files for coding conventions, hooks for automated checks, and MCP servers for AWS context. By the end of this module, Kiro will understand your project's security requirements and catch issues before they reach CI/CD.

## Prerequisites

- Module 0 completed (or setup script run)
- Kiro IDE installed ([download](https://kiro.dev/downloads) or CLI: `curl -fsSL https://cli.kiro.dev/install | bash`)

## Introduction: Why Configure Kiro?

Out of the box, Kiro is a general-purpose AI coding assistant. But without project context, it might:

- Generate Terraform with unencrypted storage or open security groups
- Write application code with hardcoded credentials
- Miss your team's naming conventions or file organization patterns

Kiro's configuration system solves this with three components:

| Component | What it does | Location |
|-----------|-------------|----------|
| **Steering** | Project conventions in natural language — Kiro follows these when generating/modifying code | `.kiro/steering/` |
| **Hooks** | Automated actions on triggers (file save, before push) — catch issues early | `.kiro/hooks/` |
| **MCP Servers** | External tool integrations (AWS docs, CloudWatch) — give Kiro real-time context | `.kiro/settings/mcp.json` |

## Current State

The `.kiro/` directory is nearly empty — just `.kiro/hooks/.gitkeep`. No steering, no hooks, no MCP configuration.

## Steps

### Step 1: Initialize the Directory Structure

Ask Kiro to set up the layout. In the Kiro chat, prompt:

> Create the `.kiro/hooks/`, `.kiro/steering/`, and `.kiro/settings/` directories under the project root.

Verify the structure:

```
.kiro/
  hooks/
  steering/
  settings/
```

### Step 2: Create Terraform Steering Conventions

This is the most important configuration for this training. It ensures Kiro follows security-first practices whenever it generates or modifies Terraform code.

Prompt Kiro:

> Create a steering file at `.kiro/steering/terraform-conventions.md` that defines our Terraform conventions:
>
> - Terraform >= 1.5.0, AWS provider ~> 6.0
> - Use S3 backend with DynamoDB state locking for production
> - Always run `terraform fmt` before committing
> - Resource naming: `{project}-{resource}-{environment}` using `var.project_name` and `var.environment`
> - Tags: always include `Project`, `Environment`, `ManagedBy = "terraform"`
> - File organization: `provider.tf`, `variables.tf`, `outputs.tf`, one file per logical resource group
> - Security requirements: encryption at rest on all storage (S3, DynamoDB, EBS), VPC flow logs, IMDSv2 on all EC2, restrict security groups to minimum ports/CIDRs, OIDC federation for CI/CD with no static AWS credentials, point-in-time recovery on DynamoDB, private subnets for workloads
> - EKS: use official terraform-aws-modules/eks module, enable Auto Mode with Fargate, use AWS Load Balancer Controller, enable control plane logging

Review the generated file. The security requirements section is critical — it prevents Kiro from generating insecure infrastructure code throughout the rest of the training.

### Step 3: Create Application Steering Conventions

Prompt Kiro:

> Create a steering file at `.kiro/steering/app-conventions.md` that defines our application conventions:
>
> - TypeScript with strict mode, Bun runtime, Hono.js framework
> - Code style: double quotes, semicolons, async/await, explicit return types on exports
> - Project structure: `src/routes/` for handlers, `src/db/` for data access, `src/middleware/` for Hono middleware, `src/types.ts` for interfaces, `tests/` for test files
> - API design: RESTful JSON endpoints, consistent error format `{ "error": "message" }`, proper HTTP status codes (200, 201, 400, 404, 500), input validation on all write endpoints
> - Testing: use `bun:test`, mock external dependencies, test success and error paths
> - Security: never hardcode credentials, validate and sanitize all user input, use parameterized queries for DynamoDB

### Step 4: Configure MCP Servers for AWS Context

MCP (Model Context Protocol) servers give Kiro access to external tools and data sources. For this training, we'll add the AWS Documentation MCP server so Kiro can reference up-to-date AWS docs when generating infrastructure code.

Prompt Kiro:

> Create `.kiro/settings/mcp.json` with the AWS Documentation MCP server configured. The server should use npx to run `@anthropic-ai/aws-documentation-mcp-server` so Kiro can look up AWS service documentation when helping with Terraform and application code.

The generated file should look like:

```json
{
  "mcpServers": {
    "aws-docs": {
      "command": "npx",
      "args": ["-y", "@anthropic-ai/aws-documentation-mcp-server"]
    }
  }
}
```

> **Note:** MCP servers require Node.js/npx to be available. On the lab EC2, this is pre-installed. After creating the config, restart Kiro to activate the MCP server.

### Step 5: Create a Secret-Scanner Hook

Now set up automated checks. Prompt Kiro:

> Create a Kiro hook at `.kiro/hooks/secret-scanner.md` that triggers on `agentStop`. It should review all staged git changes for security issues: AWS access key IDs matching `AKIA[0-9A-Z]{16}`, AWS secret access keys, private keys (`-----BEGIN.*PRIVATE KEY-----`), and generic hardcoded credentials like `api_key`, `secret`, or `password` assignments in source code. For each finding, it should report the file, line number, and suggest a secure alternative like environment variables or AWS Secrets Manager. Scan files in `training-material/src/` and `infra/`.

Kiro will generate the hook file. Review it — hooks use natural language instructions that Kiro's agent interprets, not shell scripts.

### Step 6: Create a Terraform Validator Hook

Prompt Kiro:

> Create a Kiro hook at `.kiro/hooks/terraform-validator.md` that triggers on `fileSaved` for the pattern `**/*.tf`. It should run `cd infra && terraform fmt -check && terraform validate` as a shell action.

This runs automatically every time you save a `.tf` file.

### Step 7: Create an App Linter Hook

Prompt Kiro:

> Create a Kiro hook at `.kiro/hooks/app-linter.md` that triggers on `fileSaved` for the pattern `training-material/src/**/*.ts`. It should run `cd training-material && bunx biome check src/` as a shell action.

### Step 8: Test the Secret Scanner

Trigger the secret scanner from Kiro. It should detect:

- `AKIAIOSFODNN7EXAMPLE` in `training-material/src/db/dynamodb.ts` — hardcoded AWS credentials
- `AKIAIOSFODNN7EXAMPLE` in `training-material/.gitlab-ci.yml` (line 12) — hardcoded credentials in CI config

Note these findings — you'll fix them in Module 2 (CI/CD) and Module 6 (application code).

### Step 9: Test the Terraform Validator

Open any `.tf` file in `infra/` and save it. The terraform-validator hook should run automatically and report any formatting or validation issues.

### Step 10: Commit the Configuration

The `.kiro/` directory should be version controlled so the whole team shares the same conventions and hooks:

```bash
git add .kiro/
git commit -m "feat: add Kiro steering, hooks, and MCP configuration"
```

## Hook Types Reference

| Trigger | When it runs | Use case |
|---------|-------------|----------|
| `fileSaved` | Every time a matching file is saved | Linting, formatting, validation |
| `fileCreated` | When a new matching file is created | Template enforcement |
| `fileDeleted` | When a matching file is deleted | Dependency checks |
| `agentStop` | After Kiro's agent finishes responding | Security scans, code review |
| `userTriggered` | Manually triggered by the user | Pre-push checks, on-demand scans |

## Verification

- [ ] `.kiro/steering/terraform-conventions.md` exists with security requirements
- [ ] `.kiro/steering/app-conventions.md` exists with coding conventions
- [ ] `.kiro/settings/mcp.json` exists with AWS docs MCP server
- [ ] `.kiro/hooks/secret-scanner.md` exists with `agentStop` trigger
- [ ] `.kiro/hooks/terraform-validator.md` exists with `fileSaved` trigger for `**/*.tf`
- [ ] `.kiro/hooks/app-linter.md` exists with `fileSaved` trigger for `training-material/src/**/*.ts`
- [ ] Secret scanner detects hardcoded credentials in `dynamodb.ts` and `.gitlab-ci.yml`
- [ ] Terraform validator runs on `.tf` file save
- [ ] `.kiro/` directory is committed to version control

## Why This Matters

The configuration you built in this module creates three layers of defense:

1. **Steering** — Kiro generates secure code by default (encryption, IMDSv2, no hardcoded creds)
2. **Hooks** — Issues are caught at the developer's workstation before code is pushed
3. **MCP** — Kiro has access to current AWS documentation for accurate infrastructure code

These layers work together with the CI/CD pipeline you'll build in Modules 2–6, creating defense-in-depth from code generation through production deployment.

## Reference

See `../../working-sample/.kiro/` for working examples of hooks and steering files.
