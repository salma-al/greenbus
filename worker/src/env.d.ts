interface Env {
  UPSTREAM: DurableObjectNamespace<import("./upstream").Upstream>;
  DB: D1Database;
  /** Base URL of the official API, e.g. https://greens.sevenstars-travel.com/ */
  UPSTREAM_BASE: string;
  /** JSON array of {lat,lng} points to ask "nearest bus" for. One per route is enough. */
  QUERY_POINTS: string;
  USER_AGENT: string;
  /** Logging window in Cairo time, HH:MM. */
  SERVICE_START: string;
  SERVICE_END: string;
}
