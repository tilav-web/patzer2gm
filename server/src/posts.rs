//! Postlar: admin yozadi, ilova o'qiydi.

use std::collections::HashMap;

use axum::{
    Json,
    extract::{Path, Query, State},
    http::StatusCode,
};
use serde::{Deserialize, Serialize};
use serde_json::json;
use sqlx::PgPool;

use crate::{
    App,
    audit::{self, Action},
    auth::Admin,
    error::{AppError, Result},
    language::Language,
    media,
};

const FEED_SIZE: i64 = 30;
const MAX_TITLE: usize = 100;
const MAX_TEXT: usize = 4000;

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
        post.image = post.image.take().map(|name| media::url(&app, &name));
    }
    Ok(Json(posts))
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
    seen: i64,
    opened: i64,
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
    /// Statistikaga rozi bo'lganlardan nechtasi ko'rgan va bildirishnomani
    /// bosgan. Voqealar 90 kun saqlanadi, undan keyin nol.
    seen: i64,
    opened: i64,
}

/// `GET /api/admin/posts?before=40`: bittada 30 ta, yangilari birinchi.
pub async fn list(
    State(app): State<App>,
    Query(query): Query<ListQuery>,
) -> Result<Json<Vec<AdminPost>>> {
    let rows: Vec<PostRow> = sqlx::query_as(
        "SELECT id, FLOOR(EXTRACT(EPOCH FROM created_at))::BIGINT AS created_at, image,
                delivered, failed, finished,
                COALESCE(seen, 0) AS seen, COALESCE(opened, 0) AS opened
         FROM posts
         LEFT JOIN (
             SELECT detail,
                    COUNT(DISTINCT install_id) FILTER (WHERE name = 'news_seen') AS seen,
                    COUNT(DISTINCT install_id) FILTER (WHERE name = 'news_opened') AS opened
             FROM events WHERE name IN ('news_seen', 'news_opened') GROUP BY detail
         ) views ON views.detail = posts.id::TEXT
         WHERE id < $1 ORDER BY id DESC LIMIT $2",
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
            seen: row.seen,
            opened: row.opened,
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

#[derive(Deserialize)]
pub struct NewPost {
    texts: PostTexts,
    /// Kutubxonadagi rasm nomi.
    image: Option<String>,
}

/// `POST /api/admin/posts`
///
/// Post saqlanishi bilan javob qaytadi, bildirishnomalar esa fonda yuboriladi.
pub async fn create(
    admin: Admin,
    State(app): State<App>,
    Json(post): Json<NewPost>,
) -> Result<(StatusCode, Json<serde_json::Value>)> {
    let texts = checked_texts(post.texts)?;

    // Tranzaksiya: yo hammasi yoziladi, yo hech narsa.
    let mut transaction = app.db.begin().await?;
    let id: i64 = sqlx::query_scalar("INSERT INTO posts (image) VALUES ($1) RETURNING id")
        .bind(&post.image)
        .fetch_one(&mut *transaction)
        .await
        .map_err(|error| match error.as_database_error() {
            Some(found) if found.is_foreign_key_violation() => AppError::Bad("Rasm topilmadi"),
            _ => error.into(),
        })?;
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
    let details = json!({ "id": id, "title": texts[&Language::Uz].title });
    audit::record(
        &mut *transaction,
        &admin.login,
        Action::PostCreated,
        details,
    )
    .await?;
    transaction.commit().await?;

    let image = post.image.map(|name| media::url(&app, &name));
    tokio::spawn(async move {
        if let Err(error) = crate::push::broadcast(&app, id, &texts, image.as_deref()).await {
            tracing::error!("Post {id} yuborilmadi: {error:#}");
        }
    });
    Ok((StatusCode::CREATED, Json(json!({ "id": id }))))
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

/// `DELETE /api/admin/posts/{id}`. Ilovadan yo'qoladi, telefonga yetib borgan
/// bildirishnomani esa qaytarib bo'lmaydi. Rasmi kutubxonada qoladi.
pub async fn remove(
    admin: Admin,
    State(app): State<App>,
    Path(id): Path<i64>,
) -> Result<StatusCode> {
    let mut transaction = app.db.begin().await?;
    let title: Option<String> =
        sqlx::query_scalar("SELECT title FROM post_texts WHERE post_id = $1 AND language = 'uz'")
            .bind(id)
            .fetch_optional(&mut *transaction)
            .await?;
    let deleted = sqlx::query("DELETE FROM posts WHERE id = $1")
        .bind(id)
        .execute(&mut *transaction)
        .await?;
    if deleted.rows_affected() == 0 {
        return Err(AppError::NotFound);
    }
    let details = json!({ "id": id, "title": title });
    audit::record(
        &mut *transaction,
        &admin.login,
        Action::PostDeleted,
        details,
    )
    .await?;
    transaction.commit().await?;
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
