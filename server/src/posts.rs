//! Postlar: admin yozadi, ilova o'qiydi.

use std::collections::HashMap;

use axum::{
    Json,
    extract::{Multipart, Path, Query, State},
    http::StatusCode,
};
use serde::{Deserialize, Serialize};
use sqlx::PgPool;

use crate::{
    App,
    auth::{Admin, hex},
    error::{AppError, Result},
    language::Language,
};

const FEED_SIZE: i64 = 30;
const MAX_TITLE: usize = 100;
const MAX_TEXT: usize = 4000;
/// Bundan katta rasmni Android bildirishnomada ko'rsatmaydi.
const MAX_IMAGE: usize = 1024 * 1024;

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct PostText {
    pub title: String,
    pub text: String,
}

/// Postning barcha tillardagi matni.
pub type PostTexts = HashMap<Language, PostText>;

/// So'ralgan tildagi matn, u bo'lmasa o'zbekchasi.
pub fn text_for(texts: &PostTexts, language: Language) -> Option<&PostText> {
    texts.get(&language).or_else(|| texts.get(&Language::Uz))
}

// ---------- Ilova uchun ----------

#[derive(Deserialize)]
pub struct FeedQuery {
    language: Language,
    /// Shundan keyingi postlar. Berilmasa, oxirgilari.
    #[serde(default)]
    after: i64,
}

#[derive(Serialize, sqlx::FromRow)]
pub struct FeedPost {
    id: i64,
    /// 1970-yildan beri o'tgan soniyalar, quyida ham shunday.
    created_at: i64,
    title: String,
    text: String,
    /// To'liq havola.
    image: Option<String>,
}

/// `GET /api/posts?language=uz&after=12`, yangilari birinchi.
pub async fn feed(
    State(app): State<App>,
    Query(query): Query<FeedQuery>,
) -> Result<Json<Vec<FeedPost>>> {
    let mut posts: Vec<FeedPost> = sqlx::query_as(
        "SELECT p.id, FLOOR(EXTRACT(EPOCH FROM p.created_at))::BIGINT AS created_at, p.image,
                COALESCE(own.title, uz.title) AS title,
                COALESCE(own.text, uz.text) AS text
         FROM posts p
         JOIN post_texts uz ON uz.post_id = p.id AND uz.language = 'uz'
         LEFT JOIN post_texts own ON own.post_id = p.id AND own.language = $1
         WHERE p.id > $2
         ORDER BY p.id DESC
         LIMIT $3",
    )
    .bind(query.language)
    .bind(query.after)
    .bind(FEED_SIZE)
    .fetch_all(&app.db)
    .await?;
    for post in &mut posts {
        post.image = post.image.take().map(|name| image_url(&app, &name));
    }
    Ok(Json(posts))
}

fn image_url(app: &App, name: &str) -> String {
    format!("{}/images/{name}", app.public_url)
}

// ---------- Admin panel uchun ----------

#[derive(sqlx::FromRow)]
struct PostRow {
    id: i64,
    created_at: i64,
    image: Option<String>,
    delivered: i32,
    failed: i32,
    finished: bool,
}

#[derive(Serialize)]
pub struct AdminPost {
    id: i64,
    created_at: i64,
    /// Panel bilan server bir manzilda, shuning uchun qisqa havola.
    image: Option<String>,
    texts: PostTexts,
    delivered: i32,
    failed: i32,
    finished: bool,
}

/// `GET /api/admin/posts?before=40`: bittada 30 ta, yangilari birinchi.
pub async fn list(
    _: Admin,
    State(app): State<App>,
    Query(query): Query<ListQuery>,
) -> Result<Json<Vec<AdminPost>>> {
    let rows: Vec<PostRow> = sqlx::query_as(
        "SELECT id, FLOOR(EXTRACT(EPOCH FROM created_at))::BIGINT AS created_at, image,
                delivered, failed, finished
         FROM posts WHERE id < $1 ORDER BY id DESC LIMIT $2",
    )
    .bind(query.before.unwrap_or(i64::MAX))
    .bind(FEED_SIZE)
    .fetch_all(&app.db)
    .await?;
    let mut posts = Vec::with_capacity(rows.len());
    for row in rows {
        posts.push(AdminPost {
            texts: load_texts(&app.db, row.id).await?,
            id: row.id,
            created_at: row.created_at,
            image: row.image.map(|name| format!("/images/{name}")),
            delivered: row.delivered,
            failed: row.failed,
            finished: row.finished,
        });
    }
    Ok(Json(posts))
}

#[derive(Deserialize)]
pub struct ListQuery {
    before: Option<i64>,
}

async fn load_texts(db: &PgPool, post_id: i64) -> sqlx::Result<PostTexts> {
    let rows: Vec<(Language, String, String)> =
        sqlx::query_as("SELECT language, title, text FROM post_texts WHERE post_id = $1")
            .bind(post_id)
            .fetch_all(db)
            .await?;
    Ok(rows
        .into_iter()
        .map(|(language, title, text)| (language, PostText { title, text }))
        .collect())
}

