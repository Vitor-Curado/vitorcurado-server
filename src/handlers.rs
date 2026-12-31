use crate::{
    auth::verify_password,
    constants::{descriptions, icons, routes, titles},
    csrf::generate_csrf_token,
    error::{AppError, AppResult},
    models::{LoginForm, NewPost, UpdatePost},
    repository::{
        create_post, delete_post, find_user_by_email, get_all_posts_with_tags, get_all_tags,
        get_posts_by_slug, get_published_posts_with_tags, get_published_posts_with_tags_by_tag,
        get_tag_by_slug, increment_post_views, publish_post, unpublish_post, update_post,
    },
    state::AppState,
    templates::{
        AdminEditPostTemplate, AdminNewPostTemplate, AdminPostsTemplate, AdminTagOption,
        AdminTemplate, BaseTemplateContext, BlogPostTemplate, HomeTemplate, LoginTemplate,
        ReviewsTemplate, TagTemplate, TagsTemplate,
    },
    utils::{HtmlForm, markdown_to_html},
};

use axum::{
    Form,
    extract::{Path, State},
    response::{Html, IntoResponse, Redirect, Response},
};

use askama::Template;
use std::time::Instant;
use tower_sessions::Session;
use uuid::Uuid;

const DUMMY_HASH: &str =
    "$argon2id$v=19$m=19456,t=2,p=1$c29tZXNhbHQ$C5Z8YlH9l5k6n6u5W1zvQ8FJ5m0e3M3G7pT9oXk2c9Q";

#[allow(clippy::needless_pass_by_value)]
pub fn render_template<T: Template>(t: T) -> AppResult<Response> {
    // Timing instrumentation to measure render cost
    let start = Instant::now();
    let html = t.render().map_err(|e| {
        tracing::error!(
            error = ?e,
            template = std::any::type_name::<T>(),
            "Template render failed");
        e
    })?;
    tracing::debug!("Template render took {:?}", start.elapsed());
    Ok(Html(html).into_response())
}

// Main endpoints

pub async fn home(State(state): State<AppState>) -> Result<Response, AppError> {
    let posts_with_tags = get_published_posts_with_tags(&state.db).await?;

    render_template(HomeTemplate {
        base: BaseTemplateContext::build_base_context(
            &state,
            titles::HOME,
            descriptions::HOME,
            routes::HOME,
            icons::HOME,
        ),
        posts_with_tags,
    })
}

pub async fn tags(State(state): State<AppState>) -> Result<Response, AppError> {
    let tags = get_all_tags(&state.db).await?;

    render_template(TagsTemplate {
        base: BaseTemplateContext::build_base_context(
            &state,
            titles::TAGS,
            descriptions::TAGS,
            routes::TAGS,
            icons::BLOG,
        ),
        tags,
    })
}

pub async fn reviews(State(state): State<AppState>) -> Result<Response, AppError> {
    render_template(ReviewsTemplate {
        base: BaseTemplateContext::build_base_context(
            &state,
            titles::REVIEWS,
            descriptions::REVIEWS,
            routes::REVIEWS,
            icons::REVIEWS,
        ),
    })
}

// Card endpoints

pub async fn blog_post(
    State(state): State<AppState>,
    Path(slug): Path<String>,
) -> AppResult<Response> {
    let post = get_posts_by_slug(&state.db, &slug)
        .await
        .inspect_err(|error| {
            tracing::error!(
                %slug,
                ?error,
                "Failed to retrieve blog post"
            );
        })?
        .ok_or(AppError::NotFound)?;

    increment_post_views(&state.db, post.id)
        .await
        .inspect_err(|error| {
            tracing::error!(
                post_id = %post.id,
                %slug,
                ?error,
                "Failed to increment post views"
            );
        })?;

    let content_html = markdown_to_html(&post.content);
    let canonical_path = format!("/{}", post.slug);

    render_template(BlogPostTemplate {
        base: BaseTemplateContext::build_base_context(
            &state,
            &post.title,
            &post.meta_description,
            &canonical_path,
            icons::BLOG,
        ),
        content_html,
        post,
    })
}

