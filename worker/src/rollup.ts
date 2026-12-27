// Keeps the log small: positions older than KEEP_DAYS are folded into station_hops
// (average time between two consecutive stations, per weekday and hour) and then deleted.
//
// A "hop" is measured from the bus's own `next station` field: when it changes from X to Y the bus
// has just passed X. The time between two consecutive such events (X then Y) is the X -> Y travel time.
// Positions are logged once a minute, so each hop is accurate to about a minute.

import { cairoMinutes } from "./serviceHours";

export const KEEP_DAYS = 90;
const DAY_MS = 24 * 60 * 60 * 1000;
/** Ignore hops longer than this (a bus that left the route or the feed was down). */
const MAX_HOP_SEC = 2 * 60 * 60;
/** A position gap longer than this means we cannot tell when the station was passed. */
const MAX_GAP_MS = 3 * 60 * 1000;

/** Cairo's offset from UTC at an instant, in ms (handles summer time). */
export function cairoOffsetMs(at: number): number {
  const d = new Date(at);
  const utcMinutes = d.getUTCHours() * 60 + d.getUTCMinutes();
  let diff = cairoMinutes(d) - utcMinutes;
  if (diff < -12 * 60) diff += 24 * 60;
  if (diff > 12 * 60) diff -= 24 * 60;
  return diff * 60_000;
}

/** The SQL that turns one window of raw positions into hop rows. Bind: offsetMs, from, to, MAX_HOP_SEC. */
export const HOPS_SQL = `
INSERT INTO station_hops (route_id, go, from_station, to_station, weekday, hour, n, sum_sec, min_sec, max_sec)
SELECT route_id, go, from_station, to_station, wd, hr, COUNT(*), SUM(secs), MIN(secs), MAX(secs)
FROM (
  SELECT route_id, go, prev_from AS from_station, prev_to AS to_station,
         CAST(strftime('%w', (t0 + ?1) / 1000, 'unixepoch') AS INTEGER) AS wd,
         CAST(strftime('%H', (t0 + ?1) / 1000, 'unixepoch') AS INTEGER) AS hr,
         (t - t0) / 1000 AS secs
  FROM (
    SELECT route_id, go, from_station, t,
           LAG(t)            OVER w AS t0,
           LAG(from_station) OVER w AS prev_from,
           LAG(to_station)   OVER w AS prev_to
    FROM (
      -- one row each time a bus passes a station: it was heading to from_station, now to to_station
      SELECT bus_key, route_id, go, observed_at AS t, prev_next AS from_station, next_station_id AS to_station
      FROM (
        SELECT bus_key, route_id, go, observed_at, next_station_id,
               LAG(next_station_id) OVER b AS prev_next,
               LAG(observed_at)     OVER b AS prev_t
        FROM positions
        WHERE observed_at >= ?2 AND observed_at < ?3 AND next_station_id IS NOT NULL AND go IS NOT NULL
        WINDOW b AS (PARTITION BY bus_key ORDER BY observed_at)
      )
      WHERE prev_next IS NOT NULL AND prev_next != next_station_id AND observed_at - prev_t <= ${MAX_GAP_MS}
    )
    WINDOW w AS (PARTITION BY bus_key ORDER BY t)
  )
  -- the bus went X -> Y (previous event), and this event is it passing Y
  WHERE t0 IS NOT NULL AND prev_to = from_station
)
WHERE secs > 0 AND secs <= ?4
GROUP BY route_id, go, from_station, to_station, wd, hr
ON CONFLICT (route_id, go, from_station, to_station, weekday, hour) DO UPDATE SET
  n = n + excluded.n, sum_sec = sum_sec + excluded.sum_sec,
  min_sec = MIN(min_sec, excluded.min_sec), max_sec = MAX(max_sec, excluded.max_sec)`;

/**
 * Folds the oldest day of positions older than KEEP_DAYS into station_hops and deletes those rows.
 * Does one day per call (the cron calls it once a minute for an hour each night), so it catches up
 * by itself and never runs long. Returns the number of raw rows removed.
 */
export async function rollupOldestDay(db: D1Database, now: number): Promise<number> {
  const cutoff = now - KEEP_DAYS * DAY_MS;
  // Oldest row by id (ids grow with time), which reads ONE row. MIN(observed_at) scanned the whole table
  // on every run, 60 times a night, and used up D1's free 5 million reads a day.
  const oldest = await db.prepare(`SELECT observed_at AS t FROM positions ORDER BY id LIMIT 1`).first<{ t: number | null }>();
  if (!oldest?.t || oldest.t >= cutoff) return 0;
  const from = Math.floor(oldest.t / DAY_MS) * DAY_MS;
  const to = Math.min(from + DAY_MS, cutoff);
  const offset = cairoOffsetMs(from + DAY_MS / 2);
  const del = db.prepare(`DELETE FROM positions WHERE observed_at >= ?1 AND observed_at < ?2`).bind(from, to);
  // One atomic batch: the hops and the delete happen together, so a day is never counted twice.
  const results = await db.batch([
    db.prepare(HOPS_SQL).bind(offset, from, to, MAX_HOP_SEC),
    del,
    db.prepare(`DELETE FROM fetch_log WHERE observed_at < ?1`).bind(to),
  ]);
  return results[1].meta.changes ?? 0;
}
