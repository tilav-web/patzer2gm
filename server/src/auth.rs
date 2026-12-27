//! Admin panelga kirish.
//!
//! Kirganda tasodifiy kalit yasaladi: brauzerda cookie bo'lib, bazada xeshi
//! bo'lib turadi. Har so'rovda ikkalasi solishtiriladi.

use std::{io::IsTerminal, time::Duration};

use anyhow::Context;
use argon2::{Argon2, PasswordHash, PasswordHasher, PasswordVerifier};
use axum::{
    Json,
    extract::{FromRequestParts, State},
    http::{StatusCode, request::Parts},
};
use axum_extra::extract::{
    CookieJar,
    cookie::{Cookie, SameSite},
};
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};
use sqlx::SqlitePool;

use crate::{
    App,
    error::{AppError, Result},
    now,
};

const COOKIE: &str = "patzer2gm_admin";
const SESSION_DAYS: i64 = 30;
const MIN_PASSWORD: usize = 12;

/// Kirgan admin. Funksiya parametrida `Admin` tursa, axum avval pastdagi
/// `from_request_parts` ni bajaradi va kirmagan odamni ichkariga qo'ymaydi.
#[derive(Serialize)]
pub struct Admin {
    pub login: String,
}

impl FromRequestParts<App> for Admin {
    type Rejection = AppError;

    async fn from_request_parts(parts: &mut Parts, app: &App) -> Result<Self> {
        let cookies = CookieJar::from_headers(&parts.headers);
        let key = cookies.get(COOKIE).ok_or(AppError::Unauthorized)?.value();
        let login =
            sqlx::query_scalar("SELECT login FROM sessions WHERE key_hash = ? AND expires_at > ?")
                .bind(hash_key(key))
                .bind(now())
                .fetch_optional(&app.db)
                .await?
                .ok_or(AppError::Unauthorized)?;
        Ok(Self { login })
    }
}

#[derive(Deserialize)]
pub struct Credentials {
    login: String,
    password: String,
}

/// `POST /api/admin/login`
pub async fn login(
    State(app): State<App>,
    cookies: CookieJar,
    Json(credentials): Json<Credentials>,
) -> Result<(CookieJar, Json<Admin>)> {
    let Credentials { login, password } = credentials;
    let saved: Option<String> =
        sqlx::query_scalar("SELECT password_hash FROM admins WHERE login = ?")
            .bind(&login)
            .fetch_optional(&app.db)
            .await?;

    // Parollarni birma-bir terib ko'rish sekin bo'lsin: tekshiruv navbat bilan
    // o'tadi va har xatodan keyin kutiladi.
    let turn = app.login_gate.acquire().await?;
    // argon2 ataylab sekin hisoblaydi, boshqa so'rovlar esa kutib qolmasin.
    let matches = tokio::task::spawn_blocking(move || match saved {
        Some(hash) => password_matches(&password, &hash),
        None => false,
    })
    .await?;
    if !matches {
        tokio::time::sleep(Duration::from_millis(700)).await;
        return Err(AppError::Bad("Login yoki parol noto'g'ri"));
    }
    drop(turn);

    let key = random_key();
    sqlx::query("DELETE FROM sessions WHERE expires_at <= ?")
        .bind(now())
        .execute(&app.db)
        .await?;
    sqlx::query("INSERT INTO sessions (key_hash, login, expires_at) VALUES (?, ?, ?)")
        .bind(hash_key(&key))
        .bind(&login)
        .bind(now() + SESSION_DAYS * 24 * 60 * 60)
        .execute(&app.db)
        .await?;
    Ok((cookies.add(session_cookie(key)), Json(Admin { login })))
}

/// `POST /api/admin/logout`
pub async fn logout(State(app): State<App>, cookies: CookieJar) -> Result<(CookieJar, StatusCode)> {
    if let Some(cookie) = cookies.get(COOKIE) {
        sqlx::query("DELETE FROM sessions WHERE key_hash = ?")
            .bind(hash_key(cookie.value()))
            .execute(&app.db)
            .await?;
    }
    Ok((
        cookies.remove(session_cookie(String::new())),
        StatusCode::NO_CONTENT,
    ))
}

/// `GET /api/admin/me`: panel ochilganda kirilganini bilish uchun.
pub async fn me(admin: Admin) -> Json<Admin> {
    Json(admin)
}

fn session_cookie(key: String) -> Cookie<'static> {
    Cookie::build((COOKIE, key))
        .path("/api/admin")
        // Sahifadagi JavaScript kalitni o'qiy olmaydi.
        .http_only(true)
        // Faqat HTTPS. Brauzerlar localhost'ga istisno qiladi.
        .secure(true)
        // Begona saytdan yuborilgan so'rovga qo'shilmaydi.
        .same_site(SameSite::Strict)
        .permanent()
        .build()
}

fn random_key() -> String {
    hex(&rand::random::<[u8; 32]>())
}

fn hash_key(key: &str) -> String {
    hex(&Sha256::digest(key))
}

pub fn hex(bytes: &[u8]) -> String {
    bytes.iter().map(|byte| format!("{byte:02x}")).collect()
}

fn password_matches(password: &str, hash: &str) -> bool {
    PasswordHash::new(hash).is_ok_and(|hash| {
        Argon2::default()
            .verify_password(password.as_bytes(), &hash)
            .is_ok()
    })
}

/// Parol ekranda ko'rinmaydi va buyruqlar tarixida qolmaydi. Terminal bo'lmasa
/// (`echo ... | server add-admin`), kirishdan bitta qator o'qiladi.
pub async fn add_admin_from_terminal(db: &SqlitePool, login: &str) -> anyhow::Result<()> {
    let password = if std::io::stdin().is_terminal() {
        let password = rpassword::prompt_password("Parol: ")?;
        anyhow::ensure!(
            password == rpassword::prompt_password("Yana bir marta: ")?,
            "Parollar bir xil emas"
        );
        password
    } else {
        let mut line = String::new();
        std::io::stdin().read_line(&mut line)?;
        line.trim_end().to_owned()
    };
    add_admin(db, login, &password).await?;
    println!("Tayyor: {login}");
    Ok(())
}

/// Admin bor bo'lsa, paroli almashadi va hamma joydan chiqariladi.
pub async fn add_admin(db: &SqlitePool, login: &str, password: &str) -> anyhow::Result<()> {
    anyhow::ensure!(
        password.chars().count() >= MIN_PASSWORD,
        "Parol kamida {MIN_PASSWORD} belgidan iborat bo'lsin"
    );
    let hash = Argon2::default()
        .hash_password(password.as_bytes())
        .ok()
        .context("Parol xeshlanmadi")?
        .to_string();
    sqlx::query(
        "INSERT INTO admins (login, password_hash) VALUES (?, ?)
         ON CONFLICT (login) DO UPDATE SET password_hash = excluded.password_hash",
    )
    .bind(login)
    .bind(hash)
    .execute(db)
    .await?;
    sqlx::query("DELETE FROM sessions WHERE login = ?")
        .bind(login)
        .execute(db)
        .await?;
    Ok(())
}
