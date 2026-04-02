---
step: 3
title: Verify and Update app:image-scan Job
status: passed
---

## Execution

Compared the guide's `app:image-scan` YAML against the existing `.gitlab-ci.yml` and identified three issues.

## Issues Found

### 1. Missing `when: always` on artifacts

The existing job was missing `when: always` and `expire_in: 1 week` on the artifacts block. Scan results were discarded whenever Trivy found vulnerabilities (exit code 1) — exactly when they are most needed.

### 2. Guide used `needs` instead of `dependencies`

The guide specified `needs: [app:build]`. The pipeline uses `dependencies: [app:build]` throughout for sequential artifact passing. Using `needs` in this context can cause unintended parallel execution behaviour and is inconsistent with the rest of the pipeline.

### 3. Step framing — job already existed

The guide presented `app:image-scan` as a new job to add. It was already present in `.gitlab-ci.yml`. The step should be framed as a verification + update step.

## Actions Taken

### `.gitlab-ci.yml` updated

Added `when: always` and `expire_in: 1 week` to `app:image-scan` artifacts:

```yaml
  artifacts:
    paths:
      - trivy-image-results.json
      - sbom.json
    when: always        # added
    expire_in: 1 week   # added
```

### `guides/module-5-build-scan.md` Step 3 updated

- Title changed from "Add app:image-scan Job" to "Verify and Update app:image-scan Job"
- Step reframed as a verification of the existing job with a specific update to add `when: always`
- Changed `needs` → `dependencies` in the YAML example
- Added a note explaining why `dependencies` is preferred over `needs` in sequential stages