pub async fn tag(
    State(state): State<AppState>,
    Path(slug): Path<String>,
) -> Result<Response, AppError> {
    let tag = get_tag_by_slug(&state.db, &slug)
        .await?
        .ok_or(AppError::NotFound)?;

    let posts_with_tags = get_published_posts_with_tags_by_tag(&state.db, &slug).await?;
    let canonical_path = format!("/tags/{}", tag.slug);

    render_template(TagTemplate {
        base: BaseTemplateContext::build_base_context(
            &state,
            &tag.name,
            &tag.meta_description,
            &canonical_path,
            icons::TAGS,
        ),
        tag,
        posts_with_tags,
    })
}

pub async fn login_user(
    State(state): State<AppState>,
    session: Session,
    Form(form): Form<LoginForm>,
) -> impl IntoResponse {
    let user = match find_user_by_email(&state.db, &form.email).await {
        Ok(user) => user,
        Err(error) => {
            tracing::error!(
                ?error,
                "Database error while retrieving user during authentication"
            );
            return Redirect::to(routes::LOGIN);
        }
    };

    let hash = user
        .as_ref()
        .map(|u| u.password_hash.as_str())
        .unwrap_or(DUMMY_HASH)
        .to_owned();

    let password = form.password;

    let valid = match tokio::task::spawn_blocking(move || verify_password(&password, &hash)).await {
        Ok(valid) => valid,
        Err(error) => {
            tracing::error!(?error, "Password verification task failed");
            return Redirect::to(routes::LOGIN);
        }
    };

    let Some(user) = user.filter(|_| valid) else {
        return Redirect::to(routes::LOGIN);
    };

    if let Err(error) = session.insert("user_id", user.id).await {
        tracing::error!(?error, "Failed to create user session");
        return Redirect::to(routes::LOGIN);
    }

    Redirect::to(routes::ADMIN)
}

pub async fn login_page(State(state): State<AppState>, session: Session) -> impl IntoResponse {
    let csrf_token = generate_csrf_token(&session).await?;

    render_template(LoginTemplate {
        base: BaseTemplateContext::build_base_context(
            &state,
            titles::LOGIN,
            descriptions::LOGIN,
            routes::LOGIN,
            icons::LOGIN,
        ),
        csrf_token,
    })
}

// ***** Admin stuff *****

pub async fn admin(State(state): State<AppState>) -> AppResult<Response> {
    render_template(AdminTemplate {
        // Temporary values
        base: BaseTemplateContext::build_base_context(
            &state,
            titles::BLOG,
            descriptions::BLOG,
            routes::ADMIN,
            icons::DOCS,
        ),
    })
}

pub async fn admin_posts(State(state): State<AppState>, session: Session) -> AppResult<Response> {
    let posts = get_all_posts_with_tags(&state.db).await?;
    let csrf_token = generate_csrf_token(&session).await?;

    render_template(AdminPostsTemplate {
        base: BaseTemplateContext::build_base_context(
            &state,
            "Manage Posts",
            descriptions::BLOG,
            routes::ADMIN_POSTS,
            icons::BLOG,
        ),
        posts,
        csrf_token,
    })
}

pub async fn admin_new_post(
    State(state): State<AppState>,
    session: Session,
) -> AppResult<Response> {
    let csrf_token = generate_csrf_token(&session).await?;
    let all_tags = get_all_tags(&state.db).await?;
    let tags = all_tags
        .into_iter()
        .map(|tag| AdminTagOption {
            id: tag.id,
            name: tag.name,
            colour: tag.colour,
            selected: false,
        })
        .collect();

    render_template(AdminNewPostTemplate {
        base: BaseTemplateContext::build_base_context(
            &state,
            "New Post",
            descriptions::BLOG,
            routes::ADMIN_NEW_POST,
            icons::BLOG,
        ),
        tags,
        csrf_token,
    })
}

pub async fn admin_create_post(
    State(state): State<AppState>,
    HtmlForm(form): HtmlForm<NewPost>,
) -> AppResult<Response> {
    create_post(&state.db, &form).await.inspect_err(|error| {
        tracing::error!(
            title = %form.title,
            ?error,
            "Failed to create blog post"
        );
    })?;

    Ok(Redirect::to(routes::ADMIN_POSTS).into_response())
}

