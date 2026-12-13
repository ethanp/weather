-- A saved city can be switched off the cities chart while staying in the table.
ALTER TABLE saved_cities
    ADD COLUMN IF NOT EXISTS is_hidden_from_chart INTEGER NOT NULL DEFAULT 0;
