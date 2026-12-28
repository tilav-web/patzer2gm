-- Darslarning qoralamasi. Ilova buni ko'rmaydi, faqat releases'dagi chop
-- etilganini oladi. Birinchi to'ldirilishi: src/lessons.rs dagi seed.
CREATE TABLE lessons (
    id       BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    -- Ilova "o'rganildi" belgisini shu nom bilan saqlaydi, u o'zgarmaydi.
    slug     TEXT NOT NULL UNIQUE,
    position INTEGER NOT NULL,
    hidden   BOOLEAN NOT NULL DEFAULT false,
    -- Tuzilishi: src/lessons.rs dagi Lesson.
    body     JSONB NOT NULL
);

-- Chop etilgan nusxalar. O'zgartirilmaydi: orqaga qaytarish eskisini yangi
-- raqam bilan qayta chop etadi.
CREATE TABLE releases (
    kind       TEXT NOT NULL CHECK (kind IN ('lessons')),
    version    INTEGER NOT NULL,
    -- Ilova notanish tuzilishni o'qimaydi.
    format     INTEGER NOT NULL,
    -- JSON matni. JSONB emas: xeshi aynan shu baytlarniki.
    body       TEXT NOT NULL,
    sha256     TEXT NOT NULL,
    note       TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (kind, version)
);
