//! So'rovga xato bilan javob berish.

use axum::{
    Json,
    http::StatusCode,
    response::{IntoResponse, Response},
};
use serde_json::json;

pub enum AppError {
    /// Kirilmagan yoki kirish muddati tugagan.
    Unauthorized,
    /// So'rovning o'zi noto'g'ri, matn foydalanuvchiga ko'rsatiladi.
    Bad(&'static str),
    /// Xuddi shunday, lekin qayeri noto'g'riligi ham aytiladi.
    Invalid(String),
    NotFound,
    /// Bizdagi nosozlik. Tafsiloti faqat jurnalga yoziladi.
    Internal(anyhow::Error),
}

impl IntoResponse for AppError {
    fn into_response(self) -> Response {
        let (status, message) = match self {
            Self::Unauthorized => (StatusCode::UNAUTHORIZED, "Tizimga kiring".into()),
            Self::Bad(message) => (StatusCode::BAD_REQUEST, message.into()),
            Self::Invalid(message) => (StatusCode::BAD_REQUEST, message),
            Self::NotFound => (StatusCode::NOT_FOUND, "Topilmadi".into()),
            Self::Internal(error) => {
                tracing::error!("{error:#}");
                (StatusCode::INTERNAL_SERVER_ERROR, "Serverda xato".into())
            }
        };
        (status, Json(json!({ "error": message }))).into_response()
    }
}

/// Shu tufayli `?` belgisi har qanday xatoni o'zi `Internal` ga aylantiradi.
impl<E: Into<anyhow::Error>> From<E> for AppError {
    fn from(error: E) -> Self {
        Self::Internal(error.into())
    }
}

pub type Result<T, E = AppError> = std::result::Result<T, E>;
