//! O'zgarishlar jurnali: paneldagi har bir muhim ish shu yerga yoziladi.

use axum::{
    Json,
    extract::{Query, State},
};
use serde::{Deserialize, Serialize};
use serde_json::Value;
use sqlx::PgExecutor;

use crate::{App, error::Result};

const PAGE_SIZE: i64 = 50;

/// Paneldagi matnlari: `admin/src/lib/audit.ts`.
#[derive(Clone, Copy, sqlx::Type)]
#[sqlx(type_name = "text", rename_all = "snake_case")]
pub enum Action {
    Login,
    PasswordChanged,
    SessionClosed,
    PostCreated,
    PostDeleted,
    MediaDeleted,
    FeatureChanged,
    VersionChanged,
    CrashFixed,
    CrashReopened,
    FeedbackDeleted,
    LessonCreated,
    LessonChanged,
    LessonDeleted,
    LessonsPublished,
    ReleaseRestored,
    PuzzleChanged,
    PuzzlesPublished,
    DailyChanged,
}

/// O'zgarish bilan bitta tranzaksiyada chaqirilsa, jurnal undan ortda qolmaydi.
pub async fn record(
    db: impl PgExecutor<'_>,
    login: &str,
    action: Action,
    details: Value,
) -> sqlx::Result<()> {
    sqlx::query("INSERT INTO audit_log (login, action, details) VALUES ($1, $2, $3)")
        .bind(login)
        .bind(action)
        .bind(details)
        .execute(db)
        .await?;
    Ok(())
}

#[derive(Serialize, sqlx::FromRow)]
pub struct Entry {
    id: i64,
    at: i64,
    login: String,
    action: String,
    details: Value,
}

#[derive(Deserialize)]
pub struct ListQuery {
    before: Option<i64>,
}

/// `GET /api/admin/audit?before=40`: yangilari birinchi.
pub async fn list(
    State(app): State<App>,
    Query(query): Query<ListQuery>,
) -> Result<Json<Vec<Entry>>> {
    let entries = sqlx::query_as(
        "SELECT id, FLOOR(EXTRACT(EPOCH FROM at))::BIGINT AS at, login, action, details
         FROM audit_log WHERE id < $1 ORDER BY id DESC LIMIT $2",
    )
    .bind(query.before.unwrap_or(i64::MAX))
    .bind(PAGE_SIZE)
    .fetch_all(&app.db)
    .await?;
    Ok(Json(entries))
}
