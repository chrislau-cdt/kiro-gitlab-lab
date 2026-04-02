# Terraform Conventions

## General
- Terraform >= 1.5.0, AWS provider ~> 5.0
- Use S3 backend with DynamoDB state locking
- Always use `terraform fmt` before committing

## Naming
- Resource names: `{project}-{resource}-{environment}` (e.g., `gitlab-kiro-eks-dev`)
- Use `var.project_name` and `var.environment` for consistent naming
- Tags: always include `Project`, `Environment`, `ManagedBy = "terraform"`

## File Organization
- `provider.tf` — Provider config, backend, required providers
- `variables.tf` — All input variables with descriptions and defaults
- `outputs.tf` — All outputs with descriptions
- One file per logical resource group (vpc.tf, eks.tf, ec2-gitlab.tf, etc.)

## Security Requirements
- Enable encryption at rest on all storage resources (S3, DynamoDB, EBS)
- Enable VPC flow logs for network monitoring
- Use IMDSv2 on all EC2 instances
- Restrict security group rules to minimum required ports and CIDRs
- Use OIDC federation for CI/CD — no static AWS credentials
- Enable point-in-time recovery on DynamoDB tables
- Use private subnets for workloads, public subnets only for load balancers and bastion/GitLab

## EKS
- Use official terraform-aws-modules/eks/aws module
- Enable Auto Mode with Fargate for serverless compute
- Use AWS Load Balancer Controller for ALB ingress
- Enable control plane logging (api, audit, authenticator, controllerManager, scheduler)
