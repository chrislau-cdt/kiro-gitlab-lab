import { describe, it, expect, mock } from "bun:test";
import app from "../src/index";

const mockHotels = [
  {
    hotelId: "hotel-1",
    name: "Grand Hotel",
    location: "Jakarta",
    pricePerNight: 150,
    availableRooms: 10,
    rating: 4.5,
  },
  {
    hotelId: "hotel-2",
    name: "Beach Resort",
    location: "Bali",
    pricePerNight: 250,
    availableRooms: 5,
    rating: 4.8,
  },
];

mock.module("../src/db/dynamodb", () => ({
  listHotels: () => Promise.resolve(mockHotels),
  getHotel: (id: string) =>
    Promise.resolve(mockHotels.find((h) => h.hotelId === id) || null),
  createReservation: () => Promise.resolve({}),
  getReservation: () => Promise.resolve(null),
  cancelReservation: () => Promise.resolve(null),
}));

describe("Hotels API", () => {
  it("GET / returns API info", async () => {
    const res = await app.request("/");
    expect(res.status).toBe(200);
    const body: any = await res.json();
    expect(body.message).toBe("Hotel Reservation API");
  });

  it("GET /health returns ok", async () => {
    const res = await app.request("/health");
    expect(res.status).toBe(200);
    const body: any = await res.json();
    expect(body.status).toBe("ok");
  });

  it("GET /hotels returns list of hotels", async () => {
    const res = await app.request("/hotels");
    expect(res.status).toBe(200);
    const body: any = await res.json();
    expect(body.hotels).toHaveLength(2);
    expect(body.hotels[0].name).toBe("Grand Hotel");
  });

  it("GET /hotels/:id returns a specific hotel", async () => {
    const res = await app.request("/hotels/hotel-1");
    expect(res.status).toBe(200);
    const body: any = await res.json();
    expect(body.hotel.name).toBe("Grand Hotel");
  });

  it("GET /hotels/:id returns 404 for non-existent hotel", async () => {
    const res = await app.request("/hotels/non-existent");
    expect(res.status).toBe(404);
    const body: any = await res.json();
    expect(body.error).toBe("Hotel not found");
  });
});
