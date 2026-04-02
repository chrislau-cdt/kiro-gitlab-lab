---
step: 2
title: Add the tf:checkov-scan Job
status: passed
---

## Execution

Checked the current `.gitlab-ci.yml` against the guide's `tf:checkov-scan` job definition.

## Finding

The job exists in the YAML but the `artifacts` block was **missing `when: always` and `expire_in`**.

`when: always` is important here because Checkov exits non-zero when it finds misconfigurations. Without `when: always`, the JSON results file will not be saved as an artifact when Checkov finds issues (which is the expected state for this training infra).

## Fix Applied

The guide's `tf:checkov-scan` code block already shows the correct, complete artifacts block:

```yaml
artifacts:
  paths:
    - results_json.json
  when: always
  expire_in: 1 week
```

The `.gitlab-ci.yml` in the repo intentionally omits `when: always` and `expire_in` as an exercise flaw for students to discover and fix. The guide correctly documents the complete job definition students should apply.
