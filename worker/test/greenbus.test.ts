import { describe, expect, it } from "vitest";
import fixture from "./fixtures/no-buses.json";
import { busesOf, extractBus, isRawResponse, mergeTrips, toRoute, type RawResponse, type RawTrip } from "../src/greenbus";
import { decodePolyline } from "../src/polyline";
import { inServiceHours } from "../src/serviceHours";
import { parseQueryPoints } from "../src/config";

const res = fixture as unknown as RawResponse;
const g1 = res.trip_arr[0];

describe("decodePolyline", () => {
  it("decodes Google's reference example", () => {
    expect(decodePolyline("_p~iF~ps|U_ulLnnqC_mqNvxq`@")).toEqual([
      [38.5, -120.2],
      [40.7, -120.95],
      [43.252, -126.453],
    ]);
  });

  it("decodes G1's route into points around Cairo", () => {
    const go = decodePolyline(g1.polylineCodeGo);
    expect(go.length).toBeGreaterThan(50);
    for (const [lat, lng] of go) {
      expect(lat).toBeGreaterThan(29.8);
      expect(lat).toBeLessThan(30.2);
      expect(lng).toBeGreaterThan(30.9);
      expect(lng).toBeLessThan(31.5);
    }
  });
});

describe("toRoute", () => {
  it("turns the captured G1 trip into a clean route", () => {
    expect(isRawResponse(res)).toBe(true);
    const route = toRoute(g1);
    expect(route).toMatchObject({ id: "3", line: "G1", priceEgp: 45, color: "#4caf50" });
    expect(route.stations).toHaveLength(17);
    expect(route.stations[0]).toMatchObject({ order: 1, lng: 31.026306 }); // " 31.026306" had a leading space
    expect(route.stations.map((s) => s.order)).toEqual([...Array(17).keys()].map((i) => i + 1));
    expect(route.back.length).toBeGreaterThan(50);
  });
});

describe("extractBus", () => {
  it("reads common field names and keeps the raw object", () => {
    const bus = extractBus({ bus_id: 77, Latitude: "30.05", Longitude: "31.3", bearing: "270", speed: 31, updated_at: "2026-12-20 07:10:00" }, g1, 0);
    expect(bus).toEqual({
      key: "77",
      routeId: "3",
      line: "G1",
      lat: 30.05,
      lng: 31.3,
      heading: 270,
      speedKmh: 31,
      reportedAt: "2026-12-20 07:10:00",
      busNum: null,
      go: null,
      raw: expect.any(Object),
    });
  });

  it("reads a real bus record: its time and distance are ETAs to the query point, not a report time", () => {
    const bus = extractBus({ id: "15", bus_num: "62", go: "1", lat: "30.049206", lng: "31.2346568333", time: 134.2, distance: 1305, nextStationId: "12" }, g1, 0);
    expect(bus).toMatchObject({ key: "15", busNum: "62", go: 1, heading: null, speedKmh: null, reportedAt: null });
  });

  it("skips entries without a position", () => {
    expect(extractBus({ id: 1 }, g1, 0)).toBeNull();
    expect(extractBus("nope", g1, 0)).toBeNull();
  });
});

describe("mergeTrips and busesOf", () => {
  it("keeps one trip per id and one bus per key across query points", () => {
    const withBus = (bus: object): RawTrip => ({ ...g1, bus_data: [bus] });
    const a: RawResponse = { ...res, trip_arr: [withBus({ id: 1, lat: 30, lng: 31 })] };
    const b: RawResponse = { ...res, trip_arr: [withBus({ id: 1, lat: 30, lng: 31 }), { ...withBus({ id: 2, lat: 30.1, lng: 31.1 }), id: "4", line_title: "G2" }] };
    const trips = mergeTrips([a, b]);
    expect(trips.map((t) => t.id)).toEqual(["3", "4"]);
    expect(busesOf(trips).map((x) => [x.key, x.line])).toEqual([
      ["1", "G1"],
      ["2", "G2"],
    ]);
  });

  it("returns no buses for the captured evening response", () => {
    expect(busesOf(res.trip_arr)).toEqual([]);
  });
});

describe("inServiceHours (Cairo time)", () => {
  it("handles winter time (UTC+2)", () => {
    expect(inServiceHours(new Date("2026-12-20T02:59:00Z"), "05:00", "23:30")).toBe(false); // 04:59 Cairo
    expect(inServiceHours(new Date("2026-12-20T03:00:00Z"), "05:00", "23:30")).toBe(true); // 05:00 Cairo
    expect(inServiceHours(new Date("2026-12-20T21:30:00Z"), "05:00", "23:30")).toBe(false); // 23:30 Cairo
  });

  it("handles summer time (UTC+3)", () => {
    expect(inServiceHours(new Date("2026-07-20T02:00:00Z"), "05:00", "23:30")).toBe(true); // 05:00 Cairo
  });

  it("supports windows that cross midnight", () => {
    expect(inServiceHours(new Date("2026-12-20T22:30:00Z"), "05:00", "01:00")).toBe(true); // 00:30 Cairo
    expect(inServiceHours(new Date("2026-12-20T00:30:00Z"), "05:00", "01:00")).toBe(false); // 02:30 Cairo
  });
});

describe("parseQueryPoints", () => {
  it("accepts the default config and rejects bad input", () => {
    expect(parseQueryPoints('[{"lat":30.044408,"lng":31.2361675}]')).toHaveLength(1);
    expect(() => parseQueryPoints("[]")).toThrow();
    expect(() => parseQueryPoints('[{"lat":"30"}]')).toThrow();
  });
});
