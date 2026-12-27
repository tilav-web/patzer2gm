//! Android: Firebase Cloud Messaging.
//!
//! Avval kalit bilan imzolangan hujjat (JWT) beriladi, evaziga bir soatlik
//! ruxsat (access token) olinadi. Har xabar shu ruxsat bilan yuboriladi.

use std::time::{Duration, Instant};

use anyhow::Context;
use jsonwebtoken::{Algorithm, EncodingKey, Header};
use reqwest::{Client, StatusCode};
use serde::Deserialize;
use serde_json::{Value, json};
use tokio::sync::Mutex;

use super::{Note, Outcome, is_temporary};
use crate::{config::FcmConfig, now};

const SCOPE: &str = "https://www.googleapis.com/auth/firebase.messaging";

/// Ilova shu nomli bildirishnoma kanalini yaratadi (`NewsChannel.kt`).
const CHANNEL: &str = "news";

pub struct Fcm {
    http: Client,
    account: Account,
    key: EncodingKey,
    host: String,
    access: Mutex<Option<Access>>,
}

/// Firebase bergan JSON faylning bizga kerakli qismi.
#[derive(Deserialize)]
struct Account {
    project_id: String,
    client_email: String,
    private_key: String,
    token_uri: String,
}

struct Access {
    token: String,
    expires: Instant,
}

impl Fcm {
    pub fn new(http: Client, config: &FcmConfig) -> anyhow::Result<Self> {
        let json = std::fs::read(&config.account_file)
            .with_context(|| format!("{} o'qilmadi", config.account_file.display()))?;
        Self::with_host(http, &json, "https://fcm.googleapis.com")
    }

    /// Testlarda `host` o'rniga soxta server beriladi.
    pub fn with_host(http: Client, account: &[u8], host: &str) -> anyhow::Result<Self> {
        let account: Account =
            serde_json::from_slice(account).context("Firebase kalit fayli noto'g'ri")?;
        Ok(Self {
            http,
            key: EncodingKey::from_rsa_pem(account.private_key.as_bytes())?,
            account,
            host: host.into(),
            access: Mutex::new(None),
        })
    }

    pub async fn send(&self, token: &str, note: &Note<'_>) -> anyhow::Result<Outcome> {
        let mut notification = json!({ "title": note.title, "body": note.body });
        if let Some(image) = note.image {
            notification["image"] = image.into();
        }
        let message = json!({
            "message": {
                "token": token,
                "notification": notification,
                // Bosilganda ilova qaysi postni ochishni shundan biladi.
                "data": { "post": note.post_id.to_string() },
                "android": {
                    "priority": "HIGH",
                    "notification": { "channel_id": CHANNEL },
                },
            }
        });
        let response = self
            .http
            .post(format!(
                "{}/v1/projects/{}/messages:send",
                self.host, self.account.project_id
            ))
            .bearer_auth(self.access_token().await?)
            .json(&message)
            .send()
            .await?;
        let status = response.status();
        if status.is_success() {
            return Ok(Outcome::Delivered);
        }
        let text = response.text().await.unwrap_or_default();
        if status == StatusCode::NOT_FOUND && is_unregistered(&text) {
            return Ok(Outcome::Gone);
        }
        tracing::warn!("FCM {status}: {text}");
        Ok(if is_temporary(status) {
            Outcome::Retry
        } else {
            Outcome::Failed
        })
    }

    async fn access_token(&self) -> anyhow::Result<String> {
        // Qulf so'rov tugaguncha turadi: yuzta vazifa bir vaqtda kelsa ham,
        // ruxsatni bittasi oladi, qolgani tayyorini ishlatadi.
        let mut access = self.access.lock().await;
        if let Some(access) = &*access
            && access.expires > Instant::now()
        {
            return Ok(access.token.clone());
        }
        let claims = json!({
            "iss": self.account.client_email,
            "scope": SCOPE,
            "aud": self.account.token_uri,
            "iat": now(),
            "exp": now() + 3600,
        });
        let jwt = jsonwebtoken::encode(&Header::new(Algorithm::RS256), &claims, &self.key)?;

        #[derive(Deserialize)]
        struct Answer {
            access_token: String,
            expires_in: u64,
        }
        let answer: Answer = self
            .http
            .post(&self.account.token_uri)
            .json(&json!({
                "grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer",
                "assertion": jwt,
            }))
            .send()
            .await?
            .error_for_status()
            .context("Google ruxsat bermadi")?
            .json()
            .await?;
        // Muddati tugashidan bir daqiqa oldin yangisi olinadi.
        let life = Duration::from_secs(answer.expires_in.saturating_sub(60));
        *access = Some(Access {
            token: answer.access_token.clone(),
            expires: Instant::now() + life,
        });
        Ok(answer.access_token)
    }
}

fn is_unregistered(text: &str) -> bool {
    let answer: Value = serde_json::from_str(text).unwrap_or_default();
    answer["error"]["details"]
        .as_array()
        .is_some_and(|details| {
            details
                .iter()
                .any(|detail| detail["errorCode"] == "UNREGISTERED")
        })
}
