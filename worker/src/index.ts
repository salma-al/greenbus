// GreenBus backend: the only thing that talks to the official Green Bus API.
//
//   GET /v1/routes  route lines and stations (changes rarely, cached 1 h)
//   GET /v1/live    current buses (fresh at most every 5 s, shared by every phone)
//   GET /v1/search?q=  place search (OpenStreetMap Nominatim, Egypt only, cached 1 day)
//   GET /v1/waits   how long buses have been seen waiting (from our own log)
//   GET /health     upstream status
//
// A cron trigger runs once a minute and logs bus positions to D1 during service hours.

import { busesOf, toRoute, type Bus, type Snapshot } from "./greenbus";
import { cairoMinutes, inServiceHours } from "./serviceHours";
import { MIN_INTERVAL_MS } from "./config";
import { rollupOldestDay } from "./rollup";
import { busNow, trackBuses } from "./tracking";

export { Upstream } from "./upstream";

const CORS = { "Access-Control-Allow-Origin": "*" };

/** Asks the single Upstream Durable Object for data no older than `maxAgeMs`. */
async function snapshot(env: Env, maxAgeMs: number): Promise<Snapshot> {
  const stub = env.UPSTREAM.get(env.UPSTREAM.idFromName("singleton"));
  // The RPC stub can't type `unknown[]` fields, so restate the real return type.
  return (await stub.getSnapshot(maxAgeMs)) as unknown as Snapshot;
}

function json(body: unknown, maxAgeSec: number, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      ...CORS,
      "Content-Type": "application/json; charset=utf-8",
      "Cache-Control": `public, max-age=${maxAgeSec}`,
    },
  });
}

export function liveBody(snap: Snapshot, now = Date.now()) {
  return {
    fetchedAt: new Date(snap.fetchedAt).toISOString(),
    ageSec: Math.round((now - snap.fetchedAt) / 1000),
    stale: snap.stale,
    buses: busesOf(snap.trips).map(({ raw: _raw, ...bus }) => bus),
  };
}

/** Serves from this data centre's cache when possible, so most requests never reach the Durable Object. */
async function cached(request: Request, ctx: ExecutionContext, make: () => Promise<Response>): Promise<Response> {
  const cache = caches.default;
  const key = new Request(new URL(request.url).toString(), { method: "GET" });
  const hit = await cache.match(key);
  if (hit) return hit;
  const res = await make();
  if (res.ok) ctx.waitUntil(cache.put(key, res.clone()));
  return res;
}

/** The station the bus says it is heading to (kept as text; ids may be numbers). */
function nextStationId(raw: Record<string, unknown>): string | null {
  const v = raw["nextStationId"];
  return v === undefined || v === null ? null : String(v);
}

