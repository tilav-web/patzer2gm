//! Ilovaning masofaviy sozlamalari: qaysi funksiya yoqiq va qaysi versiya
//! yangilanishi kerak. Ilova ularni ochilganda so'raydi, javob kelmasa oxirgi
//! olganini ishlatadi.

use std::collections::HashMap;

use axum::{
    Json,
    extract::{Path, Query, State},
    http::StatusCode,
};
use serde::{Deserialize, Serialize};
use serde_json::{Value, json};
use sqlx::{PgPool, types::Json as Jsonb};

use crate::{
    App,
    audit::{self, Action},
    auth::Admin,
    devices::Platform,
    error::{AppError, Result},
    language::Language,
    releases,
};

const MAX_MESSAGE: usize = 500;

#[derive(Serialize, sqlx::FromRow)]
pub struct Feature {
    key: String,
    platform: Platform,
    #[sqlx(flatten)]
    #[serde(flatten)]
    rule: Rule,
}

#[derive(Serialize, Deserialize, sqlx::FromRow)]
pub struct Rule {
    enabled: bool,
    min_build: i32,
    percent: i32,
}

#[derive(Serialize, sqlx::FromRow)]
pub struct Version {
    platform: Platform,
    #[sqlx(flatten)]
    #[serde(flatten)]
    release: Release,
}

#[derive(Serialize, Deserialize, sqlx::FromRow)]
pub struct Release {
    latest: i32,
    minimum: i32,
    url: String,
    /// Til yozilmagan bo'lsa, ilova o'zining umumiy matnini ko'rsatadi.
    message: Jsonb<HashMap<Language, String>>,
}

async fn load_features(db: &PgPool) -> sqlx::Result<Vec<Feature>> {
    sqlx::query_as("SELECT * FROM features ORDER BY key, platform")
        .fetch_all(db)
        .await
}

async fn load_versions(db: &PgPool) -> sqlx::Result<Vec<Version>> {
    sqlx::query_as("SELECT * FROM app_versions ORDER BY platform")
        .fetch_all(db)
        .await
}

// ---------- Ilova uchun ----------

#[derive(Deserialize)]
pub struct ConfigQuery {
    platform: Platform,
}

/// `GET /api/config?platform=ios`
pub async fn get(State(app): State<App>, Query(query): Query<ConfigQuery>) -> Result<Json<Value>> {
    let features: HashMap<String, Rule> = load_features(&app.db)
        .await?
        .into_iter()
        .filter(|feature| feature.platform == query.platform)
        .map(|feature| (feature.key, feature.rule))
        .collect();
    let release = load_versions(&app.db)
        .await?
        .into_iter()
        .find(|version| version.platform == query.platform)
        .map(|version| version.release);
    let content = releases::latest(&app.db).await?;
    Ok(Json(json!({
        "features": features,
        "release": release,
        "content": content,
    })))
}

// ---------- Admin panel uchun ----------

/// `GET /api/admin/config`: hamma platformalarniki.
pub async fn list(State(app): State<App>) -> Result<Json<Value>> {
    Ok(Json(json!({
        "features": load_features(&app.db).await?,
        "versions": load_versions(&app.db).await?,
    })))
}

/// `PUT /api/admin/features/{key}/{platform}`
pub async fn set_feature(
    admin: Admin,
    State(app): State<App>,
    Path((key, platform)): Path<(String, Platform)>,
    Json(rule): Json<Rule>,
) -> Result<StatusCode> {
    if rule.min_build < 0 || !(0..=100).contains(&rule.percent) {
        return Err(AppError::Bad("Yig'ish raqami yoki foiz noto'g'ri"));
    }
    let mut transaction = app.db.begin().await?;
    let changed = sqlx::query(
        "UPDATE features SET enabled = $3, min_build = $4, percent = $5
         WHERE key = $1 AND platform = $2",
    )
    .bind(&key)
    .bind(platform)
    .bind(rule.enabled)
    .bind(rule.min_build)
    .bind(rule.percent)
    .execute(&mut *transaction)
    .await?;
    if changed.rows_affected() == 0 {
        return Err(AppError::NotFound);
    }
    let details = json!({
        "feature": key,
        "platform": platform,
        "enabled": rule.enabled,
        "min_build": rule.min_build,
        "percent": rule.percent,
    });
    audit::record(
        &mut *transaction,
        &admin.login,
        Action::FeatureChanged,
        details,
    )
    .await?;
    transaction.commit().await?;
    Ok(StatusCode::NO_CONTENT)
}

/// `PUT /api/admin/versions/{platform}`
pub async fn set_version(
    admin: Admin,
    State(app): State<App>,
    Path(platform): Path<Platform>,
    Json(mut release): Json<Release>,
) -> Result<StatusCode> {
    if release.minimum < 0 || release.minimum > release.latest {
        return Err(AppError::Bad(
            "Eng past versiya oxirgisidan baland bo'lmasin",
        ));
    }
    // Ilova bu havolani tashqi brauzerda ochadi.
    if !release.url.starts_with("https://") {
        return Err(AppError::Bad("Havola https:// bilan boshlansin"));
    }
    release.message.retain(|_, text| {
        *text = text.trim().to_owned();
        !text.is_empty()
    });
    if release
        .message
        .values()
        .any(|text| text.chars().count() > MAX_MESSAGE)
    {
        return Err(AppError::Bad("Xabar juda uzun"));
    }
    let mut transaction = app.db.begin().await?;
    sqlx::query(
        "UPDATE app_versions SET latest = $2, minimum = $3, url = $4, message = $5
         WHERE platform = $1",
    )
    .bind(platform)
    .bind(release.latest)
    .bind(release.minimum)
    .bind(&release.url)
    .bind(&release.message)
    .execute(&mut *transaction)
    .await?;
    let details = json!({
        "platform": platform,
        "latest": release.latest,
        "minimum": release.minimum,
    });
    audit::record(
        &mut *transaction,
        &admin.login,
        Action::VersionChanged,
        details,
    )
    .await?;
    transaction.commit().await?;
    Ok(StatusCode::NO_CONTENT)
}
