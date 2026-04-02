# Step 7: Fix tf:apply with Manual Approval and Plan File

## Status: passed

## Validation

The module guide correctly shows:

- `when: manual` for human approval gate
- `environment: production` for environment protection
- `id_tokens` for OIDC
- `terraform apply tfplan` using saved plan file
- `dependencies: [tf:plan]`

This matches the correct reference. No changes needed.
