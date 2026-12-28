//! Statistika: faqat rozi bo'lgan foydalanuvchilarning ilovasi yuboradi.
//!
//! Username, o'yinlar va IP saqlanmaydi. Voqealar ro'yxati qat'iy: ilova boshqa
//! narsa yuborsa, server qabul qilmaydi.

use std::time::Duration;

use axum::{
    Json,
    extract::{Path, Query, State},
    http::StatusCode,
};
use serde::{Deserialize, Serialize};
use sqlx::{PgExecutor, PgPool};

use crate::{
    App,
    devices::Platform,
    error::{AppError, Result},
    language::Language,
};

const MAX_EVENTS: usize = 50;
/// Internet bo'lmaganda ilova voqealarni kutib turib yuboradi.
const MAX_AGO: i32 = 2 * 24 * 60 * 60;
/// Tozalashdagi muddatlar PRIVACY.md da va'da qilingan.
const CLEAN_EVERY: Duration = Duration::from_secs(60 * 60);

/// Statistikaga rozi bo'lgan ilova.
#[derive(Deserialize)]
pub struct Install {
    id: String,
    pub platform: Platform,
    pub build: i32,
    language: Language,
}

impl Install {
    pub fn id(&self) -> &str {
        &self.id
    }

    pub async fn save(&self, db: impl PgExecutor<'_>) -> Result<()> {
        check_id(&self.id)?;
        if self.build < 0 {
            return Err(AppError::Bad("Yig'ish raqami noto'g'ri"));
        }
        sqlx::query(
            "INSERT INTO installs (id, platform, build, language) VALUES ($1, $2, $3, $4)
             ON CONFLICT (id) DO UPDATE SET
               platform = excluded.platform,
               build = excluded.build,
               language = excluded.language,
               seen_at = now()",
        )
        .bind(&self.id)
        .bind(self.platform)
        .bind(self.build)
        .bind(self.language)
        .execute(db)
        .await?;
        Ok(())
    }
}

fn check_id(id: &str) -> Result<()> {
    if id.len() != 32 || !id.bytes().all(|b| b.is_ascii_hexdigit()) {
        return Err(AppError::Bad("Belgi noto'g'ri"));
    }
    Ok(())
}

/// Ilovadagi nusxasi: app/lib/remote/telemetry.dart
#[derive(Clone, Copy, Deserialize, sqlx::Type)]
#[serde(rename_all = "snake_case")]
#[sqlx(type_name = "text", rename_all = "snake_case")]
pub enum EventName {
    Open,
    Section,
    AnalysisStarted,
    AnalysisFinished,
    AnalysisStopped,
    ExerciseSolved,
    LessonStarted,
    LessonFinished,
    LessonLeft,
    /// Oldingi safar ilova ochiq turib o'chib qolgan.
    UnexpectedExit,
    /// Yangilik ekranda ko'rindi. `detail`: post raqami, quyida ham.
    NewsSeen,
    /// Bildirishnomasi bosildi.
    NewsOpened,
}

#[derive(Deserialize)]
pub struct Event {
    name: EventName,
    detail: Option<String>,
    value: Option<i32>,
    /// Necha soniya oldin. Qurilma soati noto'g'ri bo'lishi mumkin, shuning
    /// uchun vaqtning o'zi yuborilmaydi.
    ago: i32,
}

#[derive(Deserialize)]
pub struct Batch {
    install: Install,
    events: Vec<Event>,
}

/// `POST /api/events`
pub async fn add(State(app): State<App>, Json(batch): Json<Batch>) -> Result<StatusCode> {
    let valid = |event: &Event| {
        event.detail.as_ref().is_none_or(|detail| {
            (1..=40).contains(&detail.len()) && detail.bytes().all(|b| b.is_ascii_alphanumeric())
        })
    };
    if batch.events.len() > MAX_EVENTS || !batch.events.iter().all(valid) {
        return Err(AppError::Bad("Voqealar noto'g'ri"));
    }
    let mut transaction = app.db.begin().await?;
    batch.install.save(&mut *transaction).await?;
    for event in batch.events {
        sqlx::query(
            "INSERT INTO events (install_id, name, detail, value, at)
             VALUES ($1, $2, $3, $4, now() - make_interval(secs => $5))",
        )
        .bind(batch.install.id())
        .bind(event.name)
        .bind(event.detail)
        .bind(event.value)
        .bind(f64::from(event.ago.clamp(0, MAX_AGO)))
        .execute(&mut *transaction)
        .await?;
    }
    transaction.commit().await?;
    Ok(StatusCode::NO_CONTENT)
}

