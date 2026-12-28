//! Boshqotirmalar: Lichess'ning ochiq bazasidan (CC0) saralanganlari va kun
//! boshqotirmasi.

use std::{
    collections::{HashMap, HashSet},
    io::Read,
};

use anyhow::Context;
use axum::{
    Json,
    extract::{Path, Query, State},
    http::StatusCode,
};
use serde::{Deserialize, Serialize};
use serde_json::{Value, json};
use shakmaty::{CastlingMode, Chess, Position, fen::Fen, uci::UciMove};
use sqlx::{PgConnection, PgExecutor, PgPool, types::Json as Jsonb};

use crate::{
    App,
    audit::{self, Action},
    auth::Admin,
    error::{AppError, Result},
    lessons::Text,
    releases::{self, Kind},
};

/// Ilovadagi jufti: app/lib/puzzles/puzzle.dart
const FORMAT: i32 = 1;
const BUNDLED: &str = include_str!("../../app/assets/content/puzzles.json");
const MAX_TEXT: usize = 400;
const PAGE: i64 = 50;

/// Kun boshqotirmasi shuncha kun oldin ma'lum: ilova internetsiz ham topadi.
const DAYS_AHEAD: i32 = 14;

/// Ilovadagi mavzular, nomlari Lichess'niki.
const THEMES: [&str; 13] = [
    "mateIn1",
    "mateIn2",
    "mateIn3",
    "backRankMate",
    "hangingPiece",
    "fork",
    "pin",
    "skewer",
    "discoveredAttack",
    "deflection",
    "trappedPiece",
    "promotion",
    "sacrifice",
];

#[derive(Clone, PartialEq, Serialize, Deserialize, sqlx::FromRow)]
pub struct Puzzle {
    #[sqlx(rename = "slug")]
    id: String,
    fen: String,
    moves: String,
    rating: i32,
    themes: Vec<String>,
    #[sqlx(json(nullable))]
    #[serde(default, skip_serializing_if = "Option::is_none")]
    hint: Option<Text>,
    #[sqlx(json(nullable))]
    #[serde(default, skip_serializing_if = "Option::is_none")]
    why: Option<Text>,
}

const COLUMNS: &str = "slug, fen, moves, rating, themes, hint, why";

#[derive(Deserialize)]
struct Document {
    puzzles: Vec<Puzzle>,
}

/// Har boshqotirma o'z qatorida: repodagi nusxasining farqi o'qiladigan bo'ladi.
fn render(puzzles: &[Puzzle]) -> serde_json::Result<String> {
    let lines: Vec<_> = puzzles
        .iter()
        .map(serde_json::to_string)
        .collect::<Result<_, _>>()?;
    Ok(format!("{{\"puzzles\":[\n{}\n]}}\n", lines.join(",\n")))
}

/// Yurishlar qoidali va oxirgisi foydalanuvchiniki.
fn is_playable(fen: &str, moves: &str) -> bool {
    let position = fen
        .parse::<Fen>()
        .ok()
        .and_then(|fen| fen.into_position::<Chess>(CastlingMode::Standard).ok());
    let Some(mut position) = position else {
        return false;
    };
    let mut count = 0;
    for uci in moves.split(' ') {
        let next = uci
            .parse::<UciMove>()
            .ok()
            .and_then(|uci| uci.to_move(&position).ok());
        let Some(next) = next else { return false };
        position.play_unchecked(next);
        count += 1;
    }
    count >= 2 && count % 2 == 0
}

/// Borlari o'tkazib yuboriladi. Nechtasi qo'shilganini qaytaradi.
async fn insert(db: impl PgExecutor<'_>, puzzles: &[Puzzle]) -> sqlx::Result<u64> {
    let done = sqlx::query(
        "INSERT INTO puzzles (slug, fen, moves, rating, themes, hint, why)
         SELECT p ->> 'id', p ->> 'fen', p ->> 'moves', (p ->> 'rating')::INTEGER,
                ARRAY(SELECT jsonb_array_elements_text(p -> 'themes')), p -> 'hint', p -> 'why'
         FROM jsonb_array_elements($1) AS p
         ON CONFLICT (slug) DO NOTHING",
    )
    .bind(Jsonb(puzzles))
    .execute(db)
    .await?;
    Ok(done.rows_affected())
}

