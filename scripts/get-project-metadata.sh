#!/usr/bin/env bash

set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"

cd "$ROOT_DIR"

command -v jq >/dev/null 2>&1 || {
    echo "Error: jq is required but was not found." >&2
    exit 1
}

cargo metadata --no-deps --format-version 1 |
    jq --arg manifest "$ROOT_DIR/Cargo.toml" '
        [
            .packages[]
            | select(.manifest_path == $manifest)
        ]
        | if length != 1 then
            error("Expected exactly one package matching the root Cargo.toml")
          else
            .[0]
            | {
                name,
                version,
                rust_version,
                edition,
                description,
                repository
            }
          end
    '
