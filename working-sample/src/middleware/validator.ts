import type { Context, Next } from "hono";
import type { CreateReservationRequest } from "../types";

const DATE_REGEX = /^\d{4}-\d{2}-\d{2}$/;

export async function validateReservation(c: Context, next: Next) {
  const body = await c.req.json<CreateReservationRequest>();

  const errors: string[] = [];

  if (!body.hotelId || typeof body.hotelId !== "string") {
    errors.push("hotelId is required and must be a string");
  }

  if (!body.guestName || typeof body.guestName !== "string" || body.guestName.trim().length === 0) {
    errors.push("guestName is required and must be a non-empty string");
  }

  if (!body.checkIn || !DATE_REGEX.test(body.checkIn)) {
    errors.push("checkIn is required and must be in YYYY-MM-DD format");
  }

  if (!body.checkOut || !DATE_REGEX.test(body.checkOut)) {
    errors.push("checkOut is required and must be in YYYY-MM-DD format");
  }

  if (body.checkIn && body.checkOut && body.checkIn >= body.checkOut) {
    errors.push("checkOut must be after checkIn");
  }

  if (errors.length > 0) {
    return c.json({ errors }, 400);
  }

  await next();
}
