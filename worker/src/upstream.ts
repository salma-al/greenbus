// The single caller of the official Green Bus API.
//
// Every request from every phone, and the once-a-minute logger, goes through this one
// Durable Object instance. It keeps the latest answer in memory and calls the official
// API at most once every MIN_INTERVAL_MS, however many people have the map open.
// When the official API fails it backs off (5 s, 10 s, 20 s ... up to 5 min) and
// serves the last good answer marked as stale.

import { DurableObject } from "cloudflare:workers";
import { MIN_INTERVAL_MS, parseQueryPoints, type QueryPoint } from "./config";
import { isRawResponse, mergeTrips, type RawResponse, type Snapshot } from "./greenbus";

const TIMEOUT_MS = 8_000;
const MAX_BACKOFF_MS = 5 * 60_000;

export class Upstream extends DurableObject<Env> {
  private snapshot: Snapshot | null = null;
  private lastAttemptAt = 0;
  private inflight: Promise<Snapshot> | null = null;
  private failures = 0;
  private blockedUntil = 0;

  /** Returns data no older than `maxAgeMs` (never below MIN_INTERVAL_MS), calling upstream only if needed. */
  async getSnapshot(maxAgeMs: number): Promise<Snapshot> {
    const now = Date.now();
    const maxAge = Math.max(maxAgeMs, MIN_INTERVAL_MS);

    if (this.snapshot && now - this.snapshot.fetchedAt < maxAge) return this.snapshot;
    if (this.inflight) return this.inflight;

    const tooSoon = now - this.lastAttemptAt < MIN_INTERVAL_MS || now < this.blockedUntil;
    if (tooSoon) {
      if (this.snapshot) return { ...this.snapshot, stale: true };
      throw new Error("Upstream unavailable, backing off");
    }

    this.lastAttemptAt = now;
    this.inflight = this.refresh().finally(() => {
      this.inflight = null;
    });
    return this.inflight;
  }

  private async refresh(): Promise<Snapshot> {
    try {
      const points = parseQueryPoints(this.env.QUERY_POINTS);
      const responses: RawResponse[] = [];
      // One point at a time, never in parallel, to stay gentle.
      for (const point of points) responses.push(await this.call(point));
      this.failures = 0;
      this.blockedUntil = 0;
      this.snapshot = { fetchedAt: Date.now(), stale: false, trips: mergeTrips(responses) };
      return this.snapshot;
    } catch (err) {
      this.failures += 1;
      this.blockedUntil = Date.now() + Math.min(MIN_INTERVAL_MS * 2 ** (this.failures - 1), MAX_BACKOFF_MS);
      console.warn(`upstream failed (${this.failures} in a row): ${String(err)}`);
      if (this.snapshot) return { ...this.snapshot, stale: true };
      throw err;
    }
  }

  private async call(point: QueryPoint): Promise<RawResponse> {
    const url = new URL("system/api/v1/users/getNearestBusAndTripV2.php", this.env.UPSTREAM_BASE);
    url.searchParams.set("lat", String(point.lat));
    url.searchParams.set("lng", String(point.lng));
    url.searchParams.set("language", "en");

    const res = await fetch(url, {
      headers: { Accept: "application/json", "User-Agent": this.env.USER_AGENT },
      signal: AbortSignal.timeout(TIMEOUT_MS),
    });
    if (!res.ok) throw new Error(`HTTP ${res.status}`);
    const body: unknown = await res.json();
    if (!isRawResponse(body)) throw new Error("Unexpected response shape");
    return body;
  }
}