/// `DELETE /api/installs/{id}`: rozilik qaytarib olindi. Belgini faqat o'sha
/// ilovaning o'zi biladi.
pub async fn forget(State(app): State<App>, Path(id): Path<String>) -> Result<StatusCode> {
    check_id(&id)?;
    sqlx::query("DELETE FROM installs WHERE id = $1")
        .bind(id)
        .execute(&app.db)
        .await?;
    Ok(StatusCode::NO_CONTENT)
}

// ---------- Tozalash ----------

/// Server ishlab turganda har soatda eskirganini o'chiradi.
pub async fn keep_clean(db: PgPool) {
    let mut timer = tokio::time::interval(CLEAN_EVERY);
    loop {
        timer.tick().await;
        if let Err(error) = clean(&db).await {
            tracing::error!("Tozalanmadi: {error:#}");
        }
    }
}

pub async fn clean(db: &PgPool) -> sqlx::Result<()> {
    // Kunlik yig'indi voqealar o'chishidan oldin yozilsin.
    update_daily(db).await?;
    for query in [
        "DELETE FROM events WHERE at < now() - interval '90 days'",
        "DELETE FROM installs WHERE seen_at < now() - interval '90 days'",
        "DELETE FROM crash_reports WHERE at < now() - interval '90 days'",
        "DELETE FROM crash_groups g
         WHERE NOT EXISTS (SELECT FROM crash_reports WHERE group_id = g.id)",
        "DELETE FROM feedback WHERE at < now() - interval '1 year'",
    ] {
        sqlx::query(query).execute(db).await?;
    }
    Ok(())
}

/// Voqea ikki kungacha kechikib kelishi mumkin, shuning uchun oxirgi kunlar
/// qayta hisoblanadi.
async fn update_daily(db: &PgPool) -> sqlx::Result<()> {
    sqlx::query(
        "INSERT INTO daily_stats (day, platform, users)
         SELECT (at AT TIME ZONE 'Asia/Tashkent')::DATE AS day, platform,
                COUNT(DISTINCT install_id)
         FROM events JOIN installs ON installs.id = install_id
         WHERE at >= (date_trunc('day', now() AT TIME ZONE 'Asia/Tashkent')
                      - interval '3 days') AT TIME ZONE 'Asia/Tashkent'
         GROUP BY day, platform
         ON CONFLICT (day, platform) DO UPDATE SET users = excluded.users",
    )
    .execute(db)
    .await?;
    Ok(())
}

// ---------- Admin panel uchun ----------

#[derive(Deserialize)]
pub struct StatisticsQuery {
    days: i32,
    /// Yozilmasa, hammasi.
    platform: Option<Platform>,
}

#[derive(Serialize)]
pub struct Statistics {
    /// Oxirgi 24 soat, 7 kun va 30 kunda ishlatganlar.
    active: Active,
    daily: Vec<Day>,
    events: Vec<EventCount>,
    installs: Vec<InstallCount>,
    funnel: Funnel,
}

#[derive(Serialize, sqlx::FromRow)]
struct Active {
    day: i64,
    week: i64,
    month: i64,
}

#[derive(Serialize, sqlx::FromRow)]
struct Day {
    /// "2026-12-28", Toshkent vaqti bilan.
    day: String,
    users: i64,
}

#[derive(Serialize, sqlx::FromRow)]
struct EventCount {
    name: String,
    detail: Option<String>,
    count: i64,
    users: i64,
    /// `value` larning o'rtachasi.
    average: Option<f64>,
}

