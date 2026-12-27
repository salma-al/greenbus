-- The nightly roll-up reads and deletes positions by time alone; without this it scans the whole table.
CREATE INDEX idx_positions_time ON positions (observed_at);
