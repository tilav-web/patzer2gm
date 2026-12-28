//! Darslar: debyutlar, endshpillar va o'yin boshi qoidalari.
//!
//! Qoralama chala bo'lishi mumkin, lekin yurishlari doim qoidali. Chop
//! etilganda hamma yozuv uch tilda to'liq bo'lishi shart: ilova darsni
//! tekshirmasdan ko'rsatmaydi.

use std::collections::HashMap;

use axum::{
    Json,
    extract::{Path, State},
    http::StatusCode,
};
use serde::{Deserialize, Serialize};
use serde_json::{Value, json};
use shakmaty::{CastlingMode, Chess, Color, Position, Square, fen::Fen, san::SanPlus};
use sqlx::{PgPool, types::Json as Jsonb};

use crate::{
    App,
    audit::{self, Action},
    auth::Admin,
    error::{AppError, Result},
    releases::{self, Kind},
};

/// Tuzilish ilova o'qiy olmaydigan darajada o'zgarsa, oshiriladi. Ilovadagi
/// jufti: app/lib/remote/lesson_store.dart
const FORMAT: i32 = 1;
/// Ilovaning ichidagi nusxa: baza bo'sh bo'lsa, shundan to'ldiriladi.
const BUNDLED: &str = include_str!("../../app/assets/content/lessons.json");

const MAX_NAME: usize = 60;
const MAX_TEXT: usize = 600;
const MAX_MOVES: usize = 60;
const MAX_ARROWS: usize = 8;

/// Chop etiladigan hujjat.
#[derive(Serialize, Deserialize)]
struct Document {
    lessons: Vec<Lesson>,
}

/// Uch tildagi matn.
#[derive(Clone, Default, PartialEq, Serialize, Deserialize)]
pub struct Text {
    uz: String,
    ru: String,
    en: String,
}

impl Text {
    /// Uchala tilda ham yozilgan va uzun emas.
    pub fn is_complete(&self, max: usize) -> bool {
        [&self.uz, &self.ru, &self.en]
            .iter()
            .all(|text| !text.trim().is_empty() && text.chars().count() <= max)
    }
}

#[derive(Clone, PartialEq, Serialize, Deserialize)]
#[serde(tag = "kind", rename_all = "lowercase")]
pub enum Lesson {
    Opening(Opening),
    Endgame(Endgame),
    Rule(Rule),
}

#[derive(Clone, PartialEq, Serialize, Deserialize)]
pub struct Opening {
    id: String,
    side: Side,
    name: Text,
    why: Text,
    plan: Text,
    careful: Text,
    moves: Vec<Step>,
}

/// Foydalanuvchi navbat kimda bo'lsa, o'sha tomonda.
#[derive(Clone, PartialEq, Serialize, Deserialize)]
pub struct Endgame {
    id: String,
    goal: Goal,
    fen: String,
    name: Text,
    why: Text,
    careful: Text,
    moves: Vec<Step>,
}

#[derive(Clone, PartialEq, Serialize, Deserialize)]
pub struct Rule {
    id: String,
    fen: String,
    arrows: Vec<String>,
    name: Text,
    text: Text,
}

#[derive(Clone, PartialEq, Serialize, Deserialize)]
pub struct Step {
    san: String,
    /// Yurishdan keyin ko'rsatiladigan chiziqlar: "e4d5".
    arrows: Vec<String>,
    /// Endshpilda raqib yurishiga izoh yozilmaydi, uni ilovaning o'zi aytadi.
    text: Option<Text>,
}

#[derive(Clone, Copy, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum Side {
    White,
    Black,
}

#[derive(Clone, Copy, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum Goal {
    Mate,
    Win,
    Draw,
}

impl Lesson {
    fn id(&self) -> &str {
        match self {
            Self::Opening(lesson) => &lesson.id,
            Self::Endgame(lesson) => &lesson.id,
            Self::Rule(rule) => &rule.id,
        }
    }

    fn name(&self) -> &Text {
        match self {
            Self::Opening(lesson) => &lesson.name,
            Self::Endgame(lesson) => &lesson.name,
            Self::Rule(rule) => &rule.name,
        }
    }

