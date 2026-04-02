---
step: 4c
title: Add Input Validation to the Reservations Route
status: passed
---

## Execution

Reviewed `src/routes/reservations.ts`. The POST `/` handler accepted any body without validation.

## Issue Found

```typescript
// BEFORE — no validation
reservations.post("/", async (c) => {
  const body = await c.req.json<CreateReservationRequest>();
  // FLAW: No validation of required fields
  // FLAW: No check if hotel exists before booking
  const reservation = await createReservation(body);
  return c.json({ reservation }, 201);
});
```

## Fix Applied

Added validation for all four `CreateReservationRequest` fields (`hotelId`, `guestName`, `checkIn`, `checkOut`), date range logic, and a hotel existence check before writing to DynamoDB.

```typescript
reservations.post("/", async (c) => {
  const body = await c.req.json<CreateReservationRequest>();
  const { hotelId, guestName, checkIn, checkOut } = body;

  if (!hotelId || typeof hotelId !== "string" || hotelId.trim().length === 0) {
    return c.json({ error: "hotelId is required" }, 400);
  }
  if (!guestName || typeof guestName !== "string" || guestName.trim().length === 0) {
    return c.json({ error: "guestName is required" }, 400);
  }
  if (!checkIn || isNaN(Date.parse(checkIn))) {
    return c.json({ error: "Valid checkIn date is required" }, 400);
  }
  if (!checkOut || isNaN(Date.parse(checkOut))) {
    return c.json({ error: "Valid checkOut date is required" }, 400);
  }
  if (new Date(checkOut) <= new Date(checkIn)) {
    return c.json({ error: "checkOut must be after checkIn" }, 400);
  }

  const hotel = await getHotel(hotelId);
  if (!hotel) {
    return c.json({ error: "Hotel not found" }, 404);
  }

  const reservation = await createReservation(body);
  return c.json({ reservation }, 201);
});
```

## Guide Update

The original guide had two errors:

1. **Wrong schema**: Validated `name`, `date`, `partySize`, `email` — none of which exist in `CreateReservationRequest`. Applying the guide's code would validate fields that are never sent and ignore the actual required fields.

2. **Wrong framework**: Used Express syntax (`req.body`, `res.status(400).json(...)`) — incompatible with Hono. The correct Hono pattern is `c.req.json()` and `c.json({}, 400)`.

The guide has been corrected to use the actual schema fields and Hono API.
