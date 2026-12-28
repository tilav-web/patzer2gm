//! Ilovadagi xatoliklar. Bir xillari bitta guruhga tushadi.

use std::collections::HashMap;

use axum::{
    Json,
    extract::{Path, State},
    http::StatusCode,
};
use serde::{Deserialize, Serialize};
use serde_json::json;
use sha2::{Digest, Sha256};
use sqlx::types::Json as Jsonb;

use crate::{
    App,
    audit::{self, Action},
    auth::{Admin, hex},
    devices::Platform,
    error::{AppError, Result},
    telemetry::Install,
};

const MAX_REPORTS: i64 = 50;
/// Barmoq izi uchun stack'ning nechta qatori olinadi.
const FRAMES: usize = 3;

#[derive(Deserialize)]
pub struct Crash {
    install: Install,
    os: String,
    /// "RangeError", "StateError"
    kind: String,
    message: String,
    stack: String,
}

/// `POST /api/crashes`: statistikaga berilgan rozilik bilan.
pub async fn add(State(app): State<App>, Json(crash): Json<Crash>) -> Result<StatusCode> {
    let fits = |text: &str, max: usize| text.chars().count() <= max;
    if crash.kind.is_empty()
        || !fits(&crash.kind, 100)
        || !fits(&crash.os, 100)
        || !fits(&crash.message, 1000)
        || !fits(&crash.stack, 6000)
    {
        return Err(AppError::Bad("Xatolik matni noto'g'ri"));
    }
    let install = &crash.install;
    let first_line = crash.message.lines().next().unwrap_or_default();
    let title: String = format!("{}: {first_line}", crash.kind)
        .chars()
        .take(200)
        .collect();

    let mut transaction = app.db.begin().await?;
    install.save(&mut *transaction).await?;
    // Tuzatilgandan keyingi yig'ishda qaytgan bo'lsa, guruh yana ochiladi.
    let (group,): (i64,) = sqlx::query_as(
        "INSERT INTO crash_groups AS g (fingerprint, title, count) VALUES ($1, $2, 1)
         ON CONFLICT (fingerprint) DO UPDATE SET
           count = g.count + 1,
           last_at = now(),
           fixed = CASE WHEN $4 > COALESCE((g.fixed ->> $3)::INTEGER, -1) THEN NULL
                        ELSE g.fixed END
         RETURNING id",
    )
    .bind(fingerprint(&crash.kind, &crash.stack))
    .bind(title)
    .bind(install.platform)
    .bind(install.build)
    .fetch_one(&mut *transaction)
    .await?;
    sqlx::query(
        "INSERT INTO crash_reports (group_id, install_id, platform, build, os, message, stack)
         VALUES ($1, $2, $3, $4, $5, $6, $7)",
    )
    .bind(group)
    .bind(install.id())
    .bind(install.platform)
    .bind(install.build)
    .bind(&crash.os)
    .bind(&crash.message)
    .bind(&crash.stack)
    .execute(&mut *transaction)
    .await?;
    sqlx::query(
        "DELETE FROM crash_reports WHERE group_id = $1 AND id NOT IN
           (SELECT id FROM crash_reports WHERE group_id = $1 ORDER BY id DESC LIMIT $2)",
    )
    .bind(group)
    .bind(MAX_REPORTS)
    .execute(&mut *transaction)
    .await?;
    transaction.commit().await?;
    Ok(StatusCode::NO_CONTENT)
}

/// Xatolik turi va ilovaning o'z kodidagi birinchi qatorlar. Qator raqamlari
/// olib tashlanadi: ular har versiyada siljiydi. Xabar matni ham kirmaydi,
/// unda har safar boshqa qiymat bo'lishi mumkin.
fn fingerprint(kind: &str, stack: &str) -> String {
    // "#0      Foo.bar (package:patzer2gm/foo.dart:12:5)"
    let frames = || {
        stack
            .lines()
            .filter_map(|line| line.trim().strip_prefix('#'))
            .map(|line| line.trim_start_matches(|c: char| c.is_ascii_digit()).trim())
            .map(|line| line.split(".dart:").next().unwrap_or(line))
    };
    let own = |line: &&str| {
        ["package:patzer2gm/", "package:analysis_core/"]
            .iter()
            .any(|package| line.contains(package))
    };
    let mut chosen: Vec<_> = frames().filter(own).take(FRAMES).collect();
    if chosen.is_empty() {
        chosen = frames().take(FRAMES).collect();
    }
    hex(&Sha256::digest(format!("{kind}\n{}", chosen.join("\n"))))
}

