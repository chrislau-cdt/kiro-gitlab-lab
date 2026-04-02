---
step: 4b
title: Add Logger and Error Handler to index.ts
status: passed
---

## Execution

Reviewed `src/index.ts`. No error handler or logger middleware was present.

## Issue Found

```typescript
// BEFORE — missing middleware
const app = new Hono();
// FLAW: No logger middleware
// FLAW: No error handler middleware
```

Without a centralized error handler, unhandled exceptions bubble up as empty 500 responses and can expose stack traces to clients.

## Fix Applied

```typescript
import { logger } from "hono/logger";

app.use("*", logger());

app.onError((err, c) => {
  console.error(`[ERROR] ${c.req.method} ${c.req.path}:`, err.message);
  return c.json(
    {
      error: "Internal Server Error",
      message: process.env.NODE_ENV === "development" ? err.message : undefined,
    },
    500
  );
});
```

## Guide Update

The original guide showed Express.js code (`app.use((err, req, res, next) => ...)`) which is incompatible with this codebase. The app uses **Hono**, which has a different error handling API (`app.onError()`) and a different logger middleware (`hono/logger`).

The guide has been updated to show the correct Hono APIs and the full updated `index.ts` structure so students can apply it without needing to adapt the syntax.
