//! Bildirishnoma yuborish.
//!
//! Telefonga to'g'ridan-to'g'ri yozib bo'lmaydi: Android uchun Google'ning
//! (`fcm.rs`), iPhone uchun Apple'ning (`apns.rs`) serveriga so'rov yuboramiz,
//! telefonga ular yetkazadi. Windows ilovasi yangi postni o'zi so'rab turadi.

mod apns;
mod fcm;

use std::{sync::Arc, time::Duration};

use reqwest::StatusCode;
use tokio::{sync::Semaphore, task::JoinSet};

pub use self::{apns::Apns, fcm::Fcm};
use crate::{
    App,
    config::Config,
    devices::{Device, Platform},
    posts::{PostTexts, text_for},
};

/// Bir vaqtda ochiq turadigan so'rovlar.
const PARALLEL: usize = 100;
/// Google ham, Apple ham butun xabarni 4 KB bilan cheklaydi. Uzun postning
/// boshi ko'rinadi, to'lig'i ilovada.
const MAX_BODY: usize = 500;
const ATTEMPTS: u32 = 3;
const TIMEOUT: Duration = Duration::from_secs(20);

pub struct Push {
    pub fcm: Option<Fcm>,
    pub apns: Option<Apns>,
}

/// Bitta qurilmaga yuboriladigan xabar.
pub struct Note<'a> {
    pub post_id: i64,
    pub title: &'a str,
    pub body: String,
    pub image: Option<&'a str>,
}

#[derive(Debug, PartialEq)]
pub enum Outcome {
    Delivered,
    /// Ilova o'chirilgan: token endi kerak emas.
    Gone,
    /// Vaqtinchalik nosozlik, yana urinish mumkin.
    Retry,
    Failed,
}

impl Push {
    pub fn new(config: &Config) -> anyhow::Result<Self> {
        let http = reqwest::Client::builder().timeout(TIMEOUT).build()?;
        Ok(Self {
            fcm: match &config.fcm {
                Some(fcm) => Some(Fcm::new(http.clone(), fcm)?),
                None => None,
            },
            apns: match &config.apns {
                Some(apns) => Some(Apns::new(http, apns)?),
                None => None,
            },
        })
    }

    async fn send(&self, device: &Device, note: &Note<'_>) -> Outcome {
        for attempt in 0..ATTEMPTS {
            let result = match device.platform {
                Platform::Android => match &self.fcm {
                    Some(fcm) => fcm.send(&device.token, note).await,
                    None => return Outcome::Failed,
                },
                Platform::Ios => match &self.apns {
                    Some(apns) => apns.send(&device.token, note).await,
                    None => return Outcome::Failed,
                },
                Platform::Windows => return Outcome::Failed,
            };
            match result {
                Ok(Outcome::Retry) => {}
                Ok(outcome) => return outcome,
                Err(error) => tracing::warn!("Yuborishda xato: {error:#}"),
            }
            // 1, 2, 4 soniya.
            tokio::time::sleep(Duration::from_secs(1 << attempt)).await;
        }
        Outcome::Failed
    }
}

/// Postni hamma telefonga yuboradi va natijasini bazaga yozadi.
pub async fn broadcast(
    app: &App,
    post_id: i64,
    texts: &PostTexts,
    image: Option<&str>,
) -> anyhow::Result<()> {
    let devices: Vec<Device> = sqlx::query_as(
        "SELECT token, platform, language FROM devices WHERE platform IN ('ios', 'android')",
    )
    .fetch_all(&app.db)
    .await?;

    let gate = Arc::new(Semaphore::new(PARALLEL));
    let mut tasks = JoinSet::new();
    for device in devices {
        let Some(text) = text_for(texts, device.language).cloned() else {
            continue;
        };
        let push = app.push.clone();
        let image = image.map(str::to_owned);
        // Joy bo'shaguncha shu yerda kutiladi.
        let place = gate.clone().acquire_owned().await?;
        tasks.spawn(async move {
            let note = Note {
                post_id,
                title: &text.title,
                body: shorten(&text.text),
                image: image.as_deref(),
            };
            let outcome = push.send(&device, &note).await;
            drop(place);
            (device.token, outcome)
        });
        // Tugaganlarini yo'l-yo'lakay yozib boramiz: panelda soni o'sib turadi.
        while let Some(done) = tasks.try_join_next() {
            record(app, post_id, done?).await?;
        }
    }
    while let Some(done) = tasks.join_next().await {
        record(app, post_id, done?).await?;
    }
    sqlx::query("UPDATE posts SET finished = true WHERE id = $1")
        .bind(post_id)
        .execute(&app.db)
        .await?;
    Ok(())
}

async fn record(app: &App, post_id: i64, done: (String, Outcome)) -> sqlx::Result<()> {
    let (token, outcome) = done;
    if outcome == Outcome::Gone {
        sqlx::query("DELETE FROM devices WHERE token = $1")
            .bind(token)
            .execute(&app.db)
            .await?;
    }
    let sql = if outcome == Outcome::Delivered {
        "UPDATE posts SET delivered = delivered + 1 WHERE id = $1"
    } else {
        "UPDATE posts SET failed = failed + 1 WHERE id = $1"
    };
    sqlx::query(sql).bind(post_id).execute(&app.db).await?;
    Ok(())
}

fn shorten(text: &str) -> String {
    if text.chars().count() <= MAX_BODY {
        return text.into();
    }
    let start: String = text.chars().take(MAX_BODY - 1).collect();
    format!("{}…", start.trim_end())
}

/// Ikkala xizmatda ham: "sekinroq" yoki "hozir ishlamayapman".
fn is_temporary(status: StatusCode) -> bool {
    status == StatusCode::TOO_MANY_REQUESTS || status.is_server_error()
}
