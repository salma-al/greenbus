import { DatabaseSync } from "node:sqlite";
import { describe, expect, it } from "vitest";
import { HOPS_SQL, cairoOffsetMs } from "../src/rollup";
import { readFileSync } from "node:fs";

function setup() {
  const db = new DatabaseSync(":memory:");
  db.exec(readFileSync("migrations/0001_positions.sql", "utf8"));
  db.exec(readFileSync("migrations/0002_slim_positions.sql", "utf8"));
  db.exec(readFileSync("migrations/0003_station_hops.sql", "utf8"));
  db.exec(readFileSync("migrations/0005_positions_time_index.sql", "utf8"));
  return db;
}
const MIN = 60_000;
// Cairo winter = UTC+2. 2026-01-05 is a Monday; 06:00 UTC is 08:00 in Cairo.
const T0 = Date.UTC(2026, 0, 5, 6, 0);

function put(db: DatabaseSync, key: string, minute: number, next: string, go = 1) {
  db.prepare(`INSERT INTO positions (observed_at, route_id, line, bus_key, lat, lng, go, next_station_id) VALUES (?, '3', 'G1', ?, 30, 31, ?, ?)`).run(T0 + minute * MIN, key, go, next);
}

describe("hops", () => {
  it("times the stretch between two consecutive stations, in Cairo weekday and hour", () => {
    const db = setup();
    // heading to A until minute 2, to B until minute 7, to C from minute 7 (passed A at 2, B at 7)
    for (let m = 0; m < 2; m++) put(db, "b1", m, "A");
    for (let m = 2; m < 7; m++) put(db, "b1", m, "B");
    for (let m = 7; m < 10; m++) put(db, "b1", m, "C");
    db.prepare(HOPS_SQL.replace(/\?(\d)/g, "$$$1")).run({ $1: cairoOffsetMs(T0), $2: T0 - MIN, $3: T0 + 60 * MIN, $4: 7200 });
    const rows = db.prepare("SELECT * FROM station_hops").all() as any[];
    expect(rows).toHaveLength(1);
    expect(rows[0]).toMatchObject({ from_station: "A", to_station: "B", weekday: 1, hour: 8, n: 1, sum_sec: 300, min_sec: 300, max_sec: 300 });
  });

  it("skips a hop when the feed has a gap", () => {
    const db = setup();
    put(db, "b1", 0, "A");
    put(db, "b1", 1, "B"); // passed A at 1
    put(db, "b1", 30, "C"); // 29 min gap: cannot tell when B was passed
    put(db, "b1", 31, "C");
    db.prepare(HOPS_SQL.replace(/\?(\d)/g, "$$$1")).run({ $1: 0, $2: T0 - MIN, $3: T0 + 60 * MIN, $4: 7200 });
    expect(db.prepare("SELECT COUNT(*) AS c FROM station_hops").get()).toMatchObject({ c: 0 });
  });

  it("knows Cairo's offset in winter and summer", () => {
    expect(cairoOffsetMs(Date.UTC(2026, 0, 5, 12))).toBe(2 * 60 * MIN);
    expect(cairoOffsetMs(Date.UTC(2026, 6, 5, 12))).toBe(3 * 60 * MIN);
  });
});
