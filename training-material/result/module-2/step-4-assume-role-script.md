# Step 4: Add Assume-Role-with-Web-Identity Script

## Status: need update

## Issue

The module guide defines a YAML anchor:

```yaml
.aws-oidc-auth: &aws-oidc-auth
  - >
    export $(printf "AWS_ACCESS_KEY_ID=%s AWS_SECRET_ACCESS_KEY=%s AWS_SESSION_TOKEN=%s"
    $(aws sts assume-role-with-web-identity ...))
```

The correct reference does not use a YAML anchor. Instead, the assume-role script is inlined directly in each job's `script` block:

```yaml
script:
  - >
    export $(printf "AWS_ACCESS_KEY_ID=%s AWS_SECRET_ACCESS_KEY=%s AWS_SESSION_TOKEN=%s"
    $(aws sts assume-role-with-web-identity
    --role-arn $AWS_ROLE_ARN
    --role-session-name "gitlab-${CI_JOB_ID}"
    --web-identity-token $AWS_OIDC_TOKEN
    --query "Credentials.[AccessKeyId,SecretAccessKey,SessionToken]"
    --output text))
```

## Fix

Remove the YAML anchor approach and show the script inlined in each AWS job instead.
