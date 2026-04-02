# Step 2: Remove Hardcoded AWS Credentials

## Status: need update

## Issue

The module guide suggests replacing variables with:

```yaml
variables:
  AWS_REGION: "us-east-1"
  AWS_ROLE_ARN: "$AWS_ROLE_ARN"
  ECR_REGISTRY: "$ECR_REGISTRY"
  ECR_REPO: "$ECR_REPO"
```

The correct reference uses:

```yaml
variables:
  AWS_REGION: "ap-southeast-1"
  ECR_REGISTRY: "${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"
  ECR_REPO: "gitlab-kiro-hotel-reservation-app"
```

## Differences

1. Region should be `ap-southeast-1`, not `us-east-1`
2. `ECR_REGISTRY` should use a composed value `${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com`, not a plain CI/CD variable reference
3. `ECR_REPO` should be the actual repo name `gitlab-kiro-hotel-reservation-app`, not a variable reference
4. `AWS_ROLE_ARN` should not be in the variables block (it comes from CI/CD settings)

## Fix

Update the module guide variables block to match the correct reference.