// ---------- Admin panel uchun ----------

#[derive(Serialize, sqlx::FromRow)]
pub struct Group {
    id: i64,
    title: String,
    count: i32,
    /// Nechta odamda. Oxirgi 50 ta xabar bo'yicha.
    users: i64,
    platforms: Vec<Platform>,
    first_at: i64,
    last_at: i64,
    fixed: bool,
}

/// `GET /api/admin/crashes`: ochiqlari birinchi.
pub async fn list(State(app): State<App>) -> Result<Json<Vec<Group>>> {
    let groups = sqlx::query_as(
        "SELECT g.id, title, count, fixed IS NOT NULL AS fixed,
                COUNT(DISTINCT install_id) AS users,
                COALESCE(array_agg(DISTINCT platform) FILTER (WHERE platform IS NOT NULL), '{}')
                  AS platforms,
                FLOOR(EXTRACT(EPOCH FROM first_at))::BIGINT AS first_at,
                FLOOR(EXTRACT(EPOCH FROM last_at))::BIGINT AS last_at
         FROM crash_groups g LEFT JOIN crash_reports r ON group_id = g.id
         GROUP BY g.id ORDER BY fixed IS NOT NULL, g.last_at DESC LIMIT 200",
    )
    .fetch_all(&app.db)
    .await?;
    Ok(Json(groups))
}

#[derive(Serialize, sqlx::FromRow)]
pub struct Report {
    id: i64,
    platform: Platform,
    build: i32,
    os: String,
    message: String,
    stack: String,
    at: i64,
}

/// `GET /api/admin/crashes/{id}`: guruhning oxirgi xabarlari.
pub async fn reports(State(app): State<App>, Path(id): Path<i64>) -> Result<Json<Vec<Report>>> {
    let reports = sqlx::query_as(
        "SELECT id, platform, build, os, message, stack,
                FLOOR(EXTRACT(EPOCH FROM at))::BIGINT AS at
         FROM crash_reports WHERE group_id = $1 ORDER BY id DESC",
    )
    .bind(id)
    .fetch_all(&app.db)
    .await?;
    Ok(Json(reports))
}

#[derive(Deserialize)]
pub struct Mark {
    fixed: bool,
}

/// `PUT /api/admin/crashes/{id}`
pub async fn mark(
    admin: Admin,
    State(app): State<App>,
    Path(id): Path<i64>,
    Json(mark): Json<Mark>,
) -> Result<StatusCode> {
    let mut transaction = app.db.begin().await?;
    let builds: Vec<(String, i32)> =
        sqlx::query_as("SELECT platform, MAX(build) FROM installs GROUP BY platform")
            .fetch_all(&mut *transaction)
            .await?;
    let builds: HashMap<_, _> = builds.into_iter().collect();
    let title: Option<(String,)> =
        sqlx::query_as("UPDATE crash_groups SET fixed = $2 WHERE id = $1 RETURNING title")
            .bind(id)
            .bind(mark.fixed.then_some(Jsonb(builds)))
            .fetch_optional(&mut *transaction)
            .await?;
    let Some((title,)) = title else {
        return Err(AppError::NotFound);
    };
    let action = if mark.fixed {
        Action::CrashFixed
    } else {
        Action::CrashReopened
    };
    audit::record(
        &mut *transaction,
        &admin.login,
        action,
        json!({ "title": title }),
    )
    .await?;
    transaction.commit().await?;
    Ok(StatusCode::NO_CONTENT)
}

#[cfg(test)]
mod tests {
    use super::fingerprint;

    #[test]
    fn bir_xil_xatolik_bitta_guruhga_tushadi() {
        let stack = |line: u32, name: &str| {
            format!(
                "#0      List.[] (dart:core-patch/array.dart:{line})\n\
                 #1      {name} (package:patzer2gm/board.dart:{line}:7)\n\
                 <asynchronous suspension>"
            )
        };
        let first = fingerprint("RangeError", &stack(10, "Board.move"));
        assert_eq!(first, fingerprint("RangeError", &stack(99, "Board.move")));
        assert_ne!(first, fingerprint("RangeError", &stack(10, "Board.undo")));
        assert_ne!(first, fingerprint("StateError", &stack(10, "Board.move")));
    }
}
