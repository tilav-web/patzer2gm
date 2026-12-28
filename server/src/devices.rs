//! Ilova o'rnatilgan qurilmalar.

use axum::{Json, extract::State, http::StatusCode};
use serde::{Deserialize, Serialize};

use crate::{
    App,
    error::{AppError, Result},
    language::Language,
};

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize, sqlx::Type)]
#[serde(rename_all = "lowercase")]
#[sqlx(type_name = "text", rename_all = "lowercase")]
pub enum Platform {
    Ios,
    Android,
    Windows,
}

#[derive(Clone, Deserialize, sqlx::FromRow)]
pub struct Device {
    /// iOS va Android'da tizim bergan manzil: bildirishnoma aynan shunga
    /// yuboriladi. Windows'da ilova o'zi yasagan tasodifiy belgi.
    pub token: String,
    pub platform: Platform,
    pub language: Language,
}

/// `PUT /api/devices`. Ilova har ochilganda chaqiradi: token ham, til ham
/// vaqt o'tishi bilan o'zgarishi mumkin.
pub async fn register(State(app): State<App>, Json(device): Json<Device>) -> Result<StatusCode> {
    // Token manzilga qo'shiladi, shuning uchun begona belgilar o'tmasin.
    let valid = (16..=4096).contains(&device.token.len())
        && device
            .token
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || b"-_:.".contains(&b));
    if !valid {
        return Err(AppError::Bad("Token noto'g'ri"));
    }
    // Token bor bo'lsa yangilanadi, yo'q bo'lsa qo'shiladi.
    sqlx::query(
        "INSERT INTO devices (token, platform, language, updated_at) VALUES ($1, $2, $3, now())
         ON CONFLICT (token) DO UPDATE SET
           platform = excluded.platform,
           language = excluded.language,
           updated_at = excluded.updated_at",
    )
    .bind(device.token)
    .bind(device.platform)
    .bind(device.language)
    .execute(&app.db)
    .await?;
    Ok(StatusCode::NO_CONTENT)
}

#[derive(Serialize)]
pub struct Stats {
    ios: i64,
    android: i64,
    windows: i64,
    /// Kalitlar sozlanganmi. Yo'q bo'lsa, panel ogohlantiradi.
    ios_ready: bool,
    android_ready: bool,
    /// Hali ko'rilmagan ishlar.
    open_crashes: i64,
    new_feedback: i64,
}

/// `GET /api/admin/stats`
pub async fn stats(State(app): State<App>) -> Result<Json<Stats>> {
    let rows: Vec<(Platform, i64)> =
        sqlx::query_as("SELECT platform, COUNT(*) FROM devices GROUP BY platform")
            .fetch_all(&app.db)
            .await?;
    let (open_crashes, new_feedback) = sqlx::query_as(
        "SELECT (SELECT COUNT(*) FROM crash_groups WHERE fixed IS NULL),
                (SELECT COUNT(*) FROM feedback WHERE NOT done)",
    )
    .fetch_one(&app.db)
    .await?;
    let count = |platform| {
        rows.iter()
            .find(|(found, _)| *found == platform)
            .map_or(0, |(_, count)| *count)
    };
    Ok(Json(Stats {
        ios: count(Platform::Ios),
        android: count(Platform::Android),
        windows: count(Platform::Windows),
        ios_ready: app.push.apns.is_some(),
        android_ready: app.push.fcm.is_some(),
        open_crashes,
        new_feedback,
    }))
}
