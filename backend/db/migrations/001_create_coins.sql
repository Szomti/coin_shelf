-- Catalogue of coin types (all Polish coins imported from Numista).
-- numista_id is unique, so re-running the import updates rows instead of duplicating them.
CREATE TABLE coins (
    id                    SERIAL PRIMARY KEY,
    numista_id            INTEGER UNIQUE,
    title                 TEXT            NOT NULL,
    face_value            NUMERIC(10, 2)  NOT NULL CHECK (face_value >= 0),
    currency              TEXT            NOT NULL DEFAULT 'PLN',
    coin_type             TEXT            NOT NULL CHECK (coin_type IN (
                              'standard',                  -- regular circulation coins (1 gr – 5 zł)
                              'circulating_commemorative', -- circulating commemorative coins (e.g. 2 zł NG)
                              'collector',                 -- collector coins (silver, gold)
                              'local',                     -- local tokens (not issued by NBP)
                              'other'
                          )),
    series                TEXT,
    min_year              INTEGER         NOT NULL,
    max_year              INTEGER,
    composition           TEXT,
    weight_g              DOUBLE PRECISION,
    diameter_mm           DOUBLE PRECISION,
    thickness_mm          DOUBLE PRECISION,
    obverse_description   TEXT,
    reverse_description   TEXT,
    obverse_image_url     TEXT,
    reverse_image_url     TEXT,
    obverse_thumbnail_url TEXT,
    reverse_thumbnail_url TEXT,
    image_credit          TEXT,
    numista_url           TEXT,
    created_at            TIMESTAMPTZ     NOT NULL DEFAULT now(),
    updated_at            TIMESTAMPTZ     NOT NULL DEFAULT now(),
    CHECK (max_year IS NULL OR max_year >= min_year)
);

-- Filtering and sorting in GET /coins.
CREATE INDEX coins_min_year_idx ON coins (min_year);
CREATE INDEX coins_coin_type_idx ON coins (coin_type);
CREATE INDEX coins_series_idx ON coins (series) WHERE series IS NOT NULL;
