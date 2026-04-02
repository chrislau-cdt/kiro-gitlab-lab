---
step: 4d
title: Remove the Unused lodash Dependency
status: passed
---

## Execution

Checked `package.json` for lodash and searched source for any usage.

## Issue Found

`lodash@4.17.20` — known HIGH severity CVEs (CVE-2021-23337, CVE-2020-8203, prototype pollution).

```bash
grep -r "lodash" src/ tests/
# (no output)
```

Lodash is not imported or used anywhere in the application.

## Fix Applied

```bash
bun remove lodash
```

Removed from `package.json`. No replacement needed — the codebase has zero lodash usage.

## Guide Update

The original guide listed `bun update lodash` as the first option and removal as secondary. Since lodash is provably unused (`grep` returns nothing), updating would keep a dead dependency in the bundle. The guide has been corrected to recommend removal as the primary action, with the `grep` check shown first so students can confirm it is safe to remove before acting.
