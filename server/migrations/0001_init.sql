-- Bildirishnoma oladigan qurilmalar. Foydalanuvchi haqida boshqa hech narsa yo'q.
CREATE TABLE devices (
    token      TEXT PRIMARY KEY,
    platform   TEXT NOT NULL CHECK (platform IN ('ios', 'android', 'windows')),
    language   TEXT NOT NULL CHECK (language IN ('uz', 'ru', 'en')),
    updated_at INTEGER NOT NULL
);

CREATE TABLE posts (
    id          INTEGER PRIMARY KEY AUTOINCREMENT,
    created_at  INTEGER NOT NULL,
    image       TEXT,
    -- Yuborish natijasi. finished = 0: hali yuborilyapti.
    delivered   INTEGER NOT NULL DEFAULT 0,
    failed      INTEGER NOT NULL DEFAULT 0,
    finished    INTEGER NOT NULL DEFAULT 0
);

-- Bitta post uch tilda bo'lishi mumkin. O'zbekchasi doim bor.
CREATE TABLE post_texts (
    post_id  INTEGER NOT NULL REFERENCES posts (id) ON DELETE CASCADE,
    language TEXT NOT NULL CHECK (language IN ('uz', 'ru', 'en')),
    title    TEXT NOT NULL,
    text     TEXT NOT NULL,
    PRIMARY KEY (post_id, language)
);

CREATE TABLE admins (
    login         TEXT PRIMARY KEY,
    password_hash TEXT NOT NULL
);

-- Cookie'dagi kalitning o'zi emas, xeshi saqlanadi: baza fayli birovning
-- qo'liga tushsa ham, u bilan panelga kirib bo'lmaydi.
CREATE TABLE sessions (
    key_hash   TEXT PRIMARY KEY,
    login      TEXT NOT NULL REFERENCES admins (login) ON DELETE CASCADE,
    expires_at INTEGER NOT NULL
);
