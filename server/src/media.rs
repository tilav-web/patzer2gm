//! Rasmlar kutubxonasi: bir marta yuklanadi, keyin istalgan joyda tanlanadi.

use axum::{
    Json,
    body::Bytes,
    extract::{Path, Query, State},
    http::StatusCode,
};
use serde::{Deserialize, Serialize};
use serde_json::json;

use crate::{
    App,
    audit::{self, Action},
    auth::{Admin, hex},
    error::{AppError, Result},
};

/// Bundan katta rasmni Android bildirishnomada ko'rsatmaydi.
const MAX_SIZE: usize = 1024 * 1024;
const PAGE_SIZE: i64 = 60;

/// Tashqaridan ko'rinadigan to'liq havola.
pub fn url(app: &App, name: &str) -> String {
    format!("{}/images/{name}", app.public_url)
}

#[derive(Serialize, sqlx::FromRow)]
pub struct Media {
    id: i64,
    name: String,
    size: Option<i32>,
    created_at: i64,
    /// Nechta postda ishlatilgan.
    used: i64,
}

#[derive(Deserialize)]
pub struct ListQuery {
    before: Option<i64>,
}

/// `GET /api/admin/media?before=40`: yangilari birinchi.
pub async fn list(
    State(app): State<App>,
    Query(query): Query<ListQuery>,
) -> Result<Json<Vec<Media>>> {
    let media = sqlx::query_as(
        "SELECT id, name, size, FLOOR(EXTRACT(EPOCH FROM created_at))::BIGINT AS created_at,
                (SELECT COUNT(*) FROM posts WHERE image = name) AS used
         FROM media WHERE id < $1 ORDER BY id DESC LIMIT $2",
    )
    .bind(query.before.unwrap_or(i64::MAX))
    .bind(PAGE_SIZE)
    .fetch_all(&app.db)
    .await?;
    Ok(Json(media))
}

/// `POST /api/admin/media`: so'rov tanasi rasmning o'zi.
pub async fn upload(
    State(app): State<App>,
    bytes: Bytes,
) -> Result<(StatusCode, Json<serde_json::Value>)> {
    if bytes.len() > MAX_SIZE {
        return Err(AppError::Bad("Rasm 1 MB dan katta"));
    }
    let extension = extension(&bytes).ok_or(AppError::Bad("Faqat JPEG, PNG yoki WebP rasm"))?;
    let name = format!("{}.{extension}", hex(&rand::random::<[u8; 16]>()));
    tokio::fs::write(app.images.join(&name), &bytes).await?;
    sqlx::query("INSERT INTO media (name, size) VALUES ($1, $2)")
        .bind(&name)
        .bind(bytes.len() as i32)
        .execute(&app.db)
        .await?;
    Ok((StatusCode::CREATED, Json(json!({ "name": name }))))
}

/// Fayl nomiga ishonilmaydi: turi birinchi baytlaridan aniqlanadi.
fn extension(bytes: &[u8]) -> Option<&'static str> {
    if bytes.starts_with(&[0xFF, 0xD8, 0xFF]) {
        Some("jpg")
    } else if bytes.starts_with(b"\x89PNG\r\n\x1a\n") {
        Some("png")
    } else if bytes.starts_with(b"RIFF") && bytes.get(8..12) == Some(b"WEBP") {
        Some("webp")
    } else {
        None
    }
}

/// `DELETE /api/admin/media/{id}`
pub async fn remove(
    admin: Admin,
    State(app): State<App>,
    Path(id): Path<i64>,
) -> Result<StatusCode> {
    let mut transaction = app.db.begin().await?;
    let name: String = sqlx::query_scalar("DELETE FROM media WHERE id = $1 RETURNING name")
        .bind(id)
        .fetch_optional(&mut *transaction)
        .await
        .map_err(|error| match error.as_database_error() {
            Some(found) if found.is_foreign_key_violation() => {
                AppError::Bad("Bu rasm postda turibdi, avval postni o'chiring")
            }
            _ => error.into(),
        })?
        .ok_or(AppError::NotFound)?;
    let details = json!({ "name": name });
    audit::record(
        &mut *transaction,
        &admin.login,
        Action::MediaDeleted,
        details,
    )
    .await?;
    transaction.commit().await?;
    tokio::fs::remove_file(app.images.join(name)).await.ok();
    Ok(StatusCode::NO_CONTENT)
}
