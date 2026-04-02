---
step: 6
title: Add to CI Pipeline
status: passed
---

## Execution

Compared the guide's YAML snippets against the existing `.gitlab-ci.yml` in the repo.

## What the Guide Proposes

```yaml
tf:plan:
  stage: build
  image: hashicorp/terraform:1.9
  script:
    - cd infra
    - terraform init
    - terraform plan -out=tfplan
    - terraform show -json tfplan > plan.json
  artifacts:
    paths:
      - infra/tfplan
      - infra/plan.json
    expire_in: 1 hour
  rules:
    - changes:
        - infra/**

tf:plan-scan:
  stage: build
  image: bridgecrew/checkov:latest
  script:
    - checkov -f infra/plan.json --framework terraform_plan --output cli --output json --output-file-path .
  artifacts:
    paths:
      - results_json.json
    when: always
    expire_in: 1 week
  needs:
    - tf:plan
  rules:
    - changes:
        - infra/**
```

## Issues Found

### 1. `tf:plan` is already defined — guide should not re-define it

`tf:plan` already exists in `.gitlab-ci.yml` from the Module 2 pipeline in `stage: test`. The guide re-defines it in `stage: build`, which would either conflict or confuse students about which version is authoritative.

Step 6 should only show `tf:plan-scan` as the new job to add.

### 2. Guide places `tf:plan` in the wrong stage

The guide shows `tf:plan` in `stage: build`. The existing pipeline correctly places it in `stage: test`. The pipeline stage order is:

```
validate → security-scan → test → build → image-scan → deploy
```

`tf:plan` must run in `test` before `tf:plan-scan` can consume its artifacts in `build`. The guide's version puts both jobs in `build`, which would require `needs` to enforce ordering within the same stage — an implicit dependency that students may not understand.

### 3. Guide uses `needs` instead of `dependencies`

The guide uses `needs: [tf:plan]` on `tf:plan-scan`. The existing pipeline uses `dependencies: [tf:plan]` throughout for artifact downloading. Both keywords download artifacts, but `dependencies` is the idiomatic choice when jobs are in sequential stages. Using `needs` within the same stage implies DAG mode and can cause unexpected parallelism behavior.

### 4. Missing `when: always` on artifacts

The actual `.gitlab-ci.yml` `tf:plan-scan` job includes `when: always` on artifacts so scan results are preserved even on failure. The guide omits `when: always`, meaning results would be lost if Checkov exits non-zero.

## What the Pipeline Already Contains

The `.gitlab-ci.yml` already has the correct `tf:plan-scan` job:

```yaml
tf:plan-scan:
  stage: build
  image: bridgecrew/checkov:latest
  script:
    - checkov -f infra/plan.json --framework terraform_plan
      --output cli --output json
      --output-file-path .
  artifacts:
    paths:
      - results_json.json
  dependencies:
    - tf:plan
  rules:
    - changes: ["infra/**"]
```

Note: the existing job is missing `when: always` on artifacts — this is a pre-existing gap.

## Required Fix

Remove the `tf:plan` block from Step 6 entirely — students already have it from Module 2. Show only `tf:plan-scan` as a new addition and note that `when: always` should be included on artifacts to preserve scan results on failure.
