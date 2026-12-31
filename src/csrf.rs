use axum::{
    body::{to_bytes, Body},
    extract::Request,
    http::{header::CONTENT_TYPE, Method, StatusCode},
    middleware::Next,
    response::{IntoResponse, Response},
};
use serde::Deserialize;
use subtle::ConstantTimeEq;
use tower_sessions::Session;
use uuid::Uuid;

const CSRF_SESSION_KEY: &str = "csrf_token";
const MAX_CSRF_BODY_BYTES: usize = 5 * 1024 * 1024;

#[derive(Deserialize)]
struct CsrfForm {
    csrf_token: String,
}

pub async fn generate_csrf_token(
    session: &Session,
) -> Result<String, tower_sessions::session::Error> {
    if let Some(token) = session.get::<String>(CSRF_SESSION_KEY).await? {
        return Ok(token);
    }

    let token = Uuid::new_v4().to_string();

    session
        .insert(CSRF_SESSION_KEY, token.clone())
        .await?;

    Ok(token)
}

pub async fn csrf_middleware(
    session: Session,
    request: Request<Body>,
    next: Next,
) -> Response {
    // Only validate state-changing POST requests.
    if request.method() != Method::POST {
        return next.run(request).await;
    }

    // Our current admin and login forms submit URL-encoded data.
    let is_form_encoded = request
        .headers()
        .get(CONTENT_TYPE)
        .and_then(|value| value.to_str().ok())
        .map(|value| {
            value
                .split(';')
                .next()
                .unwrap_or("")
                .trim()
                .eq_ignore_ascii_case("application/x-www-form-urlencoded")
        })
        .unwrap_or(false);

    if !is_form_encoded {
        return StatusCode::UNSUPPORTED_MEDIA_TYPE.into_response();
    }

    // Extract the body so we can inspect the CSRF token.
    // We'll put the original bytes back into the request afterwards.
    let (parts, body) = request.into_parts();

    let body = match to_bytes(body, MAX_CSRF_BODY_BYTES).await {
        Ok(body) => body,
        Err(error) => {
            tracing::warn!(?error, "Failed to read request body during CSRF validation");
            return StatusCode::PAYLOAD_TOO_LARGE.into_response();
        }
    };

    let submitted_token = match serde_html_form::from_bytes::<CsrfForm>(&body) {
        Ok(form) => form.csrf_token,
        Err(_) => return StatusCode::FORBIDDEN.into_response(),
    };

    let expected_token = match session.get::<String>(CSRF_SESSION_KEY).await {
        Ok(Some(token)) => token,
        Ok(None) => return StatusCode::FORBIDDEN.into_response(),
        Err(error) => {
            tracing::error!(?error, "Failed to retrieve CSRF token from session");
            return StatusCode::INTERNAL_SERVER_ERROR.into_response();
        }
    };

    // Compare tokens without leaking information through comparison timing.
    let valid = expected_token.len() == submitted_token.len()
        && bool::from(
            expected_token
                .as_bytes()
                .ct_eq(submitted_token.as_bytes()),
        );

    if !valid {
        return StatusCode::FORBIDDEN.into_response();
    }

    // Restore the body for the actual route handler.
    let request = Request::from_parts(parts, Body::from(body));

    next.run(request).await
}
