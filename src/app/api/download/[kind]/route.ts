import { sql } from "drizzle-orm";
import { db } from "@/db";
import { downloads } from "@/db/schema";

const FILES: Record<string, string> = {
  apk: "/downloads/PetArena-testkey.apk",
  source: "/downloads/PetArena-source.zip",
};

export async function GET(_request: Request, context: { params: Promise<{ kind: string }> }) {
  const { kind } = await context.params;
  if (!Object.hasOwn(FILES, kind)) {
    return Response.json({ error: "پرونده پیدا نشد." }, { status: 404 });
  }
  try {
    await db
      .insert(downloads)
      .values({ kind, count: 1 })
      .onConflictDoUpdate({ target: downloads.kind, set: { count: sql`${downloads.count} + 1` } });
  } catch (error) {
    // Counting must never block a download.
    console.error("download counter failed", error);
  }
  // Relative redirect so it keeps working behind a proxy.
  return new Response(null, { status: 302, headers: { Location: FILES[kind] } });
}