    /// Yurishlarni tekshiradi va yozilishini bir xil qiladi. Qaytgan ro'yxat:
    /// chop etish uchun nimasi yetishmaydi. Umuman yaroqsiz bo'lsa, xato.
    fn check(&mut self) -> Result<Vec<String>, String> {
        let id = self.id();
        // Shu nom statistikaga ham boradi: telemetry.rs.
        let valid = (2..=40).contains(&id.len())
            && id.starts_with(|c: char| c.is_ascii_lowercase())
            && id.bytes().all(|b| b.is_ascii_alphanumeric());
        if !valid {
            return Err("Kalit 2-40 ta lotin harfi yoki raqam, kichik harfdan boshlansin".into());
        }
        let mut missing = Missing::default();
        missing.text("Nomi", self.name(), MAX_NAME)?;
        match self {
            Self::Opening(lesson) => {
                missing.text("Nega shunday boshlanadi", &lesson.why, MAX_TEXT)?;
                missing.text("Keyingi reja", &lesson.plan, MAX_TEXT)?;
                missing.text("Ko'p uchraydigan xato", &lesson.careful, MAX_TEXT)?;
                missing.moves(Chess::default(), &mut lesson.moves, |_| true)?;
            }
            Self::Endgame(lesson) => {
                missing.text("Asosiy g'oya", &lesson.why, MAX_TEXT)?;
                missing.text("Ko'p uchraydigan xato", &lesson.careful, MAX_TEXT)?;
                let start = parse_fen(&lesson.fen)?;
                let own = start.turn();
                let last = missing.moves(start, &mut lesson.moves, |side| side == own)?;
                if lesson.goal == Goal::Mate && !last.is_checkmate() {
                    missing.0.push("Namuna yo'l mat bilan tugamagan".into());
                }
            }
            Self::Rule(rule) => {
                missing.text("Matni", &rule.text, MAX_TEXT)?;
                parse_fen(&rule.fen)?;
                parse_arrows(&rule.arrows)?;
            }
        }
        Ok(missing.0)
    }
}

/// Chop etishga nima yetishmayotgani.
#[derive(Default)]
struct Missing(Vec<String>);

impl Missing {
    fn text(&mut self, field: &str, text: &Text, max: usize) -> Result<(), String> {
        for (language, text) in [
            ("o'zbekcha", &text.uz),
            ("ruscha", &text.ru),
            ("inglizcha", &text.en),
        ] {
            if text.chars().count() > max {
                return Err(format!("{field}, {language}: {max} belgidan oshmasin"));
            }
            if text.trim().is_empty() {
                self.0.push(format!("{field}: {language} matni yo'q"));
            }
        }
        Ok(())
    }

    /// [explained]: shu tomonning yurishi izohlanadimi. Oxirgi holatni qaytaradi.
    fn moves(
        &mut self,
        mut position: Chess,
        steps: &mut [Step],
        explained: impl Fn(Color) -> bool,
    ) -> Result<Chess, String> {
        if steps.is_empty() {
            self.0.push("Yurishlar yo'q".into());
        }
        if steps.len() > MAX_MOVES {
            return Err(format!("Yurishlar {MAX_MOVES} tadan oshmasin"));
        }
        for step in steps {
            let title = format!(
                "{}{} {}",
                position.fullmoves(),
                if position.turn().is_white() {
                    "."
                } else {
                    "..."
                },
                step.san
            );
            if explained(position.turn()) {
                let text = step.text.get_or_insert_default();
                self.text(&title, text, MAX_TEXT)?;
            } else {
                step.text = None;
            }
            let action = step
                .san
                .parse::<SanPlus>()
                .ok()
                .and_then(|san| san.san.to_move(&position).ok())
                .ok_or_else(|| format!("{title}: bunday yurib bo'lmaydi"))?;
            step.san = SanPlus::from_move_and_play_unchecked(&mut position, action).to_string();
            for from in parse_arrows(&step.arrows)? {
                if position.board().piece_at(from).is_none() {
                    return Err(format!("{title}: chiziq bo'sh {from} katakdan boshlangan"));
                }
            }
        }
        Ok(position)
    }
}