pub async fn seed(db: &PgPool) -> anyhow::Result<()> {
    let mut transaction = db.begin().await?;
    if releases::latest_body(&mut *transaction, Kind::Puzzles)
        .await?
        .is_some()
    {
        return Ok(());
    }
    let document: Document = serde_json::from_str(BUNDLED)?;
    insert(&mut *transaction, &document.puzzles).await?;
    let note = "Ilova ichidagi boshqotirmalar";
    releases::add(&mut transaction, Kind::Puzzles, FORMAT, BUNDLED, note).await?;
    transaction.commit().await?;
    Ok(())
}

// ---------- `server import-puzzles` ----------

/// https://database.lichess.org/#puzzles ustunlari.
#[derive(Deserialize)]
#[serde(rename_all = "PascalCase")]
struct Row {
    puzzle_id: String,
    #[serde(rename = "FEN")]
    fen: String,
    moves: String,
    rating: i32,
    rating_deviation: i32,
    popularity: i32,
    nb_plays: i32,
    themes: String,
}

/// Oson, o'rta, qiyin. Ilovadagi jufti: PuzzleLevel.
fn level(rating: i32) -> usize {
    match rating {
        ..1100 => 0,
        1100..1600 => 1,
        _ => 2,
    }
}

/// Ko'p yechilgan va yoqtirilganlarini oladi: har mavzuning har darajasida
/// [each] tadan bo'lguncha. Bazada borlari ham hisobga kiradi.
pub async fn import(db: &PgPool, file: impl Read, each: usize) -> anyhow::Result<()> {
    let mut rows: Vec<Row> = csv::Reader::from_reader(file)
        .into_deserialize()
        .filter(|row| {
            row.as_ref().map_or(true, |row: &Row| {
                (500..2300).contains(&row.rating)
                    && row.rating_deviation <= 80
                    && row.popularity >= 94
                    && row.nb_plays >= 1000
            })
        })
        .collect::<Result<_, _>>()
        .context("CSV o'qilmadi")?;
    rows.sort_by(|a, b| (b.nb_plays, &b.puzzle_id).cmp(&(a.nb_plays, &a.puzzle_id)));

    let mut counts = HashMap::<(String, usize), usize>::new();
    let mut known = HashSet::new();
    let old: Vec<(String, i32, Vec<String>)> =
        sqlx::query_as("SELECT slug, rating, themes FROM puzzles")
            .fetch_all(db)
            .await?;
    for (slug, rating, themes) in old {
        known.insert(slug);
        for theme in themes {
            *counts.entry((theme, level(rating))).or_default() += 1;
        }
    }
    let mut chosen = Vec::new();
    for row in rows {
        let themes: Vec<String> = row
            .themes
            .split(' ')
            .filter(|theme| THEMES.contains(theme))
            .map(Into::into)
            .collect();
        let level = level(row.rating);
        let wanted = themes.iter().any(|theme| {
            counts
                .get(&(theme.clone(), level))
                .is_none_or(|count| *count < each)
        });
        if !wanted || known.contains(&row.puzzle_id) || !is_playable(&row.fen, &row.moves) {
            continue;
        }
        for theme in &themes {
            *counts.entry((theme.clone(), level)).or_default() += 1;
        }
        chosen.push(Puzzle {
            id: row.puzzle_id,
            fen: row.fen,
            moves: row.moves,
            rating: row.rating,
            themes,
            hint: None,
            why: None,
        });
    }
    let added = insert(db, &chosen).await?;
    println!("Qo'shildi: {added}. Ilovaga paneldan chop etilgach chiqadi.");
    for theme in THEMES {
        let count = |level| counts.get(&(theme.to_owned(), level)).copied().unwrap_or(0);
        println!("{theme}: {} / {} / {}", count(0), count(1), count(2));
    }
    Ok(())
}

// ---------- Kun boshqotirmasi ----------

