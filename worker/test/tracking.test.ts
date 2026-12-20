import { DatabaseSync } from "node:sqlite";
import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { planTracking, type BusNow, type TrackRow } from "../src/tracking";

const MIN = 60_000;
// 2026-01-05 is a Monday; 06:00 UTC is 08:00 in Cairo.
const T0 = Date.UTC(2026, 0, 5, 6, 0);

function setup() {
  const db = new DatabaseSync(":memory:");
  db.exec(readFileSync("migrations/0004_dwells.sql", "utf8"));
  return db;
}
function step(db: DatabaseSync, minute: number, buses: BusNow[]) {
  const prev = db.prepare("SELECT * FROM bus_track").all() as unknown as TrackRow[];
  for (const p of planTracking(prev, buses, T0 + minute * MIN)) db.prepare(p.sql).run(...p.params);
}
const bus = (lat: number, next = "A", key = "b1"): BusNow => ({ key, routeId: "3", go: 1, busNum: "62", lat, lng: 31, nextStationId: next });

describe("dwells", () => {
  it("records how long a bus waited, from the first still minute to the first minute it moved", () => {
    const db = setup();
    for (let m = 0; m < 20; m++) step(db, m, [bus(30)]);
    step(db, 20, [bus(30.01)]); // ~1.1 km away
    const rows = db.prepare("SELECT * FROM dwells").all() as any[];
    expect(rows).toHaveLength(1);
    expect(rows[0]).toMatchObject({ bus_key: "b1", start_at: T0, end_at: T0 + 20 * MIN, ended_by: "moved", weekday: 1, hour: 8, last_seen_at: T0 + 19 * MIN });
  });

  it("ignores a short stop", () => {
    const db = setup();
    for (let m = 0; m < 2; m++) step(db, m, [bus(30)]);
    step(db, 2, [bus(30.01)]);
    expect(db.prepare("SELECT COUNT(*) AS c FROM dwells").get()).toMatchObject({ c: 0 });
  });

  it("keeps a wait open while the bus is still there", () => {
    const db = setup();
    for (let m = 0; m < 6; m++) step(db, m, [bus(30)]);
    expect(db.prepare("SELECT end_at FROM dwells").get()).toMatchObject({ end_at: null });
  });

  it("closes a wait as lost when the bus drops out of the feed, and does not stretch it across a night", () => {
    const db = setup();
    for (let m = 0; m < 6; m++) step(db, m, [bus(30)]);
    for (let m = 6; m < 12; m++) step(db, m, []);
    expect(db.prepare("SELECT end_at, ended_by FROM dwells").get()).toMatchObject({ end_at: T0 + 5 * MIN, ended_by: "lost" });
    expect(db.prepare("SELECT COUNT(*) AS c FROM bus_track").get()).toMatchObject({ c: 0 });
    // Same bus at the same spot much later is a new visit.
    for (let m = 600; m < 606; m++) step(db, m, [bus(30)]);
    expect((db.prepare("SELECT COUNT(*) AS c FROM dwells").get() as any).c).toBe(2);
  });
});

describe("station passes", () => {
  it("logs a pass when the next station changes", () => {
    const db = setup();
    step(db, 0, [bus(30, "A")]);
    step(db, 1, [bus(30.01, "A")]);
    step(db, 2, [bus(30.02, "B")]);
    const rows = db.prepare("SELECT station_id, passed_at, weekday, hour FROM station_passes").all() as any[];
    expect(rows).toEqual([{ station_id: "A", passed_at: T0 + 2 * MIN, weekday: 1, hour: 8 }]);
  });
});
