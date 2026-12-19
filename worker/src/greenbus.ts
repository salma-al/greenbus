// Types and parsing for the official Green Bus API.
//
// Observed in a capture on 2026-12-18 (see README "Upstream API"):
//   GET https://greens.sevenstars-travel.com/system/api/v1/users/getNearestBusAndTripV2.php
//       ?lat=<lat>&lng=<lng>&language=en
// No login, no auth header. Response: { state, trip_arr[], error[] }.
//
// The fields inside `bus_data` have NOT been seen yet (no buses were running during
// the capture), so `extractBus` guesses common key names and keeps the raw object.
// Tighten it once a capture with running buses is available.

import { decodePolyline } from "./polyline";

export interface RawStation {
  id: string;
  name: string;
  trip_id: string;
  lat: string;
  lng: string;
  type: string; // "go" | "back" (only "go" seen so far)
  station_id: string;
  station_name: string;
}

export interface RawTrip {
  id: string;
  name: string;
  line_title: string;
  price: string;
  backgroundColor: string;
  from_place: string;
  to_place: string;
  polylineCodeGo: string;
  polylineCodeBack: string;
  pointsStation: RawStation[];
  bus_data: unknown[];
}

export interface RawResponse {
  state: string;
  trip_arr: RawTrip[];
  error: unknown[];
}

export interface Station {
  id: string;
  order: number;
  name: string;
  direction: string;
  lat: number;
  lng: number;
}

export interface Route {
  id: string;
  line: string;
  name: string;
  color: string;
  priceEgp: number | null;
  from: string;
  to: string;
  go: [number, number][];
  back: [number, number][];
  stations: Station[];
}

export interface Bus {
  key: string;
  routeId: string;
  line: string;
  lat: number;
  lng: number;
  heading: number | null;
  speedKmh: number | null;
  reportedAt: string | null;
  /** The bus's number on the line, e.g. "62" (from the capture of 19 Dec). */
  busNum: string | null;
  /** The feed's own direction flag, 1 or 0 (seen in the 19 Dec capture; which is which is not confirmed). */
  go: number | null;
  raw: Record<string, unknown>;
}

export interface Snapshot {
  fetchedAt: number; // unix ms when the upstream answered
  stale: boolean; // true when the latest upstream call failed and this is older data
  trips: RawTrip[];
}

export function isRawResponse(value: unknown): value is RawResponse {
  return (
    typeof value === "object" &&
    value !== null &&
    (value as RawResponse).state === "success" &&
    Array.isArray((value as RawResponse).trip_arr)
  );
}

const num = (v: unknown): number | null => {
  if (typeof v === "number") return Number.isFinite(v) ? v : null;
  if (typeof v === "string" && v.trim() !== "") {
    const n = Number(v.trim());
    return Number.isFinite(n) ? n : null;
  }
  return null;
};

export function toRoute(trip: RawTrip): Route {
  return {
    id: trip.id,
    line: trip.line_title,
    name: trip.name,
    color: trip.backgroundColor,
    priceEgp: num(trip.price),
    from: trip.from_place,
    to: trip.to_place,
    go: trip.polylineCodeGo ? decodePolyline(trip.polylineCodeGo) : [],
    back: trip.polylineCodeBack ? decodePolyline(trip.polylineCodeBack) : [],
    stations: (trip.pointsStation ?? [])
      .map((s) => ({
        id: s.id,
        order: num(s.station_id) ?? 0,
        name: s.station_name.trim(),
        direction: s.type,
        lat: num(s.lat),
        lng: num(s.lng),
      }))
      .filter((s): s is Station => s.lat !== null && s.lng !== null)
      .sort((a, b) => a.order - b.order),
  };
}

/** Finds the first key (case-insensitive) present on `obj` from `names`. */
function pick(obj: Record<string, unknown>, names: string[]): unknown {
  const lower = new Map(Object.keys(obj).map((k) => [k.toLowerCase(), k]));
  for (const name of names) {
    const key = lower.get(name);
    if (key !== undefined && obj[key] !== null && obj[key] !== "") return obj[key];
  }
  return undefined;
}

export function extractBus(raw: unknown, trip: RawTrip, index: number): Bus | null {
  if (typeof raw !== "object" || raw === null) return null;
  const obj = raw as Record<string, unknown>;
  const lat = num(pick(obj, ["lat", "latitude", "bus_lat", "current_lat"]));
  const lng = num(pick(obj, ["lng", "lon", "long", "longitude", "bus_lng", "current_lng"]));
  if (lat === null || lng === null) return null;

  const id = pick(obj, ["bus_id", "id", "imei", "device_id", "bus_no", "bus_number", "plate", "plate_number", "name"]);
  // Confirmed 19 Dec: the bus's own "time" and "distance" are the ETA to the caller's query point (seconds, metres), NOT a report time.
  const time = pick(obj, ["timestamp", "updated_at", "last_update", "gps_time"]);
  return {
    key: id !== undefined ? String(id) : `${trip.id}#${index}`,
    routeId: trip.id,
    line: trip.line_title,
    lat,
    lng,
    heading: num(pick(obj, ["heading", "bearing", "course", "angle", "direction", "rotation"])),
    speedKmh: num(pick(obj, ["speed", "speed_kmh", "velocity"])),
    reportedAt: time !== undefined ? String(time) : null,
    busNum: pick(obj, ["bus_num"]) !== undefined ? String(pick(obj, ["bus_num"])) : null,
    go: num(pick(obj, ["go"])),
    raw: obj,
  };
}

export function busesOf(trips: RawTrip[]): Bus[] {
  const seen = new Set<string>();
  const buses: Bus[] = [];
  for (const trip of trips) {
    (trip.bus_data ?? []).forEach((raw, i) => {
      const bus = extractBus(raw, trip, i);
      if (bus && !seen.has(bus.key)) {
        seen.add(bus.key);
        buses.push(bus);
      }
    });
  }
  return buses;
}

/** Merges trips returned for several query points, keeping one entry per trip id. */
export function mergeTrips(responses: RawResponse[]): RawTrip[] {
  const byId = new Map<string, RawTrip>();
  for (const res of responses) {
    for (const trip of res.trip_arr) {
      const existing = byId.get(trip.id);
      if (!existing) {
        byId.set(trip.id, { ...trip, bus_data: [...(trip.bus_data ?? [])] });
      } else {
        existing.bus_data.push(...(trip.bus_data ?? []));
      }
    }
  }
  return [...byId.values()];
}
