#!/usr/bin/env bash

set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"

cd "$ROOT_DIR"

echo "==> Building frontend"

(
    cd client
    npm ci
    npm run build
)

echo "==> Generating application assets"

cargo run --release --locked --bin assets

echo "==> Assembling build artifacts"

cp -a media build/
cp web/manifest.webmanifest build/
cp web/robots.txt build/
mkdir -p build/.well-known
cp web/security.txt build/.well-known/security.txt

echo "==> Compiling Rust application"

cargo build --release --locked

echo "==> Build completed successfully"
