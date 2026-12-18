-- One row per bus per logging run (once a minute during service hours).
-- No personal data: only what the official API says about buses.
CREATE TABLE positions (
  id          INTEGER PRIMARY KEY AUTOINCREMENT,
  observed_at INTEGER NOT NULL, -- unix ms when our backend got the data
  reported_at TEXT,             -- the bus's own timestamp, as the API gives it
  route_id    TEXT    NOT NULL,
  line        TEXT,
  bus_key     TEXT    NOT NULL,
  lat         REAL    NOT NULL,
  lng         REAL    NOT NULL,
  heading     REAL,
  speed_kmh   REAL,
  raw         TEXT              -- original bus object; drop once the fields are confirmed
);
CREATE INDEX idx_positions_route_time ON positions (route_id, observed_at);
CREATE INDEX idx_positions_bus_time   ON positions (bus_key, observed_at);

-- One row per logging run, so gaps in the data can be told apart from "no buses".
CREATE TABLE fetch_log (
  observed_at INTEGER PRIMARY KEY,
  ok          INTEGER NOT NULL,
  stale       INTEGER NOT NULL DEFAULT 0,
  bus_count   INTEGER NOT NULL DEFAULT 0,
  error       TEXT
);
