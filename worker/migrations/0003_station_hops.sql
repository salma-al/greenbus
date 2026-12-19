-- Long-term memory: how long a bus takes between two consecutive stations, per weekday and hour (Cairo time).
-- Filled from old raw positions (see src/rollup.ts), which are then deleted.
CREATE TABLE station_hops (
  route_id     TEXT    NOT NULL,
  go           INTEGER NOT NULL,   -- direction flag from the API
  from_station TEXT    NOT NULL,
  to_station   TEXT    NOT NULL,
  weekday      INTEGER NOT NULL,   -- 0 = Sunday ... 6 = Saturday, Cairo time
  hour         INTEGER NOT NULL,   -- 0-23, Cairo time, hour the bus passed from_station
  n            INTEGER NOT NULL,   -- trips counted
  sum_sec      INTEGER NOT NULL,   -- total seconds, so the mean is sum_sec / n
  min_sec      INTEGER NOT NULL,
  max_sec      INTEGER NOT NULL,   -- long values mean a rest or a jam
  PRIMARY KEY (route_id, go, from_station, to_station, weekday, hour)
);
