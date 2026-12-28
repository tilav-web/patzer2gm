//! Chop etilgan kontent. Ilova oxirgi nusxaning raqamini `/api/config` dan
//! bilib oladi, o'zida yo'q bo'lsa yuklaydi.

use std::collections::HashMap;

use axum::{
    Json,
    extract::{Path, State},
    http::{StatusCode, header},
    response::IntoResponse,
};
use serde::{Deserialize, Serialize};
use serde_json::json;
use sha2::{Digest, Sha256};
use sqlx::{PgConnection, PgExecutor, PgPool};

use crate::{
    App,
    audit::{self, Action},
    auth::{Admin, hex},
    error::{AppError, Result},
};

const HISTORY: i64 = 50;
const MAX_NOTE: usize = 200;

#[derive(Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize, sqlx::Type)]
#[serde(rename_all = "lowercase")]
#[sqlx(type_name = "text", rename_all = "lowercase")]
pub enum Kind {
    Lessons,
    Puzzles,
}

/// Ilova yangisi bor-yo'qligini shundan biladi.
#[derive(Serialize, sqlx::FromRow)]
pub struct Latest {
    version: i32,
    format: i32,
    sha256: String,
}

pub async fn latest(db: &PgPool) -> sqlx::Result<HashMap<Kind, Latest>> {
    #[derive(sqlx::FromRow)]
    struct Row {
        kind: Kind,
        #[sqlx(flatten)]
        latest: Latest,
    }
    let rows: Vec<Row> = sqlx::query_as(
        "SELECT DISTINCT ON (kind) kind, version, format, sha256
         FROM releases ORDER BY kind, version DESC",
    )
    .fetch_all(db)
    .await?;
    Ok(rows.into_iter().map(|row| (row.kind, row.latest)).collect())
}

/// Oxirgi chop etilgan nusxaning raqami va matni.
pub async fn latest_body(
    db: impl PgExecutor<'_>,
    kind: Kind,
) -> sqlx::Result<Option<(i32, String)>> {
    sqlx::query_as(
        "SELECT version, body FROM releases WHERE kind = $1 ORDER BY version DESC LIMIT 1",
    )
    .bind(kind)
    .fetch_optional(db)
    .await
}

pub async fn add(
    db: &mut PgConnection,
    kind: Kind,
    format: i32,
    body: &str,
    note: &str,
) -> sqlx::Result<i32> {
    sqlx::query_scalar(
        "INSERT INTO releases (kind, version, format, body, sha256, note)
         SELECT $1, COALESCE(MAX(version), 0) + 1, $2, $3, $4, $5 FROM releases WHERE kind = $1
         RETURNING version",
    )
    .bind(kind)
    .bind(format)
    .bind(body)
    .bind(hex(&Sha256::digest(body)))
    .bind(note)
    .fetch_one(db)
    .await
}

#[derive(Deserialize)]
pub struct Publish {
    pub note: String,
}

pub fn check_note(note: &str) -> Result<&str> {
    let note = note.trim();
    if note.chars().count() > MAX_NOTE {
        return Err(AppError::Bad("Izoh juda uzun"));
    }
    Ok(note)
}

/// `GET /api/content/{kind}/{version}`. Nusxa o'zgarmaydi, shuning uchun
/// istagancha keshda tursa bo'ladi.
pub async fn get(
    State(app): State<App>,
    Path((kind, version)): Path<(Kind, i32)>,
) -> Result<impl IntoResponse> {
    let body: String =
        sqlx::query_scalar("SELECT body FROM releases WHERE kind = $1 AND version = $2")
            .bind(kind)
            .bind(version)
            .fetch_optional(&app.db)
            .await?
            .ok_or(AppError::NotFound)?;
    Ok((
        [
            (header::CONTENT_TYPE, "application/json"),
            (header::CACHE_CONTROL, "public, max-age=31536000, immutable"),
        ],
        body,
    ))
}

// ---------- Admin panel uchun ----------

#[derive(Serialize, sqlx::FromRow)]
pub struct Release {
    version: i32,
    note: String,
    created_at: i64,
}

/// `GET /api/admin/releases/{kind}`: yangilari birinchi.
pub async fn list(State(app): State<App>, Path(kind): Path<Kind>) -> Result<Json<Vec<Release>>> {
    let releases = sqlx::query_as(
        "SELECT version, note, FLOOR(EXTRACT(EPOCH FROM created_at))::BIGINT AS created_at
         FROM releases WHERE kind = $1 ORDER BY version DESC LIMIT $2",
    )
    .bind(kind)
    .bind(HISTORY)
    .fetch_all(&app.db)
    .await?;
    Ok(Json(releases))
}

/// `POST /api/admin/releases/{kind}/{version}/restore`: eski nusxa yangi raqam
/// bilan qayta chiqadi. Qoralamaga tegilmaydi.
pub async fn restore(
    admin: Admin,
    State(app): State<App>,
    Path((kind, version)): Path<(Kind, i32)>,
) -> Result<StatusCode> {
    let mut transaction = app.db.begin().await?;
    let (format, body): (i32, String) =
        sqlx::query_as("SELECT format, body FROM releases WHERE kind = $1 AND version = $2")
            .bind(kind)
            .bind(version)
            .fetch_optional(&mut *transaction)
            .await?
            .ok_or(AppError::NotFound)?;
    let note = format!("{version}-nashr qaytarildi");
    let new = add(&mut transaction, kind, format, &body, &note).await?;
    audit::record(
        &mut *transaction,
        &admin.login,
        Action::ReleaseRestored,
        json!({ "kind": kind, "version": new, "from": version }),
    )
    .await?;
    transaction.commit().await?;
    Ok(StatusCode::NO_CONTENT)
}
