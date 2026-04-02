---
step: 3
title: Run Trivy Locally
status: passed
---

## Execution

```bash
docker run --rm \
  -v /path/to/training-material:/scan \
  aquasec/trivy:0.58.1 \
  fs --severity CRITICAL,HIGH /scan
```

Also tested with `--scanners secret` and `--format json` to capture all output.

## Findings

**Result without package-lock.json: 0 vulnerabilities, 0 secrets detected**

```
INFO  Number of language-specific files  num=0
```

## Issues Found (Now Fixed in Guide)

### 1. Lodash CVEs not detected without package-lock.json

The project uses `bun.lock` as its lockfile. **Trivy does not support the bun.lock format** for dependency scanning. It only recognizes `package-lock.json` (npm) and `yarn.lock` (Yarn v1/v2) for Node.js projects.

### 2. Hardcoded AWS key not detected

`AKIAIOSFODNN7EXAMPLE` is the canonical AWS documentation example key. Trivy's secret scanner excludes this pattern as a known false-positive.

## Fix Applied

The guide's Step 3 has been updated to:

1. Explain the bun.lock limitation upfront
2. Show how to generate `package-lock.json` without affecting bun workflows:
   ```bash
   npm install --package-lock-only
   ```
3. Show correct expected findings after package-lock.json is present (lodash CVE-2021-23337 only)
4. Note that `AKIAIOSFODNN7EXAMPLE` is allowlisted and will not appear
