import { Hono } from "hono";
import hotels from "./routes/hotels";
import reservations from "./routes/reservations";

const app = new Hono();

// FLAW: No logger middleware
// FLAW: No error handler middleware

app.get("/", (c) => {
  return c.json({ message: "Hotel Reservation API", version: "1.0.0" });
});

app.route("/hotels", hotels);
app.route("/reservations", reservations);

export default {
  fetch: app.fetch,
  port: 3001,
};
