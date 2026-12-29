# vitorcurado-server

## At a glance

A full-stack web application primarily built with Rust. It uses Vite to share package frontend assets with the backend templating. Askama is used both to dynamically generate certain endpoints, but also to generate certain pages and a partial at compile time. The CI/CD saves my bacon by building the image in an arm runner, publishing the image with three different versions (:arm64, :sha- and :v$VERSION)

## Pipelines

### Frontend assets

Are minified, merged and fingerprinted by Vite, and it does a way better job than I do. Outputs styling and browser behavior to `build/`, to then be sent to an S3 bucket

### SSG pages and partial

Generates certain pages partially
