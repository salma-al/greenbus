/** The official API is called at most this often, whatever the load. */
export const MIN_INTERVAL_MS = 5_000;

export interface QueryPoint {
  lat: number;
  lng: number;
}

export function parseQueryPoints(json: string): QueryPoint[] {
  const points = JSON.parse(json) as QueryPoint[];
  if (!Array.isArray(points) || points.length === 0) throw new Error("QUERY_POINTS must be a non-empty array");
  for (const p of points) {
    if (typeof p.lat !== "number" || typeof p.lng !== "number") throw new Error("QUERY_POINTS entries need numeric lat and lng");
  }
  return points;
}
