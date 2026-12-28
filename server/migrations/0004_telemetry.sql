-- Statistikaga rozi bo'lgan ilovalar. id tasodifiy, odam bilan bog'lanmaydi.
-- Rozilik qaytarib olinsa, qatori va unga tegishli hamma narsa o'chadi.
CREATE TABLE installs (
    id         TEXT PRIMARY KEY,
    platform   TEXT NOT NULL CHECK (platform IN ('ios', 'android', 'windows')),
    build      INTEGER NOT NULL,
    language   TEXT NOT NULL CHECK (language IN ('uz', 'ru', 'en')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    seen_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Ilovada nima qilingani. Nomlari: src/telemetry.rs dagi EventName.
CREATE TABLE events (
    id         BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    install_id TEXT NOT NULL REFERENCES installs (id) ON DELETE CASCADE,
    name       TEXT NOT NULL,
    -- Qaysi bo'lim, dars yoki tahlil turi.
    detail     TEXT,
    -- Darsning nechanchi qadamida chiqib ketilgani.
    value      INTEGER,
    at         TIMESTAMPTZ NOT NULL
);
CREATE INDEX events_at ON events (at);
CREATE INDEX events_install ON events (install_id, name, at);

-- Kunlik yig'indi: voqealar 90 kundan keyin o'chadi, bu qoladi.
CREATE TABLE daily_stats (
    day       DATE NOT NULL,
    platform  TEXT NOT NULL CHECK (platform IN ('ios', 'android', 'windows')),
    users     BIGINT NOT NULL,
    PRIMARY KEY (day, platform)
);

-- Bir xil xatoliklar bitta guruhda.
CREATE TABLE crash_groups (
    id          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    fingerprint TEXT NOT NULL UNIQUE,
    title       TEXT NOT NULL,
    count       INTEGER NOT NULL DEFAULT 0,
    first_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
    last_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
    -- "Tuzatildi" deyilgan paytdagi oxirgi yig'ishlar: {"ios": 12}. Bulardan
    -- yangisida qaytsa, guruh yana ochiladi. NULL: ochiq.
    fixed       JSONB
);

CREATE TABLE crash_reports (
    id         BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    group_id   BIGINT NOT NULL REFERENCES crash_groups (id) ON DELETE CASCADE,
    install_id TEXT NOT NULL REFERENCES installs (id) ON DELETE CASCADE,
    platform   TEXT NOT NULL,
    build      INTEGER NOT NULL,
    os         TEXT NOT NULL,
    message    TEXT NOT NULL,
    stack      TEXT NOT NULL,
    at         TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX crash_reports_group ON crash_reports (group_id, id);
CREATE INDEX crash_reports_install ON crash_reports (install_id);

-- Foydalanuvchi o'zi yozgan fikr. Statistikaga ham, o'rnatishga ham bog'lanmagan.
CREATE TABLE feedback (
    id       BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    at       TIMESTAMPTZ NOT NULL DEFAULT now(),
    kind     TEXT NOT NULL CHECK (kind IN ('problem', 'idea', 'other')),
    text     TEXT NOT NULL,
    -- Javob kutsa, o'zi yozadi.
    contact  TEXT NOT NULL,
    platform TEXT NOT NULL CHECK (platform IN ('ios', 'android', 'windows')),
    build    INTEGER NOT NULL,
    language TEXT NOT NULL CHECK (language IN ('uz', 'ru', 'en')),
    os       TEXT NOT NULL,
    done     BOOLEAN NOT NULL DEFAULT false,
    note     TEXT NOT NULL DEFAULT ''
);
