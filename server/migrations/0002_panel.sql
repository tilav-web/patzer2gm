-- Yuklangan rasmlar kutubxonasi. Faylning o'zi DATA_DIR/images da.
CREATE TABLE media (
    id         BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name       TEXT NOT NULL UNIQUE,
    -- Baytlarda. Kutubxonadan oldingi rasmlarniki noma'lum.
    size       INTEGER,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
INSERT INTO media (name, created_at) SELECT image, created_at FROM posts WHERE image IS NOT NULL;

-- Ishlatilayotgan rasmni o'chirib bo'lmaydi.
ALTER TABLE posts ADD FOREIGN KEY (image) REFERENCES media (name);

-- Kim, qachon, nima qildi. Faqat qo'shiladi, tahrirlanmaydi. Admin o'chirilsa
-- ham yozuvi qoladi, shuning uchun admins'ga bog'lanmagan.
CREATE TABLE audit_log (
    id      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    login   TEXT NOT NULL,
    action  TEXT NOT NULL,
    details JSONB NOT NULL DEFAULT '{}'
);

-- Sozlamalarda "qayerdan kirilgan" ro'yxati uchun.
ALTER TABLE sessions
    ADD COLUMN id         BIGINT GENERATED ALWAYS AS IDENTITY UNIQUE,
    ADD COLUMN created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    ADD COLUMN seen_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
    ADD COLUMN browser    TEXT NOT NULL DEFAULT '';
