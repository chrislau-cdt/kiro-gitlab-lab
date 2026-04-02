import { describe, it, expect, mock } from "bun:test";
import app from "../src/index";

const mockHotel = {
  hotelId: "hotel-1",
  name: "Grand Hotel",
  location: "Jakarta",
  pricePerNight: 150,
  availableRooms: 10,
  rating: 4.5,
};

const mockReservation = {
  reservationId: "res-123",
  hotelId: "hotel-1",
  guestName: "John Doe",
  checkIn: "2025-06-01",
  checkOut: "2025-06-05",
  isCancelled: false,
  createdAt: "2025-05-01T00:00:00.000Z",
  updatedAt: "2025-05-01T00:00:00.000Z",
};

const cancelledReservation = { ...mockReservation, isCancelled: true };

mock.module("../src/db/dynamodb", () => ({
  listHotels: () => Promise.resolve([mockHotel]),
  getHotel: (id: string) =>
    Promise.resolve(id === "hotel-1" ? mockHotel : null),
  createReservation: (data: Record<string, string>) =>
    Promise.resolve({
      ...mockReservation,
      hotelId: data.hotelId,
      guestName: data.guestName,
      checkIn: data.checkIn,
      checkOut: data.checkOut,
    }),
  getReservation: (id: string) =>
    Promise.resolve(id === "res-123" ? mockReservation : null),
  cancelReservation: (id: string) =>
    Promise.resolve(id === "res-123" ? cancelledReservation : null),
}));

describe("Reservations API", () => {
  it("POST /reservations creates a reservation", async () => {
    const res = await app.request("/reservations", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        hotelId: "hotel-1",
        guestName: "Jane Doe",
        checkIn: "2025-07-01",
        checkOut: "2025-07-05",
      }),
    });
    expect(res.status).toBe(201);
    const body: any = await res.json();
    expect(body.reservation.guestName).toBe("Jane Doe");
  });

  it("POST /reservations returns 400 for missing fields", async () => {
    const res = await app.request("/reservations", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ hotelId: "hotel-1" }),
    });
    expect(res.status).toBe(400);
    const body: any = await res.json();
    expect(body.errors.length).toBeGreaterThan(0);
  });

  it("POST /reservations returns 400 when checkOut is before checkIn", async () => {
    const res = await app.request("/reservations", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        hotelId: "hotel-1",
        guestName: "Jane Doe",
        checkIn: "2025-07-05",
        checkOut: "2025-07-01",
      }),
    });
    expect(res.status).toBe(400);
  });

  it("POST /reservations returns 404 for non-existent hotel", async () => {
    const res = await app.request("/reservations", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        hotelId: "non-existent",
        guestName: "Jane Doe",
        checkIn: "2025-07-01",
        checkOut: "2025-07-05",
      }),
    });
    expect(res.status).toBe(404);
  });

  it("GET /reservations/:id returns a reservation", async () => {
    const res = await app.request("/reservations/res-123");
    expect(res.status).toBe(200);
    const body: any = await res.json();
    expect(body.reservation.guestName).toBe("John Doe");
  });

  it("GET /reservations/:id returns 404 for non-existent reservation", async () => {
    const res = await app.request("/reservations/non-existent");
    expect(res.status).toBe(404);
  });

  it("PUT /reservations/:id/cancel cancels a reservation", async () => {
    const res = await app.request("/reservations/res-123/cancel", {
      method: "PUT",
    });
    expect(res.status).toBe(200);
    const body: any = await res.json();
    expect(body.reservation.isCancelled).toBe(true);
  });

  it("PUT /reservations/:id/cancel returns 404 for non-existent reservation", async () => {
    const res = await app.request("/reservations/non-existent/cancel", {
      method: "PUT",
    });
    expect(res.status).toBe(404);
  });
});
