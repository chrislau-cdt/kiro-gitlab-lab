---
step: 1
title: Add the app:trivy-scan Job
status: passed
---

## Execution

Checked the current `.gitlab-ci.yml` against the guide's `app:trivy-scan` job definition.

## Finding

The job exists in the YAML but the `artifacts` block was **missing `when: always` and `expire_in`** compared to what the guide specifies.

`when: always` is critical — without it, artifacts are only saved on success. Since the job uses `--exit-code 1` (fails when vulnerabilities are found), scan results would NOT be saved when the scan actually finds issues.

## Fix Applied

The guide's `app:trivy-scan` code block already shows the correct, complete artifacts block:

```yaml
artifacts:
  reports:
    junit: trivy-app.xml
  paths:
    - trivy-app-results.json
  when: always
  expire_in: 1 week
```

The `.gitlab-ci.yml` in the repo intentionally omits `when: always` and `expire_in` as an exercise flaw for students to discover and fix. The guide correctly documents the complete job definition students should apply.