#[derive(Serialize, sqlx::FromRow)]
pub struct Day {
    /// "2026-12-28"
    day: String,
    #[sqlx(flatten)]
    puzzle: Puzzle,
}

/// Bo'sh kunlarga hali chiqmagan, hammasi chiqqan bo'lsa eng ko'p kutganini
/// qo'yadi. Juda oson, qiyin va bir yurishlilari tanlanmaydi.
async fn fill_days(db: &PgPool) -> sqlx::Result<()> {
    let empty: Vec<i32> = sqlx::query_scalar(
        "SELECT ahead FROM generate_series(-1, $1) AS ahead
         WHERE NOT EXISTS (SELECT FROM daily_puzzles WHERE day = CURRENT_DATE + ahead)
         ORDER BY ahead",
    )
    .bind(DAYS_AHEAD)
    .fetch_all(db)
    .await?;
    for ahead in empty {
        sqlx::query(
            "INSERT INTO daily_puzzles (day, puzzle_id)
             SELECT CURRENT_DATE + $1, p.id
             FROM puzzles p LEFT JOIN daily_puzzles d ON d.puzzle_id = p.id
             WHERE NOT p.hidden AND p.rating BETWEEN 900 AND 1600 AND p.moves LIKE '% % %'
             GROUP BY p.id
             ORDER BY MAX(d.day) NULLS FIRST, random()
             LIMIT 1
             ON CONFLICT (day) DO NOTHING",
        )
        .bind(ahead)
        .execute(db)
        .await?;
    }
    Ok(())
}

async fn load_days(db: &PgPool, from: i32) -> sqlx::Result<Vec<Day>> {
    fill_days(db).await?;
    sqlx::query_as(sqlx::AssertSqlSafe(format!(
        "SELECT day::TEXT AS day, {COLUMNS}
         FROM daily_puzzles JOIN puzzles ON puzzles.id = puzzle_id
         WHERE day >= CURRENT_DATE + $1 ORDER BY day"
    )))
    .bind(from)
    .fetch_all(db)
    .await
}

/// `GET /api/daily`: kechagidan boshlab, chunki kun dunyoda bir vaqtda
/// almashmaydi. Qaysi biri bugunligini ilova o'z soatidan biladi.
pub async fn daily(State(app): State<App>) -> Result<Json<Vec<Day>>> {
    let mut days = load_days(&app.db, -1).await?;
    days.truncate(DAYS_AHEAD as usize + 2);
    Ok(Json(days))
}

// ---------- Admin panel uchun ----------

#[derive(Deserialize)]
pub struct Filter {
    /// Lichess'dagi raqami.
    #[serde(default)]
    query: String,
    theme: Option<String>,
    min: Option<i32>,
    max: Option<i32>,
    #[serde(default)]
    page: i64,
}

#[derive(Serialize, sqlx::FromRow)]
struct Entry {
    hidden: bool,
    #[sqlx(flatten)]
    puzzle: Puzzle,
}

/// `GET /api/admin/puzzles?theme=fork&min=900&max=1200&page=0`, osonidan boshlab.
pub async fn list(State(app): State<App>, Query(filter): Query<Filter>) -> Result<Json<Value>> {
    const WHERE: &str = "WHERE ($1 = '' OR slug = $1)
           AND ($2::TEXT IS NULL OR $2 = ANY(themes))
           AND rating BETWEEN COALESCE($3, 0) AND COALESCE($4, 9999)";
    let puzzles: Vec<Entry> = sqlx::query_as(sqlx::AssertSqlSafe(format!(
        "SELECT hidden, {COLUMNS} FROM puzzles {WHERE}
         ORDER BY rating, id LIMIT {PAGE} OFFSET $5"
    )))
    .bind(filter.query.trim())
    .bind(&filter.theme)
    .bind(filter.min)
    .bind(filter.max)
    .bind(filter.page.clamp(0, 1_000_000) * PAGE)
    .fetch_all(&app.db)
    .await?;
    let total: i64 = sqlx::query_scalar(sqlx::AssertSqlSafe(format!(
        "SELECT COUNT(*) FROM puzzles {WHERE}"
    )))
    .bind(filter.query.trim())
    .bind(&filter.theme)
    .bind(filter.min)
    .bind(filter.max)
    .fetch_one(&app.db)
    .await?;
    Ok(Json(
        json!({ "puzzles": puzzles, "total": total, "page_size": PAGE }),
    ))
}

