# vitorcurado-server

## Purpose

`vitorcurado-server` is a full-stack personal website and content platform for Vitor Curado, presented publicly as **BuildHaven**. It combines a portfolio-style profile with a blog and topic system, and includes a protected administration area for managing posts.

The project is an intentionally hands-on application: it covers frontend delivery, backend development, database design, security, containerization, cloud infrastructure, CI/CD, monitoring, and production deployment.

## What users can do

- Read published blog posts and browse posts by topic.
- Browse tag pages and open individual articles through readable URLs.
- View static contact and documentation pages.
- Choose a visual theme and use responsive navigation.
- Use an administrator login to create, edit, publish, unpublish, and delete posts.
- Associate posts with tags and track article view counts.

The reviews page is currently a work in progress. The database model also defines reviews for future development.

## Application structure

The backend is an asynchronous Rust application built with **Axum**. It handles HTTP routing, server-rendered HTML, authentication, sessions, database access, security middleware, and monitoring endpoints.

The frontend combines **Askama HTML templates**, CSS, and TypeScript. Askama renders most pages on the server, while Vite processes and fingerprints the frontend assets. React and TypeScript dependencies are available in the asset project, but the live site is currently primarily server-rendered and enhanced with small TypeScript components for interactions such as themes and dropdown menus.

The contact and documentation pages are generated as static HTML from templates and Markdown during the build. These pages can be served directly by Nginx, while dynamic routes are forwarded to the Rust application.

## Content and data

**PostgreSQL** stores users, posts, tags, post-tag relationships, and review data. SQLx provides database connection pooling and type-checked SQL queries. Database migrations run automatically when the application starts.

Posts support draft and published states, titles, descriptions, Markdown content, publication timestamps, slugs, and view counts. Tags provide topic-based discovery and have their own published state and visual colour.

Blog Markdown is converted to HTML and sanitized before rendering. Page metadata, canonical URLs, Open Graph information, and JSON-LD structured data are included for search engines and social sharing.

## Administration and security

Administrators are created through a command-line tool. Passwords are hashed with **Argon2**, and login sessions are stored in PostgreSQL.

Protected routes validate the logged-in user before granting access. The application also validates CSRF tokens on state-changing form requests and uses constant-time token comparison.

Session cookies are HTTP-only and use the configured secure and SameSite settings. Request sizes are limited, CORS is configurable, structured logs and request IDs support troubleshooting, and Nginx adds security headers including a content security policy and strict transport security.

## Build and deployment

Vite minifies, merges, and fingerprints the CSS and TypeScript assets. The build process then creates static contact and documentation pages and copies media and web metadata into the build directory.

**GitHub Actions** runs formatting, Clippy, and release builds on ARM runners. On changes to the main branch, it publishes the Rust application as a Linux ARM64 container image and uploads versioned static assets to Amazon S3.

Production runs on an AWS EC2 ARM64 instance using Rocky Linux. **Podman Quadlets** manage the application container and supporting services. **Nginx** serves static assets, terminates TLS, applies security headers, and proxies dynamic requests to the Rust server.

The deployment script downloads static assets for a specific Git commit, activates an immutable release, updates the container image, restarts the service, and performs an HTTP health check. If deployment fails, it restores the previous static release or container configuration.

## Infrastructure and observability

The server, PostgreSQL database, and application services run in a Podman network. Infrastructure configuration includes Terraform for AWS resources, Ansible configuration, Nginx, database access controls, container units, and database backup timers.

The application exposes Prometheus-compatible HTTP metrics for request count, latency, and in-flight traffic. Prometheus forwards metrics to VictoriaMetrics, with Grafana available for dashboards and operational visibility. The application also emits JSON structured logs.

## Technology summary

**Rust, Axum, Askama, PostgreSQL, SQLx, Vite, TypeScript, React dependencies, Podman, Nginx, AWS EC2 and S3, GitHub Actions, Prometheus, VictoriaMetrics, Grafana, Terraform, and Ansible.**
