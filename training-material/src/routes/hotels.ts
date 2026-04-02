import { Hono } from "hono";
import { listHotels, getHotel } from "../db/dynamodb";

const hotels = new Hono();

hotels.get("/", async (c) => {
  // FLAW: No error handling
  const items = await listHotels();
  return c.json({ hotels: items });
});

hotels.get("/:id", async (c) => {
  const hotelId = c.req.param("id");
  // FLAW: No error handling
  const hotel = await getHotel(hotelId);

  if (!hotel) {
    return c.json({ error: "Hotel not found" }, 404);
  }

  return c.json({ hotel });
});

export default hotels;