/// `GET /api/admin/puzzles/{slug}`
pub async fn get(State(app): State<App>, Path(slug): Path<String>) -> Result<Json<Value>> {
    let entry: Entry = sqlx::query_as(sqlx::AssertSqlSafe(format!(
        "SELECT hidden, {COLUMNS} FROM puzzles WHERE slug = $1"
    )))
    .bind(slug)
    .fetch_optional(&app.db)
    .await?
    .ok_or(AppError::NotFound)?;
    Ok(Json(json!(entry)))
}

#[derive(Deserialize)]
pub struct Save {
    hidden: bool,
    hint: Option<Text>,
    why: Option<Text>,
}

/// `PUT /api/admin/puzzles/{slug}`. Holati va yurishlari o'zgarmaydi.
pub async fn update(
    admin: Admin,
    State(app): State<App>,
    Path(slug): Path<String>,
    Json(save): Json<Save>,
) -> Result<StatusCode> {
    for text in [&save.hint, &save.why].into_iter().flatten() {
        if !text.is_complete(MAX_TEXT) {
            return Err(AppError::Bad("Matnni uchala tilda, 400 belgigacha yozing"));
        }
    }
    let mut transaction = app.db.begin().await?;
    let id: i64 = sqlx::query_scalar(
        "UPDATE puzzles SET hidden = $2, hint = $3, why = $4 WHERE slug = $1 RETURNING id",
    )
    .bind(&slug)
    .bind(save.hidden)
    .bind(save.hint.map(Jsonb))
    .bind(save.why.map(Jsonb))
    .fetch_optional(&mut *transaction)
    .await?
    .ok_or(AppError::NotFound)?;
    if save.hidden {
        // Kelgusi kunlarga boshqasi tanlanadi.
        sqlx::query("DELETE FROM daily_puzzles WHERE puzzle_id = $1 AND day > CURRENT_DATE")
            .bind(id)
            .execute(&mut *transaction)
            .await?;
    }
    record(
        &mut transaction,
        &admin,
        Action::PuzzleChanged,
        json!({ "title": slug }),
    )
    .await?;
    transaction.commit().await?;
    Ok(StatusCode::NO_CONTENT)
}

async fn record(
    db: &mut PgConnection,
    admin: &Admin,
    action: Action,
    details: Value,
) -> sqlx::Result<()> {
    audit::record(db, &admin.login, action, details).await
}

/// `GET /api/admin/daily`: bugundan boshlab.
pub async fn days(State(app): State<App>) -> Result<Json<Vec<Day>>> {
    Ok(Json(load_days(&app.db, 0).await?))
}

#[derive(Deserialize)]
pub struct SetDay {
    /// `None`: server o'zi boshqasini tanlaydi.
    puzzle: Option<String>,
}