export async function logPositions(db: D1Database, snap: Snapshot | null, error: string | null, now: number): Promise<number> {
  const buses: Bus[] = snap && !snap.stale ? busesOf(snap.trips) : [];
  const statements = buses.map((b) =>
    db
      .prepare(
        `INSERT INTO positions (observed_at, reported_at, route_id, line, bus_key, lat, lng, heading, speed_kmh, bus_num, go, next_station_id)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      )
      .bind(snap!.fetchedAt, b.reportedAt, b.routeId, b.line, b.key, b.lat, b.lng, b.heading, b.speedKmh, b.busNum, b.go, nextStationId(b.raw)),
  );
  statements.push(
    db
      .prepare(`INSERT OR REPLACE INTO fetch_log (observed_at, ok, stale, bus_count, error) VALUES (?, ?, ?, ?, ?)`)
      .bind(now, snap ? 1 : 0, snap?.stale ? 1 : 0, buses.length, error),
  );
  await db.batch(statements);
  // Waits and gaps are best-effort: never let them stop the position log.
  if (!error) await trackBuses(db, buses.map((b) => busNow(b, nextStationId(b.raw))), now).catch(() => undefined);
  return buses.length;
}

export default {
  async fetch(request, env, ctx): Promise<Response> {
    const url = new URL(request.url);
    if (request.method === "OPTIONS") return new Response(null, { headers: { ...CORS, "Access-Control-Allow-Methods": "GET" } });
    if (request.method !== "GET") return json({ error: "method not allowed" }, 0, 405);

    try {
      switch (url.pathname) {
        case "/v1/live":
          return await cached(request, ctx, async () => {
            const snap = await snapshot(env, MIN_INTERVAL_MS);
            return json(liveBody(snap), MIN_INTERVAL_MS / 1000);
          });
        case "/v1/routes":
          return await cached(request, ctx, async () => {
            // Route data barely changes, so accept a snapshot up to 1 h old.
            const snap = await snapshot(env, 60 * 60_000);
            return json({ routes: snap.trips.map(toRoute) }, 3600);
          });
        case "/v1/search": {
          const q = (url.searchParams.get("q") ?? "").trim().slice(0, 80);
          if (q.length < 2) return json({ places: [] }, 60);
          return await cached(request, ctx, async () => {
            const res = await fetch(
              `https://nominatim.openstreetmap.org/search?format=jsonv2&limit=6&countrycodes=eg&accept-language=en&q=${encodeURIComponent(q)}`,
              { headers: { "User-Agent": "GreenBus/1.0 (rider app; place search)" } },
            );
            if (!res.ok) return json({ error: "search unavailable" }, 0, 503);
            const rows = (await res.json()) as { display_name: string; lat: string; lon: string }[];
            const places = rows.map((r) => {
              const [name, ...rest] = r.display_name.split(", ");
              return { name, area: rest.slice(0, 2).join(", "), lat: Number(r.lat), lng: Number(r.lon) };
            });
            return json({ places }, 86400);
          });
        }
        case "/v1/waits":
          // What the log has learned so far: how long buses wait, by line, direction, weekday and Cairo hour.
          return await cached(request, ctx, async () => {
            const since = Date.now() - 60 * 86_400_000;
            const rows = await env.DB.prepare(
              `SELECT route_id AS routeId, go, next_station_id AS nextStationId, weekday, hour,
                      COUNT(*) AS n, ROUND(AVG((end_at - start_at) / 60000.0), 1) AS avgMin,
                      ROUND(MIN((end_at - start_at) / 60000.0), 1) AS minMin, ROUND(MAX((end_at - start_at) / 60000.0), 1) AS maxMin
               FROM dwells WHERE end_at IS NOT NULL AND ended_by = 'moved' AND start_at >= ?
               GROUP BY route_id, go, next_station_id, weekday, hour`,
            )
              .bind(since)
              .all();
            return json({ waits: rows.results }, 600);
          });
        case "/health": {
          const snap = await snapshot(env, 60_000);
          return json({ ok: !snap.stale, fetchedAt: new Date(snap.fetchedAt).toISOString() }, 0);
        }
        default:
          return json({ error: "not found" }, 60, 404);
      }
    } catch (err) {
      return json({ error: "upstream unavailable", detail: String(err) }, 0, 503);
    }
  },

  async scheduled(controller, env, ctx): Promise<void> {
    // 03:00-03:59 Cairo (outside service hours): fold one old day into station_hops per run.
    const cairoHour = Math.floor(cairoMinutes(new Date(controller.scheduledTime)) / 60);
    if (cairoHour === 3) ctx.waitUntil(rollupOldestDay(env.DB, Date.now()).catch(() => 0));
    if (!inServiceHours(new Date(controller.scheduledTime), env.SERVICE_START, env.SERVICE_END)) return;
    const now = Date.now();
    let snap: Snapshot | null = null;
    let error: string | null = null;
    try {
      // Reuse whatever the live map fetched in the last 30 s instead of calling again.
      snap = await snapshot(env, 30_000);
    } catch (err) {
      error = String(err);
    }
    ctx.waitUntil(logPositions(env.DB, snap, error, now));
  },
} satisfies ExportedHandler<Env>;