fn parse_fen(fen: &str) -> Result<Chess, String> {
    fen.parse::<Fen>()
        .ok()
        .and_then(|fen| fen.into_position(CastlingMode::Standard).ok())
        .ok_or_else(|| "Boshlang'ich holat (FEN) noto'g'ri".into())
}

/// Chiziqlar boshlangan kataklar.
fn parse_arrows(arrows: &[String]) -> Result<Vec<Square>, String> {
    if arrows.len() > MAX_ARROWS {
        return Err(format!(
            "Bitta holatda chiziqlar {MAX_ARROWS} tadan oshmasin"
        ));
    }
    arrows
        .iter()
        .map(|arrow| {
            let from: Square = arrow.get(..2)?.parse().ok()?;
            let to: Square = arrow.get(2..)?.parse().ok()?;
            (from != to).then_some(from)
        })
        .collect::<Option<_>>()
        .ok_or_else(|| "Chiziq noto'g'ri".into())
}

/// Birinchi ishga tushishda ilovadagi darslar qoralamaga ham, birinchi nashrga
/// ham yoziladi. Nashr matni ilovadagi faylning o'zi: ilova uni qayta yuklamaydi.
pub async fn seed(db: &PgPool) -> anyhow::Result<()> {
    let mut transaction = db.begin().await?;
    if releases::latest_body(&mut *transaction, Kind::Lessons)
        .await?
        .is_some()
    {
        return Ok(());
    }
    let document: Document = serde_json::from_str(BUNDLED)?;
    for (position, lesson) in document.lessons.iter().enumerate() {
        sqlx::query("INSERT INTO lessons (slug, position, body) VALUES ($1, $2, $3)")
            .bind(lesson.id())
            .bind(position as i32)
            .bind(Jsonb(lesson))
            .execute(&mut *transaction)
            .await?;
    }
    let note = "Ilova ichidagi darslar";
    releases::add(&mut transaction, Kind::Lessons, FORMAT, BUNDLED, note).await?;
    transaction.commit().await?;
    Ok(())
}

// ---------- Admin panel uchun ----------

#[derive(sqlx::FromRow)]
struct Draft {
    id: i64,
    hidden: bool,
    body: Jsonb<Lesson>,
}

async fn load_drafts(db: &PgPool) -> sqlx::Result<Vec<Draft>> {
    sqlx::query_as("SELECT id, hidden, body FROM lessons ORDER BY position, id")
        .fetch_all(db)
        .await
}

/// Oxirgi nashrdan farqi.
#[derive(Serialize)]
#[serde(rename_all = "lowercase")]
enum Difference {
    Same,
    New,
    Changed,
    /// Nashrda bor, keyingisida bo'lmaydi.
    Removed,
}

#[derive(Serialize)]
struct Entry {
    id: i64,
    hidden: bool,
    state: Difference,
    missing: Vec<String>,
    lesson: Lesson,
}

#[derive(Serialize)]
pub struct Overview {
    /// Oxirgi nashr raqami.
    version: i32,
    lessons: Vec<Entry>,
    /// Nashrda bor, qoralamadan o'chirilgan darslar nomi.
    removed: Vec<String>,
    reordered: bool,
}

/// `GET /api/admin/lessons`
pub async fn list(State(app): State<App>) -> Result<Json<Overview>> {
    let drafts = load_drafts(&app.db).await?;
    let (version, body) = releases::latest_body(&app.db, Kind::Lessons)
        .await?
        .ok_or(AppError::NotFound)?;
    let published = serde_json::from_str::<Document>(&body)?.lessons;
    let by_id: HashMap<_, _> = published
        .iter()
        .map(|lesson| (lesson.id(), lesson))
        .collect();

    let order: Vec<_> = drafts
        .iter()
        .map(|draft| draft.body.id())
        .filter(|id| by_id.contains_key(id))
        .collect();
    let reordered = published
        .iter()
        .map(Lesson::id)
        .filter(|id| order.contains(id))
        .ne(order.iter().copied());
    let removed = published
        .iter()
        .filter(|lesson| !order.contains(&lesson.id()))
        .map(|lesson| lesson.name().uz.clone())
        .collect();
    let lessons = drafts
        .iter()
        .map(|draft| {
            let mut lesson = draft.body.0.clone();
            let state = match (by_id.get(lesson.id()), draft.hidden) {
                (None, true) => Difference::Same,
                (None, false) => Difference::New,
                (Some(_), true) => Difference::Removed,
                (Some(old), false) if **old == lesson => Difference::Same,
                (Some(_), false) => Difference::Changed,
            };
            Entry {
                id: draft.id,
                hidden: draft.hidden,
                state,
                missing: lesson.check().unwrap_or_else(|error| vec![error]),
                lesson,
            }
        })
        .collect();
    Ok(Json(Overview {
        version,
        lessons,
        removed,
        reordered,
    }))
}

