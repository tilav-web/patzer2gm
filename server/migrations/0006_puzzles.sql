-- Boshqotirmalar. Ilova releases'dagi chop etilgan nusxani, kun
-- boshqotirmasini esa to'g'ridan-to'g'ri /api/daily dan oladi.
CREATE TABLE puzzles (
    id     BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    -- Lichess'dagi raqami. Ilova yechilganini shu nom bilan eslab qoladi.
    slug   TEXT NOT NULL UNIQUE,
    -- Lichess'dagidek: raqibning birinchi yurishidan oldingi holat.
    fen    TEXT NOT NULL,
    -- UCI, probel bilan: raqib, siz, raqib, siz...
    moves  TEXT NOT NULL,
    rating INTEGER NOT NULL,
    themes TEXT[] NOT NULL,
    hidden BOOLEAN NOT NULL DEFAULT false,
    -- {"uz": "...", "ru": "...", "en": "..."}. NULL: ilova o'zi izohlaydi.
    hint   JSONB,
    why    JSONB
);
CREATE INDEX puzzles_rating ON puzzles (rating, id);

CREATE TABLE daily_puzzles (
    day       DATE PRIMARY KEY,
    puzzle_id BIGINT NOT NULL REFERENCES puzzles (id)
);
CREATE INDEX daily_puzzles_puzzle ON daily_puzzles (puzzle_id);

ALTER TABLE releases DROP CONSTRAINT releases_kind_check;
ALTER TABLE releases ADD CONSTRAINT releases_kind_check CHECK (kind IN ('lessons', 'puzzles'));

INSERT INTO features (key, platform)
SELECT 'puzzles', platform FROM unnest(ARRAY['ios', 'android', 'windows']) AS platform;
