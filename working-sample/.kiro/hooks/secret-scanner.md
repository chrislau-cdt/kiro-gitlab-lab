---
trigger: userTriggered
description: Scan staged files for secrets before pushing to GitLab
---

Review all currently staged git changes for potential security issues:

1. Look for API keys, tokens, or credentials in source code
2. Check for private keys or sensitive certificates
3. Scan for encryption keys or hardcoded passwords
4. Identify authentication tokens or session IDs
5. Flag hardcoded internal URLs or database connection strings

For each issue found:
1. Highlight the specific file and line
2. Explain the security risk
3. Suggest a secure alternative (environment variables, AWS Secrets Manager, etc.)

If no issues found, confirm the code is safe to push.
