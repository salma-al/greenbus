// Turns each minute's bus positions into two kinds of long-term facts:
//   dwells          a bus that stays put for a while (the rest at the end of the line), with how long
//   station_passes  when each bus passed each station, so the real gap between buses can be measured
// Pure planning (planTracking) is separate from the database so it can be tested.

import { cairoOffsetMs } from "./rollup";
import type { Bus } from "./greenbus";

export const STILL_METERS = 60; // moving less than this counts as standing still
export const MIN_DWELL_MS = 3 * 60_000; // standing this long counts as a dwell
export const LOST_AFTER_MS = 3 * 60_000; // a bus missing this long from the feed is closed as lost

export interface TrackRow {
  bus_key: string;
  anchor_lat: number;
  anchor_lng: number;
  still_since: number;
  seen_at: number;
  next_station_id: string | null;
  dwell_start: number | null;
}

export interface Plan {
  sql: string;
  params: (string | number | null)[];
}

export function meters(aLat: number, aLng: number, bLat: number, bLng: number): number {
  const r = 6371000;
  const rad = Math.PI / 180;
  const dLat = (bLat - aLat) * rad;
  const dLng = (bLng - aLng) * rad;
  const h = Math.sin(dLat / 2) ** 2 + Math.cos(aLat * rad) * Math.cos(bLat * rad) * Math.sin(dLng / 2) ** 2;
  return 2 * r * Math.asin(Math.sqrt(h));
}

/** Weekday (0 = Sunday) and hour in Cairo for an instant. */
export function cairoWhen(at: number): { weekday: number; hour: number } {
  const d = new Date(at + cairoOffsetMs(at));
  return { weekday: d.getUTCDay(), hour: d.getUTCHours() };
}

export interface BusNow {
  key: string;
  routeId: string;
  go: number | null;
  busNum: string | null;
  lat: number;
  lng: number;
  nextStationId: string | null;
}

export function busNow(b: Bus, nextStationId: string | null): BusNow {
  return { key: b.key, routeId: b.routeId, go: b.go, busNum: b.busNum, lat: b.lat, lng: b.lng, nextStationId };
}

/** Works out what to write for this minute. `prev` is every row of bus_track as it stood. */
export function planTracking(prev: TrackRow[], buses: BusNow[], now: number): Plan[] {
  const plans: Plan[] = [];
  const before = new Map(prev.map((r) => [r.bus_key, r]));
  const seen = new Set<string>();
  const when = cairoWhen(now);

  for (const b of buses) {
    seen.add(b.key);
    let p = before.get(b.key);
    if (p && now - p.seen_at >= LOST_AFTER_MS) p = undefined; // gone for a while (e.g. overnight): start fresh; the loop below closes its old wait
    let anchorLat = b.lat;
    let anchorLng = b.lng;
    let stillSince = now;
    let dwellStart: number | null = null;

    if (p) {
      // A bus that passed a station: its "next" station changed.
      if (p.next_station_id && b.nextStationId && p.next_station_id !== b.nextStationId) {
        plans.push({
          sql: `INSERT OR IGNORE INTO station_passes (route_id, go, station_id, bus_key, passed_at, weekday, hour) VALUES (?,?,?,?,?,?,?)`,
          params: [b.routeId, b.go, p.next_station_id, b.key, now, when.weekday, when.hour],
        });
      }
      if (meters(p.anchor_lat, p.anchor_lng, b.lat, b.lng) <= STILL_METERS) {
        anchorLat = p.anchor_lat;
        anchorLng = p.anchor_lng;
        stillSince = p.still_since;
        dwellStart = p.dwell_start;
        if (dwellStart === null && now - stillSince >= MIN_DWELL_MS) {
          dwellStart = stillSince;
          const w = cairoWhen(stillSince);
          plans.push({
            sql: `INSERT OR IGNORE INTO dwells (bus_key, start_at, route_id, go, bus_num, lat, lng, next_station_id, last_seen_at, weekday, hour) VALUES (?,?,?,?,?,?,?,?,?,?,?)`,
            params: [b.key, stillSince, b.routeId, b.go, b.busNum, anchorLat, anchorLng, b.nextStationId, now, w.weekday, w.hour],
          });
        } else if (dwellStart !== null) {
          plans.push({ sql: `UPDATE dwells SET last_seen_at = ? WHERE bus_key = ? AND start_at = ?`, params: [now, b.key, dwellStart] });
        }
      } else if (p.dwell_start !== null) {
        // It moved: the wait is over.
        plans.push({
          sql: `UPDATE dwells SET end_at = ?, ended_by = 'moved' WHERE bus_key = ? AND start_at = ?`,
          params: [now, b.key, p.dwell_start],
        });
      }
    }
    plans.push({
      sql: `INSERT OR REPLACE INTO bus_track (bus_key, anchor_lat, anchor_lng, still_since, seen_at, next_station_id, dwell_start) VALUES (?,?,?,?,?,?,?)`,
      params: [b.key, anchorLat, anchorLng, stillSince, now, b.nextStationId, dwellStart],
    });
  }

  // Buses that stopped showing up (or came back after a long gap): close open waits, forget buses that are still gone.
  for (const p of prev) {
    if (now - p.seen_at < LOST_AFTER_MS) continue;
    if (p.dwell_start !== null) {
      plans.push({
        sql: `UPDATE dwells SET end_at = ?, ended_by = 'lost' WHERE bus_key = ? AND start_at = ? AND end_at IS NULL`,
        params: [p.seen_at, p.bus_key, p.dwell_start],
      });
    }
    if (!seen.has(p.bus_key)) plans.push({ sql: `DELETE FROM bus_track WHERE bus_key = ?`, params: [p.bus_key] });
  }
  return plans;
}

export async function trackBuses(db: D1Database, buses: BusNow[], now: number): Promise<void> {
  const prev = (await db.prepare(`SELECT * FROM bus_track`).all<TrackRow>()).results;
  const plans = planTracking(prev, buses, now);
  if (plans.length) await db.batch(plans.map((p) => db.prepare(p.sql).bind(...p.params)));
}
