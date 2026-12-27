//! Patzer2GM serveri: qurilmalar tokenini saqlaydi, admin yozgan postni
//! hammaga bildirishnoma qilib yuboradi.
//!
//! O'qishni shu fayldan boshlang, keyin: config -> devices -> posts -> push.

mod auth;
mod config;
mod devices;
mod error;
mod language;
mod posts;
mod push;
#[cfg(test)]
mod tests;

use std::{path::PathBuf, sync::Arc, time::SystemTime};

use anyhow::Context;
use axum::{
    Router,
    extract::DefaultBodyLimit,
    routing::{delete, get, post, put},
};
use sqlx::{
    SqlitePool,
    sqlite::{SqliteConnectOptions, SqlitePoolOptions},
};
use tokio::{net::TcpListener, sync::Semaphore};
use tower_http::{
    services::{ServeDir, ServeFile},
    trace::TraceLayer,
};

use crate::{config::Config, push::Push};

/// Har bir so'rovga kerak bo'ladigan umumiy narsalar.
///
/// axum har so'rov uchun buning nusxasini (`clone`) oladi. Bu arzon: ichidagilar
/// nusxalanmaydi, ularga yangi havola olinadi.
#[derive(Clone)]
pub struct App {
    pub db: SqlitePool,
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
        _ => anyhow::bail!("Noma'lum buyruq. Mavjudi: add-admin <login>"),
    }

    posts::finish_interrupted(&db).await?;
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

async fn open_database(config: &Config) -> anyhow::Result<SqlitePool> {
    let options = SqliteConnectOptions::new()
        .filename(config.data_dir.join("patzer2gm.db"))
        .create_if_missing(true)
        .foreign_keys(true);
    let db = SqlitePoolOptions::new().connect_with(options).await?;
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

    Router::new()
        // Ilova uchun, login so'ralmaydi.
        .route("/api/devices", put(devices::register))
        .route("/api/posts", get(posts::feed))
        // Admin panel uchun. Himoya funksiyalarning `Admin` parametrida.
        .route("/api/admin/login", post(auth::login))
        .route("/api/admin/logout", post(auth::logout))
        .route("/api/admin/me", get(auth::me))
        .route("/api/admin/stats", get(devices::stats))
        .route("/api/admin/posts", get(posts::list).post(posts::create))
        .route("/api/admin/posts/{id}", delete(posts::remove))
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