/// `POST /api/admin/posts`: `texts` (JSON) va ixtiyoriy `image` (fayl).
///
/// Post saqlanishi bilan javob qaytadi, bildirishnomalar esa fonda yuboriladi.
pub async fn create(
    admin: Admin,
    State(app): State<App>,
    mut form: Multipart,
) -> Result<(StatusCode, Json<serde_json::Value>)> {
    let mut texts = PostTexts::new();
    let mut image = None;
    while let Some(field) = form.next_field().await.map_err(bad_form)? {
        match field.name() {
            Some("texts") => {
                texts = serde_json::from_slice(&field.bytes().await.map_err(bad_form)?)
                    .map_err(|_| AppError::Bad("Post matni noto'g'ri"))?;
            }
            Some("image") => image = Some(field.bytes().await.map_err(bad_form)?),
            _ => {}
        }
    }
    let texts = checked_texts(texts)?;

    let mut image_name = None;
    if let Some(bytes) = image {
        if bytes.len() > MAX_IMAGE {
            return Err(AppError::Bad("Rasm 1 MB dan katta"));
        }
        let extension =
            image_extension(&bytes).ok_or(AppError::Bad("Faqat JPEG, PNG yoki WebP rasm"))?;
        let name = format!("{}.{extension}", hex(&rand::random::<[u8; 16]>()));
        tokio::fs::write(app.images.join(&name), &bytes).await?;
        image_name = Some(name);
    }

    // Tranzaksiya: yo hammasi yoziladi, yo hech narsa.
    let mut transaction = app.db.begin().await?;
    let id: i64 = sqlx::query_scalar("INSERT INTO posts (image) VALUES ($1) RETURNING id")
        .bind(&image_name)
        .fetch_one(&mut *transaction)
        .await?;
    for (language, text) in &texts {
        sqlx::query(
            "INSERT INTO post_texts (post_id, language, title, text) VALUES ($1, $2, $3, $4)",
        )
        .bind(id)
        .bind(language)
        .bind(&text.title)
        .bind(&text.text)
        .execute(&mut *transaction)
        .await?;
    }
    transaction.commit().await?;
    tracing::info!("{} yangi post yozdi: {id}", admin.login);

    let image = image_name.map(|name| image_url(&app, &name));
    tokio::spawn(async move {
        if let Err(error) = crate::push::broadcast(&app, id, &texts, image.as_deref()).await {
            tracing::error!("Post {id} yuborilmadi: {error:#}");
        }
    });
    Ok((StatusCode::CREATED, Json(serde_json::json!({ "id": id }))))
}

fn bad_form(_: axum::extract::multipart::MultipartError) -> AppError {
    AppError::Bad("So'rov o'qilmadi yoki juda katta")
}

/// Bo'sh qoldirilgan tillarni olib tashlaydi, qolganini tekshiradi.
fn checked_texts(texts: PostTexts) -> Result<PostTexts> {
    let mut checked = PostTexts::new();
    for (language, PostText { title, text }) in texts {
        let (title, text) = (title.trim(), text.trim());
        if title.is_empty() && text.is_empty() {
            continue;
        }
        if title.is_empty() || text.is_empty() {
            return Err(AppError::Bad("Sarlavha ham, matn ham kerak"));
        }
        if title.chars().count() > MAX_TITLE || text.chars().count() > MAX_TEXT {
            return Err(AppError::Bad("Sarlavha yoki matn juda uzun"));
        }
        checked.insert(
            language,
            PostText {
                title: title.into(),
                text: text.into(),
            },
        );
    }
    if !checked.contains_key(&Language::Uz) {
        return Err(AppError::Bad("O'zbekcha matn shart"));
    }
    Ok(checked)
}

/// Fayl nomiga ishonilmaydi: turi birinchi baytlaridan aniqlanadi.
fn image_extension(bytes: &[u8]) -> Option<&'static str> {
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

/// `DELETE /api/admin/posts/{id}`. Ilovadan yo'qoladi, telefonga yetib borgan
/// bildirishnomani esa qaytarib bo'lmaydi.
pub async fn remove(
    admin: Admin,
    State(app): State<App>,
    Path(id): Path<i64>,
) -> Result<StatusCode> {
    let image: Option<String> =
        sqlx::query_scalar("DELETE FROM posts WHERE id = $1 RETURNING image")
            .bind(id)
            .fetch_optional(&app.db)
            .await?
            .ok_or(AppError::NotFound)?;
    if let Some(name) = image {
        tokio::fs::remove_file(app.images.join(name)).await.ok();
    }
    tracing::info!("{} postni o'chirdi: {id}", admin.login);
    Ok(StatusCode::NO_CONTENT)
}

/// Server yuborish o'rtasida o'chgan bo'lsa, davom ettirilmaydi: kimga yetib
/// borgani noma'lum, bildirishnoma esa ikki marta kelmasin.
pub async fn finish_interrupted(db: &PgPool) -> sqlx::Result<()> {
    sqlx::query("UPDATE posts SET finished = true WHERE NOT finished")
        .execute(db)
        .await?;
    Ok(())
}
