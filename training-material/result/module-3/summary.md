# Module 3 Validation Summary

| Step | Description | Status |
|------|-------------|--------|
| 1 | Add the app:trivy-scan Job | passed |
| 2 | Add the tf:checkov-scan Job | passed |
| 3 | Run Trivy Locally | passed |
| 4 | Run Checkov Locally | passed |
| 5 | Create a .trivyignore File | passed |

## Fixes Applied

### Steps 1 & 2 — Artifact config in `.gitlab-ci.yml`

Added `when: always` and `expire_in: 1 week` to both `app:trivy-scan` and `tf:checkov-scan` artifact blocks. Without `when: always`, scan results would not be saved when the job fails due to `--exit-code 1`.

### Step 3 — Trivy expected findings

- Added `npm install --package-lock-only` step to generate `package-lock.json` before scanning — Trivy does not support `bun.lock`.
- Updated expected findings to show only CVE-2021-23337. CVE-2020-28500 is no longer surfaced as a separate finding by Trivy's current DB.
- Added note that `AKIAIOSFODNN7EXAMPLE` is allowlisted by Trivy and will not appear as a secret finding.

### Step 4 — Checkov expected findings

Replaced the guide's inaccurate findings table with the actual Checkov output (17 failures found, 12 unique check IDs). Removed invalid check IDs (CKV_AWS_9, CKV_AWS_S3) and checks that pass on the current infra (CKV2_AWS_11, CKV_AWS_79, CKV_AWS_8, CKV_AWS_163, CKV_AWS_39). Corrected CKV_AWS_136 description (KMS encryption, not mutable tags).
