import type { Context, Next } from "hono";

export async function errorHandler(c: Context, next: Next) {
  try {
    await next();
  } catch (error) {
    console.error("Unhandled error:", error);

    const status = error instanceof Error && "status" in error
      ? (error as { status: number }).status
      : 500;

    const message = error instanceof Error
      ? error.message
      : "Internal server error";

    return c.json({ error: message }, status as 400);
  }
}
