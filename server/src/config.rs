//! Sozlamalar muhit o'zgaruvchilaridan olinadi. Namunasi: `.env.example`.

use std::path::PathBuf;

use anyhow::Context;

pub struct Config {
    pub listen: String,
    pub database_url: String,
    /// Yuklangan rasmlar shu yerda.
    pub data_dir: PathBuf,
    pub admin_dir: PathBuf,
    /// Tashqaridan ko'rinadigan manzil, oxirida `/` yo'q.
    pub public_url: String,
    /// Berilmasa, Android'ga yuborilmaydi.
    pub fcm: Option<FcmConfig>,
    /// Berilmasa, iPhone'ga yuborilmaydi.
    pub apns: Option<ApnsConfig>,
}

pub struct FcmConfig {
    /// Firebase'dan yuklangan service account JSON fayli.
    pub account_file: PathBuf,
}

pub struct ApnsConfig {
    /// Apple Developer'dan yuklangan .p8 kalit.
    pub key_file: PathBuf,
    pub key_id: String,
    pub team_id: String,
    pub topic: String,
    /// Xcode'dan o'rnatilgan ilova uchun `true`. TestFlight va App Store: `false`.
    pub sandbox: bool,
}

impl Config {
    pub fn from_env() -> anyhow::Result<Self> {
        let fcm = var("FCM_ACCOUNT_FILE").map(|file| FcmConfig {
            account_file: file.into(),
        });
        let apns = match var("APNS_KEY_FILE") {
            None => None,
            Some(file) => Some(ApnsConfig {
                key_file: file.into(),
                key_id: var("APNS_KEY_ID").context("APNS_KEY_ID yo'q")?,
                team_id: var("APNS_TEAM_ID").context("APNS_TEAM_ID yo'q")?,
                topic: var("APNS_TOPIC").unwrap_or("com.patzer2gm.app".into()),
                sandbox: var("APNS_SANDBOX").as_deref() == Some("true"),
            }),
        };
        Ok(Self {
            listen: var("LISTEN").unwrap_or("127.0.0.1:3000".into()),
            database_url: var("DATABASE_URL").context("DATABASE_URL yo'q")?,
            data_dir: var("DATA_DIR").unwrap_or("data".into()).into(),
            admin_dir: var("ADMIN_DIR").unwrap_or("../admin/dist".into()).into(),
            public_url: var("PUBLIC_URL")
                .unwrap_or("http://127.0.0.1:3000".into())
                .trim_end_matches('/')
                .into(),
            fcm,
            apns,
        })
    }

    pub fn images(&self) -> PathBuf {
        self.data_dir.join("images")
    }
}

/// Bo'sh qoldirilgani ham berilmagan hisoblanadi.
fn var(name: &str) -> Option<String> {
    std::env::var(name).ok().filter(|value| !value.is_empty())
}
