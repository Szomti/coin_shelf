-- One row is one "batch" of a user's collection (a purchase or a find), so the
-- same coin can appear several times with different dates and prices.
-- Prices are stored in minor units (grosze) to avoid floating point.
CREATE TABLE collection_items (
    id               SERIAL PRIMARY KEY,
    user_id          INTEGER     NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    coin_id          INTEGER     NOT NULL REFERENCES coins (id),
    quantity         INTEGER     NOT NULL CHECK (quantity BETWEEN 1 AND 9999),
    acquired_on      DATE,
    price_paid_minor BIGINT      CHECK (price_paid_minor >= 0),
    currency         TEXT        NOT NULL DEFAULT 'PLN',
    notes            TEXT        CHECK (length(notes) <= 500),
    created_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX collection_items_user_coin_idx ON collection_items (user_id, coin_id);
