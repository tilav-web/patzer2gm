//! Patzer2GM serveri: qurilmalar tokenini saqlaydi, admin yozgan postni
//! hammaga bildirishnoma qilib yuboradi, ilovadan statistika, xatolik va fikrlarni
//! qabul qiladi, darslarni ilovaga chop etadi.
//!
//! O'qishni shu fayldan boshlang, keyin: config -> devices -> posts -> push.

mod app_config;
mod audit;
mod auth;
mod config;
mod crashes;
mod devices;
mod error;
mod feedback;
mod language;
mod lessons;
mod media;
mod posts;
mod push;
mod puzzles;
mod releases;
mod telemetry;
#[cfg(test)]
mod tests;

use std::{path::PathBuf, sync::Arc, time::SystemTime};

use anyhow::Context;
use axum::{
    Router,
    extract::DefaultBodyLimit,
    middleware::from_extractor_with_state,
    routing::{delete, get, post, put},
};
use sqlx::PgPool;
use tokio::{net::TcpListener, sync::Semaphore};
use tower_http::{
    services::{ServeDir, ServeFile},
    trace::TraceLayer,
};

use crate::{auth::Admin, config::Config, push::Push};

/// Har bir so'rovga kerak bo'ladigan umumiy narsalar.
///
/// axum har so'rov uchun buning nusxasini (`clone`) oladi. Bu arzon: ichidagilar
/// nusxalanmaydi, ularga yangi havola olinadi.
#[derive(Clone)]
pub struct App {
    pub db: PgPool,
    pub push: Arc<Push>,
    pub images: PathBuf,
    pub public_url: String,
    /// Bir vaqtda bitta parol tekshiriladi, `auth.rs` ga qarang.
    pub login_gate: Arc<Semaphore>,
}

#[tokio::main]
async fn main() -> anyhow::Result<()> {
    // `.env` fayli bo'lmasa ham mayli: sozlamalar muhitdan olinadi.
    dotenvy::dotenv().ok();
    tracing_subscriber::fmt().init();

    let config = Config::from_env()?;
    std::fs::create_dir_all(config.images())?;
    let db = open_database(&config).await?;

    // `server add-admin <login>`: server ishga tushmaydi, faqat admin qo'shiladi.
    let args: Vec<String> = std::env::args().skip(1).collect();
    match args.iter().map(String::as_str).collect::<Vec<_>>()[..] {
        [] => {}
        ["add-admin", login] => return auth::add_admin_from_terminal(&db, login).await,
        // Fayl o'rniga `-`: standart kirishdan o'qiydi.
        ["import-puzzles", file, each] => {
            puzzles::seed(&db).await?;
            let each = each.parse().context("Oxirgisi: har mavzudan nechtadan")?;
            return match file {
                "-" => puzzles::import(&db, std::io::stdin().lock(), each).await,
                _ => puzzles::import(&db, std::fs::File::open(file)?, each).await,
            };
        }
        _ => anyhow::bail!(
            "Noma'lum buyruq. Mavjudi: add-admin <login>, import-puzzles <fayl.csv> <nechtadan>"
        ),
    }

    posts::finish_interrupted(&db).await?;
    lessons::seed(&db).await?;
    puzzles::seed(&db).await?;
    tokio::spawn(telemetry::keep_clean(db.clone()));
    let app = App {
        db,
        push: Arc::new(Push::new(&config)?),
        images: config.images(),
        public_url: config.public_url.clone(),
        login_gate: Arc::new(Semaphore::new(1)),
    };

    let listener = TcpListener::bind(&config.listen)
        .await
        .with_context(|| format!("{} band yoki noto'g'ri", config.listen))?;
    tracing::info!("Server ishlayapti: http://{}", config.listen);
    axum::serve(listener, router(app, &config.admin_dir))
        .with_graceful_shutdown(async {
            tokio::signal::ctrl_c().await.ok();
        })
        .await?;
    Ok(())
}