/// `PUT /api/admin/daily/{day}`. Bugungisi almashmaydi: ko'pchilik uni
/// allaqachon ko'rgan. Ilova ertangisini ham bir kun oldin olgan bo'lishi
/// mumkin, lekin har ochilganda yangilab turadi.
pub async fn set_day(
    admin: Admin,
    State(app): State<App>,
    Path(day): Path<String>,
    Json(set): Json<SetDay>,
) -> Result<StatusCode> {
    let mut transaction = app.db.begin().await?;
    let allowed: Option<bool> = sqlx::query_scalar(
        "SELECT CASE WHEN pg_input_is_valid($1, 'date')
                THEN $1::DATE > CURRENT_DATE AND $1::DATE <= CURRENT_DATE + 365 END",
    )
    .bind(&day)
    .fetch_one(&mut *transaction)
    .await?;
    if allowed != Some(true) {
        return Err(AppError::Bad("Ertadan boshlab bir yilgacha kun tanlang"));
    }
    let title = match &set.puzzle {
        Some(slug) => {
            let done = sqlx::query(
                "INSERT INTO daily_puzzles (day, puzzle_id)
                 SELECT $1::DATE, id FROM puzzles WHERE slug = $2 AND NOT hidden
                 ON CONFLICT (day) DO UPDATE SET puzzle_id = excluded.puzzle_id",
            )
            .bind(&day)
            .bind(slug)
            .execute(&mut *transaction)
            .await?;
            if done.rows_affected() == 0 {
                return Err(AppError::Bad("Bunday boshqotirma yo'q yoki u yashirilgan"));
            }
            slug.as_str()
        }
        None => {
            sqlx::query("DELETE FROM daily_puzzles WHERE day = $1::DATE")
                .bind(&day)
                .execute(&mut *transaction)
                .await?;
            ""
        }
    };
    let details = json!({ "day": day, "title": title });
    record(&mut transaction, &admin, Action::DailyChanged, details).await?;
    transaction.commit().await?;
    Ok(StatusCode::NO_CONTENT)
}

async fn load_visible(db: impl PgExecutor<'_>) -> sqlx::Result<Vec<Puzzle>> {
    sqlx::query_as(sqlx::AssertSqlSafe(format!(
        "SELECT {COLUMNS} FROM puzzles WHERE NOT hidden ORDER BY rating, slug COLLATE \"C\""
    )))
    .fetch_all(db)
    .await
}

/// `GET /api/admin/puzzles/changes`: oxirgi nashrdan farqi.
pub async fn changes(State(app): State<App>) -> Result<Json<Value>> {
    let (version, body) = releases::latest_body(&app.db, Kind::Puzzles)
        .await?
        .ok_or(AppError::NotFound)?;
    let published = serde_json::from_str::<Document>(&body)?.puzzles;
    let draft = load_visible(&app.db).await?;
    let old: HashMap<_, _> = published
        .iter()
        .map(|puzzle| (&puzzle.id, puzzle))
        .collect();
    let added = draft.iter().filter(|p| !old.contains_key(&p.id)).count();
    let changed = draft
        .iter()
        .filter(|p| old.get(&p.id).is_some_and(|old| old != p))
        .count();
    let removed = published.len() + added - draft.len();
    Ok(Json(json!({
        "version": version,
        "count": published.len(),
        "added": added,
        "changed": changed,
        "removed": removed,
    })))
}

/// `POST /api/admin/puzzles/publish`
pub async fn publish(
    admin: Admin,
    State(app): State<App>,
    Json(publish): Json<releases::Publish>,
) -> Result<Json<Value>> {
    let note = releases::check_note(&publish.note)?;
    let mut transaction = app.db.begin().await?;
    let body = render(&load_visible(&mut *transaction).await?)?;
    let latest = releases::latest_body(&mut *transaction, Kind::Puzzles).await?;
    if latest.is_some_and(|(_, old)| old == body) {
        return Err(AppError::Bad("Oxirgi nashrdan farqi yo'q"));
    }
    let version = releases::add(&mut transaction, Kind::Puzzles, FORMAT, &body, note).await?;
    let details = json!({ "version": version, "title": note });
    record(&mut transaction, &admin, Action::PuzzlesPublished, details).await?;
    transaction.commit().await?;
    Ok(Json(json!({ "version": version })))
}

#[cfg(test)]
mod tests {
    use super::{BUNDLED, Document, THEMES, is_playable, render};

    #[test]
    fn ilovadagi_boshqotirmalar_togri() {
        let document: Document = serde_json::from_str(BUNDLED).unwrap();
        assert!(document.puzzles.len() > 1000);
        for puzzle in &document.puzzles {
            assert!(is_playable(&puzzle.fen, &puzzle.moves), "{}", puzzle.id);
            assert!(!puzzle.themes.is_empty());
            assert!(puzzle.themes.iter().all(|t| THEMES.contains(&t.as_str())));
        }
        // Bir xil bo'lmasa, panel boshidan "o'zgargan" deb turadi.
        assert!(render(&document.puzzles).unwrap() == BUNDLED);
    }
}