#[derive(Deserialize)]
pub struct Save {
    hidden: bool,
    lesson: Lesson,
}

/// `POST /api/admin/lessons`
pub async fn create(
    admin: Admin,
    State(app): State<App>,
    Json(mut save): Json<Save>,
) -> Result<(StatusCode, Json<Value>)> {
    save.lesson.check().map_err(AppError::Invalid)?;
    let mut transaction = app.db.begin().await?;
    let id: i64 = sqlx::query_scalar(
        "INSERT INTO lessons (slug, position, hidden, body)
         SELECT $1, COALESCE(MAX(position), 0) + 1, $2, $3 FROM lessons RETURNING id",
    )
    .bind(save.lesson.id())
    .bind(save.hidden)
    .bind(Jsonb(&save.lesson))
    .fetch_one(&mut *transaction)
    .await
    .map_err(|error| match error.as_database_error() {
        Some(found) if found.is_unique_violation() => AppError::Bad("Bunday kalitli dars bor"),
        _ => error.into(),
    })?;
    record(
        &mut transaction,
        &admin,
        Action::LessonCreated,
        &save.lesson,
    )
    .await?;
    transaction.commit().await?;
    Ok((StatusCode::CREATED, Json(json!({ "id": id }))))
}

/// `PUT /api/admin/lessons/{id}`
pub async fn update(
    admin: Admin,
    State(app): State<App>,
    Path(id): Path<i64>,
    Json(mut save): Json<Save>,
) -> Result<StatusCode> {
    save.lesson.check().map_err(AppError::Invalid)?;
    let mut transaction = app.db.begin().await?;
    // Kaliti va turi o'zgarmaydi: ilova darsni shundan taniydi.
    let changed = sqlx::query(
        "UPDATE lessons SET hidden = $3, body = $4
         WHERE id = $1 AND slug = $2 AND body ->> 'kind' = $4 ->> 'kind'",
    )
    .bind(id)
    .bind(save.lesson.id())
    .bind(save.hidden)
    .bind(Jsonb(&save.lesson))
    .execute(&mut *transaction)
    .await?;
    if changed.rows_affected() == 0 {
        return Err(AppError::NotFound);
    }
    record(
        &mut transaction,
        &admin,
        Action::LessonChanged,
        &save.lesson,
    )
    .await?;
    transaction.commit().await?;
    Ok(StatusCode::NO_CONTENT)
}

/// `DELETE /api/admin/lessons/{id}`
pub async fn remove(
    admin: Admin,
    State(app): State<App>,
    Path(id): Path<i64>,
) -> Result<StatusCode> {
    let mut transaction = app.db.begin().await?;
    let body: Jsonb<Lesson> =
        sqlx::query_scalar("DELETE FROM lessons WHERE id = $1 RETURNING body")
            .bind(id)
            .fetch_optional(&mut *transaction)
            .await?
            .ok_or(AppError::NotFound)?;
    record(&mut transaction, &admin, Action::LessonDeleted, &body).await?;
    transaction.commit().await?;
    Ok(StatusCode::NO_CONTENT)
}

async fn record(
    db: &mut sqlx::PgConnection,
    admin: &Admin,
    action: Action,
    lesson: &Lesson,
) -> sqlx::Result<()> {
    let title = Some(&lesson.name().uz)
        .filter(|name| !name.trim().is_empty())
        .map_or(lesson.id(), String::as_str);
    audit::record(db, &admin.login, action, json!({ "title": title })).await
}

