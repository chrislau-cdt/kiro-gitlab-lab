---
trigger: fileSaved
pattern: "working-sample/src/**/*.ts"
description: Auto-lint TypeScript files on save
action: shell
command: "cd working-sample && bunx biome check src/"
---
