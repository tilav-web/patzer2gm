//! Admin panelga kirish.
//!
//! Kirganda tasodifiy kalit yasaladi: brauzerda cookie bo'lib, bazada xeshi
//! bo'lib turadi. Har so'rovda ikkalasi solishtiriladi.

use std::{io::IsTerminal, time::Duration};

use anyhow::Context;
use argon2::{Argon2, PasswordHash, PasswordHasher, PasswordVerifier};
use axum::{
    Json,
    extract::{FromRequestParts, Path, State},
    http::{HeaderMap, StatusCode, header, request::Parts},
};
use axum_extra::extract::{
    CookieJar,
    cookie::{Cookie, SameSite},
};
use serde::{Deserialize, Serialize};
use serde_json::json;
use sha2::{Digest, Sha256};
use sqlx::PgPool;

use crate::{
    App,
    audit::{self, Action},
    error::{AppError, Result},
};

const COOKIE: &str = "patzer2gm_admin";
const SESSION_DAYS: i32 = 30;
const MIN_PASSWORD: usize = 12;

/// Kirgan admin. Manzillar umumiy himoyalangan (`main.rs` dagi `router`).
/// Funksiyaga kimligi kerak bo'lsa, parametriga `Admin` yoziladi.
#[derive(Clone, Serialize)]
pub struct Admin {
    pub login: String,
    #[serde(skip)]
    session: i64,
}

impl FromRequestParts<App> for Admin {
    type Rejection = AppError;

