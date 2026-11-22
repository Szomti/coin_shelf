-- Indexes for GET /coins: substring search (ILIKE '%q%') and sorting.
CREATE EXTENSION IF NOT EXISTS pg_trgm;

CREATE INDEX coins_title_trgm_idx ON coins USING gin (title gin_trgm_ops);
CREATE INDEX coins_series_trgm_idx ON coins USING gin (series gin_trgm_ops)
    WHERE series IS NOT NULL;

CREATE INDEX coins_face_value_idx ON coins (face_value);
CREATE INDEX coins_title_idx ON coins (title);
