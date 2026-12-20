-- How long buses wait (usually at the end of the line) and how far apart they really are.
-- A dwell = a bus that stayed within ~60 m of one spot for 3+ minutes. Times are UTC ms; weekday/hour are Cairo time at the start.
CREATE TABLE dwells (
  bus_key         TEXT    NOT NULL,
  start_at        INTEGER NOT NULL,   -- first minute the bus was seen at this spot
  route_id        TEXT    NOT NULL,
  go              INTEGER,
  bus_num         TEXT,
  lat             REAL    NOT NULL,
  lng             REAL    NOT NULL,
  next_station_id TEXT,
  last_seen_at    INTEGER NOT NULL,   -- last minute it was still there
  end_at          INTEGER,            -- first minute it had moved; NULL while still waiting
  ended_by        TEXT,               -- 'moved' or 'lost' (feed stopped showing the bus)
  weekday         INTEGER NOT NULL,   -- 0 = Sunday
  hour            INTEGER NOT NULL,
  PRIMARY KEY (bus_key, start_at)
);
CREATE INDEX dwells_when ON dwells (route_id, weekday, hour);

-- Each time a bus's "next station" changes it has just passed the previous one. Gaps between passes = real gaps between buses.
CREATE TABLE station_passes (
  route_id   TEXT    NOT NULL,
  go         INTEGER,
  station_id TEXT    NOT NULL,
  bus_key    TEXT    NOT NULL,
  passed_at  INTEGER NOT NULL,
  weekday    INTEGER NOT NULL,
  hour       INTEGER NOT NULL,
  PRIMARY KEY (bus_key, passed_at, station_id)
);
CREATE INDEX station_passes_at ON station_passes (route_id, go, station_id, passed_at);

-- Where each bus was last minute (small; one row per bus).
CREATE TABLE bus_track (
  bus_key         TEXT PRIMARY KEY,
  anchor_lat      REAL NOT NULL,
  anchor_lng      REAL NOT NULL,
  still_since     INTEGER NOT NULL,
  seen_at         INTEGER NOT NULL,
  next_station_id TEXT,
  dwell_start     INTEGER           -- start_at of the open dwell, if any
);
