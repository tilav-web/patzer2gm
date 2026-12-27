//! iPhone: Apple Push Notification service.
//!
//! Google'dan farqi: ruxsat so'ralmaydi, o'zimiz imzolagan hujjatning (JWT)
//! o'zi ruxsat bo'ladi. Apple uni 20 daqiqadan tez-tez almashtirishni ham, bir
//! soatdan eskisini ham qabul qilmaydi.

use std::time::{Duration, Instant};

use anyhow::Context;
use jsonwebtoken::{Algorithm, EncodingKey, Header};
use reqwest::{Client, StatusCode};
use serde::Deserialize;
use serde_json::json;
use tokio::sync::Mutex;

use super::{Note, Outcome, is_temporary};
use crate::{config::ApnsConfig, now};

const JWT_LIFE: Duration = Duration::from_secs(40 * 60);
/// Telefon o'chiq bo'lsa, Apple xabarni shuncha vaqt saqlab turadi.
const KEEP_SECONDS: i64 = 3 * 24 * 60 * 60;

pub struct Apns {
    http: Client,
    key: EncodingKey,
    key_id: String,
    team_id: String,
    topic: String,
    host: String,
    jwt: Mutex<Option<(String, Instant)>>,
}

impl Apns {
    pub fn new(http: Client, config: &ApnsConfig) -> anyhow::Result<Self> {
        let key = std::fs::read(&config.key_file)
            .with_context(|| format!("{} o'qilmadi", config.key_file.display()))?;
        let host = if config.sandbox {
            "https://api.sandbox.push.apple.com"
        } else {
            "https://api.push.apple.com"
        };
        Self::with_host(http, config, &key, host)
    }

    /// Testlarda `host` o'rniga soxta server beriladi.
    pub fn with_host(
        http: Client,
        config: &ApnsConfig,
        key: &[u8],
        host: &str,
    ) -> anyhow::Result<Self> {
        Ok(Self {
            http,
            key: EncodingKey::from_ec_pem(key).context("Apple kaliti noto'g'ri")?,
            key_id: config.key_id.clone(),
            team_id: config.team_id.clone(),
            topic: config.topic.clone(),
            host: host.into(),
            jwt: Mutex::new(None),
        })
    }

    pub async fn send(&self, token: &str, note: &Note<'_>) -> anyhow::Result<Outcome> {
        let message = json!({
            "aps": {
                "alert": { "title": note.title, "body": note.body },
                "sound": "default",
            },
            // Bosilganda ilova qaysi postni ochishni shundan biladi.
            "post": note.post_id.to_string(),
        });
        let response = self
            .http
            .post(format!("{}/3/device/{token}", self.host))
            .bearer_auth(self.jwt().await?)
            .header("apns-topic", &self.topic)
            .header("apns-push-type", "alert")
            .header("apns-priority", "10")
            .header("apns-expiration", (now() + KEEP_SECONDS).to_string())
            .json(&message)
            .send()
            .await?;
        let status = response.status();
        if status.is_success() {
            return Ok(Outcome::Delivered);
        }

        #[derive(Default, Deserialize)]
        struct Refusal {
            reason: String,
        }
        let Refusal { reason } = response.json().await.unwrap_or_default();
        if status == StatusCode::GONE || reason == "BadDeviceToken" {
            return Ok(Outcome::Gone);
        }
        tracing::warn!("APNs {status}: {reason}");
        Ok(if is_temporary(status) {
            Outcome::Retry
        } else {
            Outcome::Failed
        })
    }

    async fn jwt(&self) -> anyhow::Result<String> {
        let mut saved = self.jwt.lock().await;
        if let Some((jwt, made)) = &*saved
            && made.elapsed() < JWT_LIFE
        {
            return Ok(jwt.clone());
        }
        let mut header = Header::new(Algorithm::ES256);
        header.kid = Some(self.key_id.clone());
        let claims = json!({ "iss": self.team_id, "iat": now() });
        let jwt = jsonwebtoken::encode(&header, &claims, &self.key)?;
        *saved = Some((jwt.clone(), Instant::now()));
        Ok(jwt)
    }
}
