-- weather schema for PowerSync (TEXT ids; a city's id is its Open-Meteo geocoding id)
-- Product soft-delete is_deleted is kept; PowerSync owns upload/download.

CREATE TABLE IF NOT EXISTS saved_cities (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    region TEXT,
    country TEXT NOT NULL,
    latitude DOUBLE PRECISION NOT NULL,
    longitude DOUBLE PRECISION NOT NULL,
    sort_order INTEGER NOT NULL DEFAULT 0,
    is_current INTEGER NOT NULL DEFAULT 0,
    is_hidden_from_chart INTEGER NOT NULL DEFAULT 0,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    is_deleted INTEGER NOT NULL DEFAULT 0
);

CREATE INDEX IF NOT EXISTS idx_saved_cities_sort_order ON saved_cities(sort_order);