    async fn from_request_parts(parts: &mut Parts, app: &App) -> Result<Self> {
        // Umumiy himoyadan o'tayotganda topilgan, bazaga qayta borilmaydi.
        if let Some(admin) = parts.extensions.get::<Self>() {
            return Ok(admin.clone());
        }
        let cookies = CookieJar::from_headers(&parts.headers);
        let key = cookies.get(COOKIE).ok_or(AppError::Unauthorized)?.value();
        let (session, login, is_stale): (i64, String, bool) = sqlx::query_as(
            "SELECT id, login, seen_at < now() - INTERVAL '5 minutes'
             FROM sessions WHERE key_hash = $1 AND expires_at > now()",
        )
        .bind(hash_key(key))
        .fetch_optional(&app.db)
        .await?
        .ok_or(AppError::Unauthorized)?;
        // Har so'rovda emas: bazaga bekorga yozilmasin.
        if is_stale {
            sqlx::query("UPDATE sessions SET seen_at = now() WHERE id = $1")
                .bind(session)
                .execute(&app.db)
                .await?;
        }
        let admin = Self { login, session };
        parts.extensions.insert(admin.clone());
        Ok(admin)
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
    headers: HeaderMap,
    Json(credentials): Json<Credentials>,
) -> Result<(CookieJar, Json<serde_json::Value>)> {
    let Credentials { login, password } = credentials;
    if !check_password(&app, &login, password).await? {
        return Err(AppError::Bad("Login yoki parol noto'g'ri"));
    }

    let key = random_key();
    let browser: String = headers
        .get(header::USER_AGENT)
        .and_then(|value| value.to_str().ok())
        .unwrap_or_default()
        .chars()
        .take(300)
        .collect();
    let mut transaction = app.db.begin().await?;
    sqlx::query("DELETE FROM sessions WHERE expires_at <= now()")
        .execute(&mut *transaction)
        .await?;
    sqlx::query(
        "INSERT INTO sessions (key_hash, login, expires_at, browser)
         VALUES ($1, $2, now() + make_interval(days => $3), $4)",
    )
    .bind(hash_key(&key))
    .bind(&login)
    .bind(SESSION_DAYS)
    .bind(&browser)
    .execute(&mut *transaction)
    .await?;
    let details = json!({ "browser": browser });
    audit::record(&mut *transaction, &login, Action::Login, details).await?;
    transaction.commit().await?;
    Ok((
        cookies.add(session_cookie(key)),
        Json(json!({ "login": login })),
    ))
}

/// Parollarni birma-bir terib ko'rish sekin bo'lsin: tekshiruv navbat bilan
/// o'tadi va har xatodan keyin kutiladi.
async fn check_password(app: &App, login: &str, password: String) -> Result<bool> {
    let saved: Option<String> =
        sqlx::query_scalar("SELECT password_hash FROM admins WHERE login = $1")
            .bind(login)
            .fetch_optional(&app.db)
            .await?;
    let _turn = app.login_gate.acquire().await?;
    // argon2 ataylab sekin hisoblaydi, boshqa so'rovlar esa kutib qolmasin.
    let matches = tokio::task::spawn_blocking(move || match saved {
        Some(hash) => password_matches(&password, &hash),
        None => false,
    })
    .await?;
    if !matches {
        tokio::time::sleep(Duration::from_millis(700)).await;
    }
    Ok(matches)
}

/// `POST /api/admin/logout`
pub async fn logout(
    admin: Admin,
    State(app): State<App>,
    cookies: CookieJar,
) -> Result<(CookieJar, StatusCode)> {
    sqlx::query("DELETE FROM sessions WHERE id = $1")
        .bind(admin.session)
        .execute(&app.db)
        .await?;
    Ok((
        cookies.remove(session_cookie(String::new())),
        StatusCode::NO_CONTENT,
    ))
}

/// `GET /api/admin/me`: panel ochilganda kirilganini bilish uchun.
pub async fn me(admin: Admin) -> Json<Admin> {
    Json(admin)
}

#[derive(Deserialize)]
pub struct PasswordChange {
    current: String,
    new: String,
}

/// `PUT /api/admin/password`. Boshqa joylardagi sessiyalar yopiladi.
pub async fn change_password(
    admin: Admin,
    State(app): State<App>,
    Json(change): Json<PasswordChange>,
) -> Result<StatusCode> {
    if change.new.chars().count() < MIN_PASSWORD {
        return Err(AppError::Bad(
            "Yangi parol kamida 12 belgidan iborat bo'lsin",
        ));
    }
    if !check_password(&app, &admin.login, change.current).await? {
        return Err(AppError::Bad("Hozirgi parol noto'g'ri"));
    }
    let hash = tokio::task::spawn_blocking(move || hash_password(&change.new)).await??;
    let mut transaction = app.db.begin().await?;
    sqlx::query("UPDATE admins SET password_hash = $1 WHERE login = $2")
        .bind(hash)
        .bind(&admin.login)
        .execute(&mut *transaction)
        .await?;
    sqlx::query("DELETE FROM sessions WHERE login = $1 AND id <> $2")
        .bind(&admin.login)
        .bind(admin.session)
        .execute(&mut *transaction)
        .await?;
    audit::record(
        &mut *transaction,
        &admin.login,
        Action::PasswordChanged,
        json!({}),
    )
    .await?;
    transaction.commit().await?;
    Ok(StatusCode::NO_CONTENT)
}

#[derive(Serialize, sqlx::FromRow)]
pub struct Session {
    id: i64,
    created_at: i64,
    seen_at: i64,
    browser: String,
    /// Shu so'rovni yuborgan brauzerniki.
    current: bool,
}

/// `GET /api/admin/sessions`: hozir qayerlardan kirilgan.
pub async fn sessions(admin: Admin, State(app): State<App>) -> Result<Json<Vec<Session>>> {
    let sessions = sqlx::query_as(
        "SELECT id, browser, id = $2 AS current,
                FLOOR(EXTRACT(EPOCH FROM created_at))::BIGINT AS created_at,
                FLOOR(EXTRACT(EPOCH FROM seen_at))::BIGINT AS seen_at
         FROM sessions WHERE login = $1 AND expires_at > now()
         ORDER BY current DESC, sessions.seen_at DESC",
    )
    .bind(&admin.login)
    .bind(admin.session)
    .fetch_all(&app.db)
    .await?;
    Ok(Json(sessions))
}

/// `DELETE /api/admin/sessions/{id}`
pub async fn close_session(
    admin: Admin,
    State(app): State<App>,
    Path(id): Path<i64>,
) -> Result<StatusCode> {
    let mut transaction = app.db.begin().await?;
    let browser: String =
        sqlx::query_scalar("DELETE FROM sessions WHERE id = $1 AND login = $2 RETURNING browser")
            .bind(id)
            .bind(&admin.login)
            .fetch_optional(&mut *transaction)
            .await?
            .ok_or(AppError::NotFound)?;
    let details = json!({ "browser": browser });
    audit::record(
        &mut *transaction,
        &admin.login,
        Action::SessionClosed,
        details,
    )
    .await?;
    transaction.commit().await?;
    Ok(StatusCode::NO_CONTENT)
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

fn hash_password(password: &str) -> anyhow::Result<String> {
    Ok(Argon2::default()
        .hash_password(password.as_bytes())
        .ok()
        .context("Parol xeshlanmadi")?
        .to_string())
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
pub async fn add_admin_from_terminal(db: &PgPool, login: &str) -> anyhow::Result<()> {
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
pub async fn add_admin(db: &PgPool, login: &str, password: &str) -> anyhow::Result<()> {
    anyhow::ensure!(
        password.chars().count() >= MIN_PASSWORD,
        "Parol kamida {MIN_PASSWORD} belgidan iborat bo'lsin"
    );
    let hash = hash_password(password)?;
    sqlx::query(
        "INSERT INTO admins (login, password_hash) VALUES ($1, $2)
         ON CONFLICT (login) DO UPDATE SET password_hash = excluded.password_hash",
    )
    .bind(login)
    .bind(hash)
    .execute(db)
    .await?;
    sqlx::query("DELETE FROM sessions WHERE login = $1")
        .bind(login)
        .execute(db)
        .await?;
    Ok(())
}
