import { integer, pgTable, text } from "drizzle-orm/pg-core";

export const downloads = pgTable("downloads", {
  kind: text("kind").primaryKey(),
  count: integer("count").notNull().default(0),
});
