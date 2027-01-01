# Vitor Curado's website

This repository contains the server and source assets for [vitorcurado.com](https://vitorcurado.com). The Rust application (Axum) serves the site, renders Askama templates and handles the PostgreSQL-backed blog and admin features. The small React/TypeScript client is built with Vite for the browser-side assets.

## Build and run locally

You'll need the Rust toolchain pinned in `rust-toolchain.toml`, Node.js 22, npm, and PostgreSQL. Create a local `.env` from `.env.example`, set `DATABASE_URL` and review the local URL, cookie, CORS, and session settings. Then:

```bash
scripts/build.sh
cargo run
```

The build script installs the client dependencies, builds the Vite assets, generates the static pages, and compiles the Rust server. The server expects the generated files in `build/`.

To create an administrator, run `cargo run -- create admin --email "you@example.com"`; it prompts for a username and password. More CLI details are in [`docs/setup.md`](docs/setup.md).

## Where things live

- `src/`: Rust application, HTTP routes, configuration, and asset/page generation.
- `client/`: React/TypeScript source and Vite configuration.
- `templates/`, `media/`, `web/`: page templates, images/icons, and static web metadata.
- `sql/migrations/`, `sql/queries/`, `.sqlx/`: database schema, SQL statements, and SQLx's offline query metadata.
- `infrastructure/`: Podman Quadlet, Nginx, monitoring, backups, and Terraform configuration.
- `scripts/`: build, deployment, and repository helper scripts.
- `docs/`: setup instructions and site documentation (some pages are rendered into the site).

## Deployment

GitHub Actions checks formatting and Clippy, builds the app and static files, then on pushes to `main` publishes an ARM64 container image, uploads static assets to S3, and deploys to the production EC2 host through AWS Systems Manager. The deployment script activates the matching server image and static release.
