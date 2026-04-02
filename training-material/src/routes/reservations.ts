import { Hono } from "hono";
import {
  createReservation,
  getReservation,
  cancelReservation,
  getHotel,
} from "../db/dynamodb";
import type { CreateReservationRequest } from "../types";

const reservations = new Hono();

// FLAW: No input validation middleware
reservations.post("/", async (c) => {
  const body = await c.req.json<CreateReservationRequest>();

  // FLAW: No validation of required fields
  // FLAW: No check if hotel exists before booking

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

// FLAW: No check if reservation is already cancelled
reservations.put("/:id/cancel", async (c) => {
  const reservationId = c.req.param("id");
  const reservation = await cancelReservation(reservationId);

  if (!reservation) {
    return c.json({ error: "Reservation not found" }, 404);
  }

  return c.json({ reservation });
});

export default reservations;
