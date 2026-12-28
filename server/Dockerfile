# Repo ildizidan yig'iladi: docker build -f server/Dockerfile .
# Uch bosqich: panel, server va faqat tayyor fayllar qoladigan kichik obraz.

FROM node:24-slim AS admin
WORKDIR /admin
COPY admin/package.json admin/package-lock.json ./
RUN npm ci
COPY admin/ ./
RUN npm run build

FROM rust:1-bookworm AS server
WORKDIR /server
# Boshqa loyihalar ham ishlayotgan serverda hamma yadroni egallamasin.
ARG CARGO_BUILD_JOBS=4
COPY server/Cargo.toml server/Cargo.lock ./
# Paketlar alohida qatlamda: kod o'zgarganda ular qayta yig'ilmaydi.
RUN mkdir src && echo 'fn main() {}' > src/main.rs && cargo build --release --locked
COPY server/ ./
# Darslarning boshlang'ich nusxasi: src/lessons.rs.
COPY app/assets/content /app/assets/content
RUN touch src/main.rs && cargo build --release --locked

FROM debian:bookworm-slim
# Google va Apple'ning HTTPS sertifikatlarini tekshirish uchun.
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --uid 10001 patzer2gm \
    && install -d -o patzer2gm /data
COPY --from=server /server/target/release/server /usr/local/bin/server
COPY --from=admin /admin/dist /admin
ENV LISTEN=0.0.0.0:3000 DATA_DIR=/data ADMIN_DIR=/admin
USER patzer2gm
CMD ["server"]
