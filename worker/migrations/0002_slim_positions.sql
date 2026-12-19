-- Keep only what we use. The original bus record was ~4.9 KB a row and would fill the free 5 GB in a few months.
ALTER TABLE positions ADD COLUMN bus_num TEXT;
ALTER TABLE positions ADD COLUMN go INTEGER;           -- the API's direction flag (1/0)
ALTER TABLE positions ADD COLUMN next_station_id TEXT;
UPDATE positions SET
  bus_num = json_extract(raw, '$.bus_num'),
  go = CAST(json_extract(raw, '$.go') AS INTEGER),
  next_station_id = CAST(json_extract(raw, '$.nextStationId') AS TEXT)
WHERE raw IS NOT NULL;
UPDATE positions SET raw = NULL;