pub async fn admin_edit_post(
    Path(post_id): Path<Uuid>,
    State(state): State<AppState>,
    session: Session,
) -> AppResult<Response> {
    let csrf_token = generate_csrf_token(&session).await?;
    let post_with_tags = get_all_posts_with_tags(&state.db)
        .await?
        .into_iter()
        .find(|item| item.post.id == post_id)
        .ok_or(AppError::NotFound)?;
    let selected_ids: std::collections::HashSet<Uuid> =
        post_with_tags.tags.iter().map(|tag| tag.id).collect();

    let all_tags = get_all_tags(&state.db).await?;
    let tags = all_tags
        .into_iter()
        .map(|tag| AdminTagOption {
            selected: selected_ids.contains(&tag.id),
            id: tag.id,
            name: tag.name,
            colour: tag.colour,
        })
        .collect();

    render_template(AdminEditPostTemplate {
        base: BaseTemplateContext::build_base_context(
            &state,
            &post_with_tags.post.title,
            &post_with_tags.post.meta_description,
            &format!("/admin/posts/{}", post_with_tags.post.id),
            icons::BLOG,
        ),
        post: post_with_tags.post,
        tags,
        csrf_token,
    })
}

pub async fn admin_update_post(
    Path(post_id): Path<Uuid>,
    State(state): State<AppState>,
    HtmlForm(form): HtmlForm<UpdatePost>,
) -> AppResult<Response> {
    let updated = update_post(&state.db, post_id, &form).await?;

    if !updated {
        return Err(AppError::NotFound);
    }

    Ok(Redirect::to(routes::ADMIN_POSTS).into_response())
}

pub async fn admin_delete_post(
    Path(post_id): Path<Uuid>,
    State(state): State<AppState>,
) -> AppResult<Response> {
    let deleted = delete_post(&state.db, post_id).await?;

    if !deleted {
        return Err(AppError::NotFound);
    }

    Ok(Redirect::to(routes::ADMIN_POSTS).into_response())
}

pub async fn admin_publish_post(
    State(state): State<AppState>,
    Path(post_id): Path<Uuid>,
) -> AppResult<Response> {
    let updated = publish_post(&state.db, post_id).await?;

    if !updated {
        return Err(AppError::NotFound);
    }

    Ok(Redirect::to(routes::ADMIN_POSTS).into_response())
}

pub async fn admin_unpublish_post(
    State(state): State<AppState>,
    Path(post_id): Path<Uuid>,
) -> AppResult<Response> {
    let updated = unpublish_post(&state.db, post_id).await?;

    if !updated {
        return Err(AppError::NotFound);
    }

    Ok(Redirect::to(routes::ADMIN_POSTS).into_response())
}

// ***** Sitemap *****

pub async fn sitemap(State(state): State<AppState>) -> AppResult<Response> {
    use time::format_description::well_known::Rfc3339;

    const BASE_URL: &str = "https://vitorcurado.com";

    let (posts, all_tags) = tokio::try_join!(
        get_published_posts_with_tags(&state.db),
        get_all_tags(&state.db)
    )?;

    let mut xml = String::from(
        r#"<?xml version="1.0" encoding="UTF-8"?>
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
"#,
    );

    // Static public pages.
    const STATIC_ROUTES: &[&str] = &["/", "/tags", "/reviews", "/contact", "/docs"];

    for path in STATIC_ROUTES {
        xml.push_str(&format!(
            "  <url>\n    <loc>{BASE_URL}{path}</loc>\n  </url>\n"
        ));
    }

    // Published blog posts.
    for item in posts {
        let post = item.post;
        let loc = format!("{BASE_URL}/{}", post.slug);
        let lastmod = post.updated_at.format(&Rfc3339).ok();

        xml.push_str(&sitemap_url_entry(&loc, lastmod.as_deref()));
    }

    // Published tags.
    for tag in all_tags.into_iter().filter(|tag| tag.published) {
        let loc = format!("{BASE_URL}/tags/{}", tag.slug);

        xml.push_str(&sitemap_url_entry(&loc, None));
    }

    xml.push_str("</urlset>");

    Ok((
        [(
            axum::http::header::CONTENT_TYPE,
            "application/xml; charset=utf-8",
        )],
        xml,
    )
        .into_response())
}

fn sitemap_url_entry(loc: &str, lastmod: Option<&str>) -> String {
    let mut entry = format!("  <url>\n    <loc>{loc}</loc>\n");

    if let Some(lastmod) = lastmod {
        entry.push_str(&format!("    <lastmod>{lastmod}</lastmod>\n"));
    }

    entry.push_str("  </url>\n");

    entry
}
