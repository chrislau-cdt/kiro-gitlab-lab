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

const createdReservations: Record<string, any> = {};

mock.module("../src/db/dynamodb", () => ({
  listHotels: () => Promise.resolve(mockHotels),
  getHotel: (id: string) =>
    Promise.resolve(mockHotels.find((h) => h.hotelId === id) || null),
  createReservation: (data: Record<string, string>) => {
    const reservation = {
      reservationId: "res-" + Date.now(),
      hotelId: data.hotelId,
      guestName: data.guestName,
      checkIn: data.checkIn,
      checkOut: data.checkOut,
      isCancelled: false,
      createdAt: new Date().toISOString(),
      updatedAt: new Date().toISOString(),
    };
    createdReservations[reservation.reservationId] = reservation;
    return Promise.resolve(reservation);
  },
  getReservation: (id: string) =>
    Promise.resolve(createdReservations[id] || null),
  cancelReservation: (id: string) => {
    if (createdReservations[id]) {
      createdReservations[id].isCancelled = true;
      return Promise.resolve(createdReservations[id]);
    }
    return Promise.resolve(null);
  },
}));

describe("User flow: list hotels and create a reservation", () => {
  it("lists all available hotels, picks one, and books it", async () => {
    // Step 1: User lists all hotels
    const listRes = await app.request("/hotels");
    expect(listRes.status).toBe(200);
    const listBody: any = await listRes.json();
    expect(listBody.hotels).toHaveLength(2);

    // Step 2: User picks the first hotel
    const selectedHotel = listBody.hotels[0];
    expect(selectedHotel.hotelId).toBe("hotel-1");
    expect(selectedHotel.availableRooms).toBeGreaterThan(0);

    // Step 3: User creates a reservation for that hotel
    const createRes = await app.request("/reservations", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        hotelId: selectedHotel.hotelId,
        guestName: "Alice Smith",
        checkIn: "2026-08-01",
        checkOut: "2026-08-05",
      }),
    });
    expect(createRes.status).toBe(201);
    const createBody: any = await createRes.json();
    expect(createBody.reservation.hotelId).toBe(selectedHotel.hotelId);
    expect(createBody.reservation.guestName).toBe("Alice Smith");
    expect(createBody.reservation.isCancelled).toBe(false);

    // Step 4: User verifies the reservation exists
    const getRes = await app.request(
      `/reservations/${createBody.reservation.reservationId}`,
    );
    expect(getRes.status).toBe(200);
    const getBody: any = await getRes.json();
    expect(getBody.reservation.reservationId).toBe(
      createBody.reservation.reservationId,
    );
  });
});
