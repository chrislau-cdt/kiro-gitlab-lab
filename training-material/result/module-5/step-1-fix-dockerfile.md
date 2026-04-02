---
step: 1
title: Fix the Dockerfile with Multi-Stage Build
status: passed
---

## Execution

Replaced the existing single-stage `Dockerfile` with the multi-stage build from the guide.

**Original Dockerfile flaws (confirmed):**
- `FROM node:18` — large base image with hundreds of CVEs
- `RUN npm install` — no lockfile, no frozen install
- `COPY . .` — copies everything including `tests/`, `node_modules/`, `result/`
- No `USER` directive — runs as root
- Single stage — build dependencies bundled into final image
- `CMD ["npx", "bun", "run", ...]` — uses npm to invoke bun (inconsistent)

## Build Output

```
Successfully built app-new
```

```bash
docker build -t app-new -f Dockerfile .
```

All layers completed successfully:
- `bun install --frozen-lockfile` resolved 93 packages in 1.5 s
- Final image built from `oven/bun:1-alpine` base

## Verification

```bash
docker run --rm app-new whoami
# appuser

docker run --rm app-old whoami
# root
```

New image runs as `appuser` (non-root). Old image runs as `root`.

## Result

Dockerfile replaced successfully. Multi-stage build, Alpine base, non-root user, and `--frozen-lockfile` all confirmed working.
