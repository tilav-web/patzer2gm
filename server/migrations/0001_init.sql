-- Bildirishnoma oladigan qurilmalar. Foydalanuvchi haqida boshqa hech narsa yo'q.
CREATE TABLE devices (
    token      TEXT PRIMARY KEY,
    platform   TEXT NOT NULL CHECK (platform IN ('ios', 'android', 'windows')),
    language   TEXT NOT NULL CHECK (language IN ('uz', 'ru', 'en')),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE posts (
    id          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    image       TEXT,
    -- Yuborish natijasi. finished = false: hali yuborilyapti.
    delivered   INTEGER NOT NULL DEFAULT 0,
    failed      INTEGER NOT NULL DEFAULT 0,
    finished    BOOLEAN NOT NULL DEFAULT false
);

-- Bitta post uch tilda bo'lishi mumkin. O'zbekchasi doim bor.
CREATE TABLE post_texts (
    post_id  BIGINT NOT NULL REFERENCES posts (id) ON DELETE CASCADE,
    language TEXT NOT NULL CHECK (language IN ('uz', 'ru', 'en')),
    title    TEXT NOT NULL,
    text     TEXT NOT NULL,
    PRIMARY KEY (post_id, language)
);

CREATE TABLE admins (
    login         TEXT PRIMARY KEY,
    password_hash TEXT NOT NULL
);

-- Cookie'dagi kalitning o'zi emas, xeshi saqlanadi: baza nusxasi birovning
-- qo'liga tushsa ham, u bilan panelga kirib bo'lmaydi.
CREATE TABLE sessions (
    key_hash   TEXT PRIMARY KEY,
    login      TEXT NOT NULL REFERENCES admins (login) ON DELETE CASCADE,
    expires_at TIMESTAMPTZ NOT NULL
);
