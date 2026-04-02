# Module 5 Validation Summary

Executed: 2026-04-01
Trivy version: 0.58.1
Docker version: 28.3.2

| Step | Description              | Status      |
| ---- | ------------------------ | ----------- |
| 1    | Fix the Dockerfile       | passed      |
| 2    | Kaniko Build in CI       | passed      |
| 3    | Verify app:image-scan Job | passed      |
| 4    | Compare Image Sizes       | passed      |

---

## Step 1 — Passed

Multi-stage Dockerfile built successfully. Verified:
- Image runs as `appuser` (non-root), old image ran as `root`
- `bun install --frozen-lockfile` resolves all 93 packages cleanly
- Only `node_modules`, `package.json`, and `src/` copied to final image

---

## Step 2 — Fixed (guides updated)

Two issues were found and resolved:

1. **Missing `--destination` flags** in the guide's `app:build` snippet — required for `app:push-ecr` to function even with `--no-push`
2. **Misleading framing** — guide said "remove docker:dind and replace with Kaniko" but Kaniko was already set up in Module 2

**Actions taken:**
- `guides/module-5-build-scan.md` Step 2 rewritten as "Verify the Kaniko Build Job" with correct YAML including `--destination` flags
- `guides/module-2-gitlab-ci.md` Step 5 updated with a note on `--destination` purpose and a cross-reference to Module 5

---

## Step 3 — Fixed (guide and pipeline updated)

Three issues found and resolved:

1. **Missing `when: always`** on `app:image-scan` artifacts — scan results were lost on Trivy non-zero exit
2. **`needs` → `dependencies`** — guide used `needs`; pipeline uses `dependencies` throughout for sequential stages
3. **Misleading framing** — job already existed; step reframed as verification + update

**Actions taken:**
- `.gitlab-ci.yml` updated: added `when: always` and `expire_in: 1 week` to `app:image-scan` artifacts
- `guides/module-5-build-scan.md` Step 3 rewritten with correct YAML (`dependencies`, `when: always`) and reframed as a verification step

---

## Step 4 — Fixed (guide updated)

Four issues found and resolved:

1. **Size estimates wrong:** `node:18` is 1.19 GB (guide said ~900 MB); `oven/bun:1-alpine` is 124 MB (guide said ~150 MB)
2. **Scan commands assumed local Trivy:** guide used bare `trivy image` — updated to `docker run aquasec/trivy:latest image`
3. **lodash CVE not mentioned:** `lodash@4.17.20` triggers CVE-2021-23337 (HIGH) — Trivy exits code 1 in CI until upgraded to `4.17.21`
4. **`Dockerfile.old` not created:** guide told students to build from `Dockerfile.old` without ever instructing them to save the original

**Actions taken:**
- `guides/module-5-build-scan.md` Step 4 updated with corrected sizes, Docker-based scan commands, lodash CVE note, and `cp Dockerfile Dockerfile.old` instruction
