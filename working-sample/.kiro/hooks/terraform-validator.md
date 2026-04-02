---
trigger: fileSaved
pattern: "**/*.tf"
description: Auto-validate Terraform files on save
action: shell
command: "cd infra && terraform fmt -check && terraform validate"
---