/// `PUT /api/admin/lessons/order`: hamma darslarning id'si, yangi tartibda.
pub async fn reorder(State(app): State<App>, Json(ids): Json<Vec<i64>>) -> Result<StatusCode> {
    sqlx::query(
        "UPDATE lessons SET position = place
         FROM unnest($1::BIGINT[]) WITH ORDINALITY AS wanted (id, place)
         WHERE lessons.id = wanted.id",
    )
    .bind(ids)
    .execute(&app.db)
    .await?;
    Ok(StatusCode::NO_CONTENT)
}

/// `POST /api/admin/lessons/publish`
pub async fn publish(
    admin: Admin,
    State(app): State<App>,
    Json(publish): Json<releases::Publish>,
) -> Result<Json<Value>> {
    let note = releases::check_note(&publish.note)?;
    let mut lessons = Vec::new();
    for draft in load_drafts(&app.db).await? {
        let mut lesson = draft.body.0;
        if draft.hidden {
            continue;
        }
        let missing = lesson.check().map_err(AppError::Invalid)?;
        if let Some(problem) = missing.first() {
            let name = &lesson.name().uz;
            let name = if name.is_empty() { lesson.id() } else { name };
            return Err(AppError::Invalid(format!("«{name}» chala. {problem}")));
        }
        lessons.push(lesson);
    }
    let mut transaction = app.db.begin().await?;
    let (_, old) = releases::latest_body(&mut *transaction, Kind::Lessons)
        .await?
        .ok_or(AppError::NotFound)?;
    if serde_json::from_str::<Document>(&old)?.lessons == lessons {
        return Err(AppError::Bad("Oxirgi nashrdan farqi yo'q"));
    }
    let body = serde_json::to_string(&Document { lessons })?;
    let version = releases::add(&mut transaction, Kind::Lessons, FORMAT, &body, note).await?;
    audit::record(
        &mut *transaction,
        &admin.login,
        Action::LessonsPublished,
        json!({ "version": version, "title": note }),
    )
    .await?;
    transaction.commit().await?;
    Ok(Json(json!({ "version": version })))
}

#[cfg(test)]
mod tests {
    use super::{BUNDLED, Document, Lesson, Step};

    #[test]
    fn ilovadagi_darslar_toliq_va_togri() {
        let document: Document = serde_json::from_str(BUNDLED).unwrap();
        assert!(document.lessons.len() >= 29);
        for lesson in document.lessons {
            let mut checked = lesson.clone();
            assert_eq!(checked.check(), Ok(vec![]), "{}", lesson.id());
            assert!(checked == lesson, "{} yozilishi boshqacha", lesson.id());
        }
    }

    #[test]
    fn notogri_dars_rad_etiladi() {
        let document: Document = serde_json::from_str(BUNDLED).unwrap();
        let find = |id: &str| {
            let found = document.lessons.iter().find(|lesson| lesson.id() == id);
            found.unwrap().clone()
        };
        let mut ladder = find("ladder");
        let Lesson::Endgame(endgame) = &mut ladder else {
            unreachable!()
        };
        endgame.moves.pop();
        let missing = ladder.check().unwrap();
        assert_eq!(missing, ["Namuna yo'l mat bilan tugamagan"]);

        let mut italian = find("italian");
        let mut add = |san: &str, arrow: &str| {
            let Lesson::Opening(opening) = &mut italian else {
                unreachable!()
            };
            opening.moves.truncate(1);
            opening.moves.push(Step {
                san: san.into(),
                arrows: vec![arrow.into()],
                text: None,
            });
            italian.check()
        };
        assert_eq!(add("e5", "e5d4").unwrap().len(), 3);
        assert!(add("e4", "e5d4").unwrap_err().contains("bunday yurib"));
        assert!(add("e5", "e3d4").unwrap_err().contains("bo'sh e3"));
        assert!(add("e5", "e9d4").is_err());
        assert!(add("e5", "ʼe5d4").is_err());
    }
}
