import { Hono } from "hono";
import { logger } from "hono/logger";
import { errorHandler } from "./middleware/error-handler";
import hotels from "./routes/hotels";
import reservations from "./routes/reservations";

const app = new Hono();

app.use("*", logger());
app.use("*", errorHandler);

app.get("/", (c) => {
  return c.json({ message: "Hotel Reservation API", version: "1.0.0" });
});

app.get("/health", (c) => {
  return c.json({ status: "ok" });
});

app.route("/hotels", hotels);
app.route("/reservations", reservations);

export default {
  fetch: app.fetch,
  port: 3001,
};