async fn open_database(config: &Config) -> anyhow::Result<PgPool> {
    let db = PgPool::connect(&config.database_url)
        .await
        .context("Bazaga ulanib bo'lmadi, DATABASE_URL ni tekshiring")?;
    // `migrations/` dagi hali bajarilmagan fayllarni bajaradi.
    sqlx::migrate!().run(&db).await?;
    Ok(db)
}

/// Qaysi manzilga qaysi funksiya javob beradi.
fn router(app: App, admin_dir: &std::path::Path) -> Router {
    let images = ServeDir::new(&app.images);
    // React panelining tayyor fayllari. Noma'lum manzilda ham index.html
    // qaytadi: sahifalarni brauzerdagi kodning o'zi almashtiradi.
    let admin = ServeDir::new(admin_dir).fallback(ServeFile::new(admin_dir.join("index.html")));

    // Admin panel uchun. Pastdagi `route_layer` kirmagan odamni bularning
    // birortasiga ham o'tkazmaydi.
    let panel = Router::new()
        .route("/logout", post(auth::logout))
        .route("/me", get(auth::me))
        .route("/password", put(auth::change_password))
        .route("/sessions", get(auth::sessions))
        .route("/sessions/{id}", delete(auth::close_session))
        .route("/stats", get(devices::stats))
        .route("/posts", get(posts::list).post(posts::create))
        .route("/posts/{id}", delete(posts::remove))
        .route("/media", get(media::list).post(media::upload))
        .route("/media/{id}", delete(media::remove))
        .route("/audit", get(audit::list))
        .route("/config", get(app_config::list))
        .route("/features/{key}/{platform}", put(app_config::set_feature))
        .route("/versions/{platform}", put(app_config::set_version))
        .route("/statistics", get(telemetry::statistics))
        .route("/crashes", get(crashes::list))
        .route("/crashes/{id}", get(crashes::reports).put(crashes::mark))
        .route("/feedback", get(feedback::list))
        .route(
            "/feedback/{id}",
            put(feedback::mark).delete(feedback::remove),
        )
        .route("/lessons", get(lessons::list).post(lessons::create))
        .route("/lessons/order", put(lessons::reorder))
        .route("/lessons/publish", post(lessons::publish))
        .route(
            "/lessons/{id}",
            put(lessons::update).delete(lessons::remove),
        )
        .route("/puzzles", get(puzzles::list))
        .route("/puzzles/changes", get(puzzles::changes))
        .route("/puzzles/publish", post(puzzles::publish))
        .route("/puzzles/{slug}", get(puzzles::get).put(puzzles::update))
        .route("/daily", get(puzzles::days))
        .route("/daily/{day}", put(puzzles::set_day))
        .route("/releases/{kind}", get(releases::list))
        .route(
            "/releases/{kind}/{version}/restore",
            post(releases::restore),
        )
        .route_layer(from_extractor_with_state::<Admin, App>(app.clone()));

    Router::new()
        // Ilova uchun, login so'ralmaydi.
        .route("/api/devices", put(devices::register))
        .route("/api/posts", get(posts::feed))
        .route("/api/config", get(app_config::get))
        .route("/api/content/{kind}/{version}", get(releases::get))
        .route("/api/daily", get(puzzles::daily))
        .route("/api/events", post(telemetry::add))
        .route("/api/installs/{id}", delete(telemetry::forget))
        .route("/api/crashes", post(crashes::add))
        .route("/api/feedback", post(feedback::add))
        .route("/api/admin/login", post(auth::login))
        .nest("/api/admin", panel)
        .layer(DefaultBodyLimit::max(2 * 1024 * 1024))
        .nest_service("/images", images)
        .fallback_service(admin)
        .layer(TraceLayer::new_for_http())
        .with_state(app)
}

/// 1970-yildan beri o'tgan soniyalar.
pub fn now() -> i64 {
    SystemTime::now()
        .duration_since(SystemTime::UNIX_EPOCH)
        .expect("soat 1970-yildan oldinda")
        .as_secs() as i64
}
