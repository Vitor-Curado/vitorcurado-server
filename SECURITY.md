# Security Policy

## Supported versions

Security fixes are provided for the latest code on the `main` branch and the
latest published container image. Older versions and local development builds
are not actively maintained.

## Reporting a vulnerability

Please report suspected security vulnerabilities privately. Do not open a
public GitHub issue or disclose details before a fix is available.

Use one of these channels:

- Open a private GitHub Security Advisory through the repository's **Security**
  tab, if private vulnerability reporting is enabled.
- Email **vitorbmcurado@proton.me** with "SECURITY" in the subject.

Include a description of the issue, affected component or URL, reproduction
steps, expected and actual behavior, and any relevant logs or proof of concept.
Please redact passwords, tokens, personal data, database contents, and other
secrets before sending them.

## Scope

Relevant targets include:

- This Rust/Axum server and its React/TypeScript assets.
- Authentication, administrator features, PostgreSQL-backed data, and session
  handling.
- The public website at `vitorcurado.com`.
- Deployment and release files in this repository that can affect production.

For a live-incident report or if a vulnerability exposes credentials or other
high-impact production data, mark the report as urgent and include what is
already known to be affected.

## Response expectations

Reports will be acknowledged when reasonably possible, and findings will be
triaged based on impact and reproducibility. If a report is accepted, a fix and
coordinated disclosure plan will be prepared with the reporter. Please allow
the maintainer reasonable time to investigate and remediate before public
disclosure.

Good-faith security research is appreciated. Researchers should avoid
degrading availability, modifying or destroying data, or accessing information
that is not theirs.