#[derive(Serialize, sqlx::FromRow)]
struct InstallCount {
    platform: Platform,
    build: i32,
    language: Language,
    users: i64,
}

/// Oxirgi 90 kunda kelganlar qayergacha yetgani.
#[derive(Serialize, sqlx::FromRow)]
struct Funnel {
    opened: i64,
    analysed: i64,
    exercised: i64,
    /// Kelganiga 7 kundan oshganlar va ulardan keyin ham qaytganlari.
    older: i64,
    returned: i64,
}

/// `GET /api/admin/statistics?days=30&platform=ios`
pub async fn statistics(
    State(app): State<App>,
    Query(StatisticsQuery { days, platform }): Query<StatisticsQuery>,
) -> Result<Json<Statistics>> {
    if !(1..=365).contains(&days) {
        return Err(AppError::Bad("Kunlar soni noto'g'ri"));
    }
    update_daily(&app.db).await?;
    let active = sqlx::query_as(
        "SELECT COUNT(DISTINCT install_id) FILTER (WHERE at > now() - interval '1 day') AS day,
                COUNT(DISTINCT install_id) FILTER (WHERE at > now() - interval '7 days') AS week,
                COUNT(DISTINCT install_id) AS month
         FROM events JOIN installs ON installs.id = install_id
         WHERE at > now() - interval '30 days' AND ($1::TEXT IS NULL OR platform = $1)",
    )
    .bind(platform)
    .fetch_one(&app.db)
    .await?;
    // Hech kim kirmagan kunlar ham nol bo'lib ko'rinsin.
    let daily = sqlx::query_as(
        "SELECT to_char(d, 'YYYY-MM-DD') AS day, COALESCE(SUM(users), 0)::BIGINT AS users
         FROM generate_series(1 - $2, 0) AS shift
         CROSS JOIN LATERAL (SELECT (now() AT TIME ZONE 'Asia/Tashkent')::DATE + shift AS d) days
         LEFT JOIN daily_stats ON day = d AND ($1::TEXT IS NULL OR platform = $1)
         GROUP BY d ORDER BY d",
    )
    .bind(platform)
    .bind(days)
    .fetch_all(&app.db)
    .await?;
    let events = sqlx::query_as(
        "SELECT name, detail, COUNT(*) AS count, COUNT(DISTINCT install_id) AS users,
                AVG(value)::FLOAT8 AS average
         FROM events JOIN installs ON installs.id = install_id
         WHERE at > now() - make_interval(days => $2) AND ($1::TEXT IS NULL OR platform = $1)
         GROUP BY name, detail ORDER BY users DESC, count DESC",
    )
    .bind(platform)
    .bind(days)
    .fetch_all(&app.db)
    .await?;
    let installs = sqlx::query_as(
        "SELECT platform, build, language, COUNT(*) AS users
         FROM installs
         WHERE seen_at > now() - interval '30 days' AND ($1::TEXT IS NULL OR platform = $1)
         GROUP BY platform, build, language ORDER BY platform, build DESC, language",
    )
    .bind(platform)
    .fetch_all(&app.db)
    .await?;
    let funnel = sqlx::query_as(
        "SELECT COUNT(*) AS opened,
                COUNT(*) FILTER (WHERE EXISTS (SELECT FROM events
                    WHERE install_id = i.id AND name = 'analysis_started')) AS analysed,
                COUNT(*) FILTER (WHERE EXISTS (SELECT FROM events
                    WHERE install_id = i.id AND name = 'exercise_solved')) AS exercised,
                COUNT(*) FILTER (WHERE created_at < now() - interval '7 days') AS older,
                COUNT(*) FILTER (WHERE EXISTS (SELECT FROM events
                    WHERE install_id = i.id AND at >= i.created_at + interval '7 days')) AS returned
         FROM installs i
         WHERE created_at > now() - interval '90 days' AND ($1::TEXT IS NULL OR platform = $1)",
    )
    .bind(platform)
    .fetch_one(&app.db)
    .await?;
    Ok(Json(Statistics {
        active,
        daily,
        events,
        installs,
        funnel,
    }))
}
