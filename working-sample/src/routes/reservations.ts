import { Hono } from "hono";
import {
  createReservation,
  getReservation,
  cancelReservation,
  getHotel,
} from "../db/dynamodb";
import { validateReservation } from "../middleware/validator";
import type { CreateReservationRequest } from "../types";

const reservations = new Hono();

reservations.post("/", validateReservation, async (c) => {
  const body = await c.req.json<CreateReservationRequest>();

  const hotel = await getHotel(body.hotelId);
  if (!hotel) {
    return c.json({ error: "Hotel not found" }, 404);
  }

  const reservation = await createReservation(body);
  return c.json({ reservation }, 201);
});

reservations.get("/:id", async (c) => {
  const reservationId = c.req.param("id");
  const reservation = await getReservation(reservationId);

  if (!reservation) {
    return c.json({ error: "Reservation not found" }, 404);
  }

  return c.json({ reservation });
});

reservations.put("/:id/cancel", async (c) => {
  const reservationId = c.req.param("id");
  const existing = await getReservation(reservationId);

  if (!existing) {
    return c.json({ error: "Reservation not found" }, 404);
  }

  if (existing.isCancelled) {
    return c.json({ error: "Reservation is already cancelled" }, 400);
  }

  const reservation = await cancelReservation(reservationId);
  return c.json({ reservation });
});

export default reservations;
