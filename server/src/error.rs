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
    NotFound,
    /// Bizdagi nosozlik. Tafsiloti faqat jurnalga yoziladi.
    Internal(anyhow::Error),
}

impl IntoResponse for AppError {
    fn into_response(self) -> Response {
        let (status, message) = match self {
            Self::Unauthorized => (StatusCode::UNAUTHORIZED, "Tizimga kiring"),
            Self::Bad(message) => (StatusCode::BAD_REQUEST, message),
            Self::NotFound => (StatusCode::NOT_FOUND, "Topilmadi"),
            Self::Internal(error) => {
                tracing::error!("{error:#}");
                (StatusCode::INTERNAL_SERVER_ERROR, "Serverda xato")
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

pub type Result<T> = std::result::Result<T, AppError>;
