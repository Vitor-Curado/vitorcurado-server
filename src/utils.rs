use axum::{
    extract::{FromRequest, Request},
    http::StatusCode,
};
use pulldown_cmark::{Parser, html};
use serde::de::DeserializeOwned;

pub fn canonical_url(base_url: &str, route: &str) -> String {
    format!(
        "{}/{}",
        base_url.trim_end_matches('/'),
        route.trim_start_matches('/')
    )
}

#[must_use]
pub fn markdown_to_html(md: &str) -> String {
    let parser = Parser::new(md);
    let mut output = String::new();
    html::push_html(&mut output, parser);
    ammonia::clean(&output)
}

pub struct HtmlForm<T>(pub T);

impl<S, T> FromRequest<S> for HtmlForm<T>
where
    S: Send + Sync,
    T: DeserializeOwned,
{
    type Rejection = (StatusCode, String);

    async fn from_request(req: Request, _state: &S) -> Result<Self, Self::Rejection> {
        let bytes = axum::body::to_bytes(req.into_body(), usize::MAX)
            .await
            .map_err(|err| (StatusCode::BAD_REQUEST, err.to_string()))?;

        let value = serde_html_form::from_bytes(&bytes)
            .map_err(|err| (StatusCode::BAD_REQUEST, err.to_string()))?;

        Ok(HtmlForm(value))
    }
}

#[test]
fn converts_multiple_markdown_features() {
    let input = "# Title\n\n**Bold** text";
    let html = markdown_to_html(input);

    assert!(html.contains("<h1>Title</h1>"));
    assert!(html.contains("<strong>Bold</strong>"));
}
