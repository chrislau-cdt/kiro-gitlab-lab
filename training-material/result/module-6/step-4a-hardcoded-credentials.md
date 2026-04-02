---
step: 4a
title: Remove Hardcoded AWS Credentials from dynamodb.ts
status: passed
---

## Execution

Reviewed `src/db/dynamodb.ts` for hardcoded credentials.

## Issue Found

```typescript
// BEFORE — insecure
const client = new DynamoDBClient({
  region: "ap-southeast-1",
  credentials: {
    accessKeyId: "AKIAIOSFODNN7EXAMPLE",
    secretAccessKey: "wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY",
  },
});
```

Hardcoded credentials are a critical vulnerability (OWASP A02, CWE-798). Even placeholder keys like `AKIAIOSFODNN7EXAMPLE` are flagged by secret scanners (Trivy, GitLeaks) and train bad habits. The explicit `credentials` block also prevents the SDK from picking up the IRSA role injected by EKS.

## Fix Applied

```typescript
// AFTER — secure
const client = new DynamoDBClient({
  region: process.env.AWS_REGION || "ap-southeast-1",
  // Credentials resolved via SDK provider chain:
  // EKS pod IRSA → EC2 instance profile → env vars → ~/.aws/credentials
});
```

## Guide Update

The original guide showed `region: "us-east-1"` in both the BEFORE and AFTER examples — wrong for this project (uses `ap-southeast-1`). The guide has been corrected to use the actual region and now explicitly mentions IRSA in the credential provider chain comment.
