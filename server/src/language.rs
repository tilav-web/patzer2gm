use serde::{Deserialize, Serialize};

/// Ilova tillari. JSON'da va bazada: "uz", "ru", "en".
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, Serialize, Deserialize, sqlx::Type)]
#[serde(rename_all = "lowercase")]
#[sqlx(type_name = "text", rename_all = "lowercase")]
pub enum Language {
    Uz,
    Ru,
    En,
}
