//! Ilovadagi "Fikr bildirish" formasidan kelgan xabarlar.

use axum::{
    Json,
    extract::{Path, Query, State},
    http::StatusCode,
};
use serde::{Deserialize, Serialize};
use serde_json::json;

use crate::{
    App,
    audit::{self, Action},
    auth::Admin,
    devices::Platform,
    error::{AppError, Result},
    language::Language,
};

const PAGE_SIZE: i64 = 30;
/// Ilovadagi maydonlar ham shundan uzunini yozdirmaydi.
const MAX_TEXT: usize = 2000;
const MAX_CONTACT: usize = 200;
const MAX_NOTE: usize = 2000;

#[derive(Serialize, Deserialize, sqlx::Type)]
#[serde(rename_all = "lowercase")]
#[sqlx(type_name = "text", rename_all = "lowercase")]
pub enum Kind {
    Problem,
    Idea,
    Other,
}

#[derive(Serialize, Deserialize, sqlx::FromRow)]
pub struct Message {
    kind: Kind,
    text: String,
    /// Bo'sh: javob kutmaydi.
    contact: String,
    platform: Platform,
    build: i32,
    language: Language,
    os: String,
}

/// `POST /api/feedback`
pub async fn add(State(app): State<App>, Json(message): Json<Message>) -> Result<StatusCode> {
    let (text, contact) = (message.text.trim(), message.contact.trim());
    if text.is_empty()
        || text.chars().count() > MAX_TEXT
        || contact.chars().count() > MAX_CONTACT
        || message.os.chars().count() > 100
        || message.build < 0
    {
        return Err(AppError::Bad("Xabar bo'sh yoki juda uzun"));
    }
    sqlx::query(
        "INSERT INTO feedback (kind, text, contact, platform, build, language, os)
         VALUES ($1, $2, $3, $4, $5, $6, $7)",
    )
    .bind(&message.kind)
    .bind(text)
    .bind(contact)
    .bind(message.platform)
    .bind(message.build)
    .bind(message.language)
    .bind(&message.os)
    .execute(&app.db)
    .await?;
    Ok(StatusCode::NO_CONTENT)
}

// ---------- Admin panel uchun ----------

#[derive(Serialize, sqlx::FromRow)]
pub struct Entry {
    id: i64,
    at: i64,
    #[sqlx(flatten)]
    #[serde(flatten)]
    message: Message,
    done: bool,
    note: String,
}

#[derive(Deserialize)]
pub struct ListQuery {
    before: Option<i64>,
}

/// `GET /api/admin/feedback?before=40`: yangilari birinchi.
pub async fn list(
    State(app): State<App>,
    Query(query): Query<ListQuery>,
) -> Result<Json<Vec<Entry>>> {
    let entries = sqlx::query_as(
        "SELECT id, kind, text, contact, platform, build, language, os, done, note,
                FLOOR(EXTRACT(EPOCH FROM at))::BIGINT AS at
         FROM feedback WHERE id < $1 ORDER BY id DESC LIMIT $2",
    )
    .bind(query.before.unwrap_or(i64::MAX))
    .bind(PAGE_SIZE)
    .fetch_all(&app.db)
    .await?;
    Ok(Json(entries))
}

#[derive(Deserialize)]
pub struct Mark {
    done: bool,
    /// Faqat adminning o'zi uchun.
    note: String,
}

/// `PUT /api/admin/feedback/{id}`
pub async fn mark(
    State(app): State<App>,
    Path(id): Path<i64>,
    Json(mark): Json<Mark>,
) -> Result<StatusCode> {
    if mark.note.chars().count() > MAX_NOTE {
        return Err(AppError::Bad("Izoh juda uzun"));
    }
    let changed = sqlx::query("UPDATE feedback SET done = $2, note = $3 WHERE id = $1")
        .bind(id)
        .bind(mark.done)
        .bind(mark.note.trim())
        .execute(&app.db)
        .await?;
    if changed.rows_affected() == 0 {
        return Err(AppError::NotFound);
    }
    Ok(StatusCode::NO_CONTENT)
}

/// `DELETE /api/admin/feedback/{id}`. Jurnalga matni yozilmaydi: o'chirilgani
/// haqiqatan ham yo'qolsin.
pub async fn remove(
    admin: Admin,
    State(app): State<App>,
    Path(id): Path<i64>,
) -> Result<StatusCode> {
    let mut transaction = app.db.begin().await?;
    let removed = sqlx::query("DELETE FROM feedback WHERE id = $1")
        .bind(id)
        .execute(&mut *transaction)
        .await?;
    if removed.rows_affected() == 0 {
        return Err(AppError::NotFound);
    }
    audit::record(
        &mut *transaction,
        &admin.login,
        Action::FeedbackDeleted,
        json!({}),
    )
    .await?;
    transaction.commit().await?;
    Ok(StatusCode::NO_CONTENT)
}
