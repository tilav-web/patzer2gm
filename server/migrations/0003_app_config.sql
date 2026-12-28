-- Ilovadagi funksiyalarni masofadan yoqib-o'chirish. Har platformaga alohida:
-- xato odatda bitta platformaning eski versiyasida chiqadi. Yangi funksiya
-- shu yerga yangi migratsiya bilan, ilovada esa `Feature` ga qo'shiladi.
CREATE TABLE features (
    key       TEXT NOT NULL,
    platform  TEXT NOT NULL CHECK (platform IN ('ios', 'android', 'windows')),
    enabled   BOOLEAN NOT NULL DEFAULT true,
    -- Shu yig'ishdan boshlab ishlaydi. 0: hammasida.
    min_build INTEGER NOT NULL DEFAULT 0 CHECK (min_build >= 0),
    -- Foydalanuvchilarning necha foizida.
    percent   INTEGER NOT NULL DEFAULT 100 CHECK (percent BETWEEN 0 AND 100),
    PRIMARY KEY (key, platform)
);
INSERT INTO features (key, platform)
SELECT key, platform
FROM unnest(ARRAY['coach', 'friends', 'video', 'endgames', 'strongEngine', 'pgnImport']) AS key,
     unnest(ARRAY['ios', 'android', 'windows']) AS platform;

-- Versiya: GitHub Actions'dagi yig'ish raqami, har platformada o'ziniki.
CREATE TABLE app_versions (
    platform TEXT PRIMARY KEY CHECK (platform IN ('ios', 'android', 'windows')),
    -- Do'kondagi oxirgi yig'ish. 0: yangilash taklif qilinmaydi.
    latest   INTEGER NOT NULL DEFAULT 0,
    -- Bundan eskisi ishlamaydi, faqat yangilash tugmasi chiqadi.
    minimum  INTEGER NOT NULL DEFAULT 0 CHECK (minimum >= 0),
    url      TEXT NOT NULL,
    -- Nima yangilangani: {"uz": "...", "ru": "...", "en": "..."}
    message  JSONB NOT NULL DEFAULT '{}',
    CHECK (minimum <= latest)
);
INSERT INTO app_versions (platform, url) VALUES
    ('ios', 'https://apps.apple.com/app/id6852717569'),
    ('android', 'https://play.google.com/store/apps/details?id=com.patzer2gm.app'),
    ('windows', 'https://github.com/tilav-web/patzer2gm/releases/latest/download/Patzer2GM-Setup.exe');
