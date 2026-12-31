#!/usr/bin/env bash
set -Eeuo pipefail
umask 022

# ---------------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------------

readonly AWS_REGION="ca-central-1"
readonly DEPLOYMENTS_BUCKET="vitor-curado-deployments-149828426198-ca-central-1-an"

readonly IMAGE="ghcr.io/vitor-curado/vitorcurado-server"
readonly QUADLET_FILE="/etc/containers/systemd/vitorcurado-server.container"
readonly APP_SERVICE="vitorcurado-server.service"
readonly REGISTRY_AUTH_FILE="/root/.config/containers/auth.json"

readonly WEB_ROOT="/var/www/vitorcurado.com"
readonly RELEASES_DIR="${WEB_ROOT}/releases"
readonly CURRENT_LINK="${WEB_ROOT}/current"

readonly HEALTH_URL="http://127.0.0.1:3000/"

# ---------------------------------------------------------------------------
# Validation
# ---------------------------------------------------------------------------

if [[ $# -ne 1 ]]; then
    echo "Usage: $0 <40-character-git-sha>" >&2
    exit 2
fi

readonly SHA="$1"

if [[ ! "$SHA" =~ ^[0-9a-f]{40}$ ]]; then
    echo "Invalid Git SHA: $SHA" >&2
    exit 2
fi

if [[ "$EUID" -ne 0 ]]; then
    echo "This script must run as root." >&2
    exit 1
fi

for command in aws podman systemctl curl sed install flock restorecon \
    grep awk readlink mktemp cp mv rm cat seq; do
    command -v "$command" >/dev/null 2>&1 || {
        echo "Required command not found: $command" >&2
        exit 1
    }
done

[[ -f "$QUADLET_FILE" ]] || {
    echo "Quadlet file not found: $QUADLET_FILE" >&2
    exit 1
}

[[ -f "$REGISTRY_AUTH_FILE" ]] || {
    echo "Podman authentication file not found: $REGISTRY_AUTH_FILE" >&2
    exit 1
}

# ---------------------------------------------------------------------------
# Paths and lock
# ---------------------------------------------------------------------------

readonly RELEASE_NAME="sha-${SHA}"
readonly RELEASE_DIR="${RELEASES_DIR}/${RELEASE_NAME}"
readonly S3_PREFIX="s3://${DEPLOYMENTS_BUCKET}/releases/${RELEASE_NAME}/static/"
readonly NEW_IMAGE="${IMAGE}:sha-${SHA}"

exec 9>/run/lock/vitorcurado-deploy.lock

flock -n 9 || {
    echo "Another deployment is already running." >&2
    exit 1
}

# ---------------------------------------------------------------------------
# Deployment state
# ---------------------------------------------------------------------------

STAGING_DIR=""
DOWNLOAD_DIR=""
QUADLET_BACKUP=""
NEW_LINK=""
PREVIOUS_TARGET=""
PREVIOUS_IMAGE=""

QUADLET_CHANGED=0
SYMLINK_CHANGED=0
DEPLOYMENT_COMMITTED=0

log() {
    printf '[deploy] %s\n' "$*"
}

cleanup() {
    if [[ -n "$STAGING_DIR" && -d "$STAGING_DIR" ]]; then
        rm -rf -- "$STAGING_DIR"
    fi

    if [[ -n "$QUADLET_BACKUP" && -f "$QUADLET_BACKUP" ]]; then
        rm -f -- "$QUADLET_BACKUP"
    fi

    if [[ -n "$NEW_LINK" && -L "$NEW_LINK" ]]; then
        rm -f -- "$NEW_LINK"
    fi
}

rollback() {
    log "Deployment failed. Attempting rollback..."

    set +e

    if [[ "$SYMLINK_CHANGED" -eq 1 ]]; then
        if [[ -n "$PREVIOUS_TARGET" && -d "$PREVIOUS_TARGET" ]]; then
            local rollback_link="${WEB_ROOT}/.current-rollback-$$"

            ln -s "$PREVIOUS_TARGET" "$rollback_link"
            mv -Tf "$rollback_link" "$CURRENT_LINK"

            log "Restored previous static release."
        else
            rm -f "$CURRENT_LINK"
            log "Removed new static symlink; no previous release existed."
        fi
    fi

    if [[ "$QUADLET_CHANGED" -eq 1 ]]; then
        if [[ -n "$QUADLET_BACKUP" && -f "$QUADLET_BACKUP" ]]; then
            cp -p "$QUADLET_BACKUP" "$QUADLET_FILE"
            systemctl daemon-reload
            systemctl restart "$APP_SERVICE"

            log "Restored previous application configuration."
        else
            log "WARNING: Quadlet backup unavailable; configuration could not be restored."
        fi
    fi

    if [[ -n "$PREVIOUS_IMAGE" ]]; then
        if systemctl is-active --quiet "$APP_SERVICE" &&
           curl --fail --silent --output /dev/null \
               --max-time 5 "$HEALTH_URL"; then
            log "Application responds successfully after rollback."
        else
            log "WARNING: Application did not pass the rollback smoke test."
        fi
    fi

    set -e
}

on_exit() {
    local status=$?

    if [[ "$status" -ne 0 && "$DEPLOYMENT_COMMITTED" -ne 1 ]]; then
        rollback
    fi

    cleanup
    exit "$status"
}

trap on_exit EXIT

# ---------------------------------------------------------------------------
# Discover current deployment
# ---------------------------------------------------------------------------

if [[ -e "$CURRENT_LINK" && ! -L "$CURRENT_LINK" ]]; then
    echo "Current release path exists but is not a symlink." >&2
    exit 1
fi

if [[ -L "$CURRENT_LINK" ]]; then
    PREVIOUS_TARGET="$(readlink -f "$CURRENT_LINK" || true)"

    if [[ -z "$PREVIOUS_TARGET" || ! -d "$PREVIOUS_TARGET" ]]; then
        echo "Current release symlink is broken." >&2
        exit 1
    fi

    if [[ "$PREVIOUS_TARGET" != "$RELEASES_DIR/"* ]]; then
        echo "Current release points outside the releases directory." >&2
        exit 1
    fi
fi

mapfile -t IMAGE_ENTRIES < <(
    awk '/^Image=/{print substr($0, 7)}' "$QUADLET_FILE"
)

if [[ "${#IMAGE_ENTRIES[@]}" -ne 1 || -z "${IMAGE_ENTRIES[0]}" ]]; then
    echo "Expected exactly one non-empty Image= entry in Quadlet file." >&2
    exit 1
fi

PREVIOUS_IMAGE="${IMAGE_ENTRIES[0]}"

log "Deploying ${RELEASE_NAME}"
log "Previous image: ${PREVIOUS_IMAGE}"
log "Previous static release: ${PREVIOUS_TARGET:-none}"

install -d -m 0755 "$RELEASES_DIR"

# ---------------------------------------------------------------------------
# Validate or stage static release
# ---------------------------------------------------------------------------

if [[ -e "$RELEASE_DIR" || -L "$RELEASE_DIR" ]]; then
    if [[ ! -d "$RELEASE_DIR" ||
          ! -f "${RELEASE_DIR}/.release-complete" ]]; then
        echo "An incomplete or invalid release already exists: $RELEASE_DIR" >&2
        echo "Inspect it manually before retrying." >&2
        exit 1
    fi

    if [[ "$(cat "${RELEASE_DIR}/.release-complete")" != "$SHA" ||
          ! -s "${RELEASE_DIR}/static/Vite/.vite/manifest.json" ]]; then
        echo "Existing release failed its integrity checks." >&2
        exit 1
    fi

    log "Reusing previously completed static release."

else
    STAGING_DIR="$(mktemp -d "${RELEASES_DIR}/.staging-${SHA}.XXXXXX")"

    DOWNLOAD_DIR="${STAGING_DIR}/download"
    FINAL_STATIC_DIR="${STAGING_DIR}/static"

    install -d -m 0755 "$DOWNLOAD_DIR" "$FINAL_STATIC_DIR"

    log "Downloading new static assets from S3..."

    aws s3 sync \
        "$S3_PREFIX" \
        "${DOWNLOAD_DIR}/" \
        --region "$AWS_REGION"

    [[ -s "${DOWNLOAD_DIR}/Vite/.vite/manifest.json" ]] || {
        echo "Downloaded release has no Vite manifest." >&2
        exit 1
    }

    # Preserve old Vite bundles for browsers holding previous HTML.
    if [[ -n "$PREVIOUS_TARGET" &&
          -d "${PREVIOUS_TARGET}/static/Vite" ]]; then

        log "Preserving previous Vite assets..."

        install -d -m 0755 "${FINAL_STATIC_DIR}/Vite"

        cp -a \
            "${PREVIOUS_TARGET}/static/Vite/." \
            "${FINAL_STATIC_DIR}/Vite/"
    fi

    # Overlay new assets. New files replace files with matching names.
    cp -a "${DOWNLOAD_DIR}/." "${FINAL_STATIC_DIR}/"

    [[ -s "${FINAL_STATIC_DIR}/Vite/.vite/manifest.json" ]] || {
        echo "Final static release has no Vite manifest." >&2
        exit 1
    }

    rm -rf -- "$DOWNLOAD_DIR"
    DOWNLOAD_DIR=""

    printf '%s\n' "$SHA" > "${STAGING_DIR}/.release-complete"

    restorecon -RF "$STAGING_DIR"

    # Staging and releases share a filesystem, allowing an atomic rename.
    mv "$STAGING_DIR" "$RELEASE_DIR"
    STAGING_DIR=""

    log "Static release prepared."
fi

# ---------------------------------------------------------------------------
# Pull matching application image
# ---------------------------------------------------------------------------

log "Pulling ${NEW_IMAGE}..."

podman pull \
    --authfile "$REGISTRY_AUTH_FILE" \
    "$NEW_IMAGE"

# ---------------------------------------------------------------------------
# Back up and update Quadlet
# ---------------------------------------------------------------------------

QUADLET_BACKUP="$(mktemp)"
cp -p "$QUADLET_FILE" "$QUADLET_BACKUP"

# Set this before modifying the file so rollback is attempted if sed fails.
QUADLET_CHANGED=1

sed -i "s|^Image=.*$|Image=${NEW_IMAGE}|" "$QUADLET_FILE"

systemctl daemon-reload

# ---------------------------------------------------------------------------
# Activate static release and restart application
# ---------------------------------------------------------------------------

NEW_LINK="${WEB_ROOT}/.current-${SHA}-$$"

ln -s "$RELEASE_DIR" "$NEW_LINK"
mv -Tf "$NEW_LINK" "$CURRENT_LINK"
NEW_LINK=""

SYMLINK_CHANGED=1

log "Activated ${RELEASE_NAME}."

systemctl restart "$APP_SERVICE"

# ---------------------------------------------------------------------------
# Smoke test
# ---------------------------------------------------------------------------

log "Waiting for application to respond..."

APP_READY=0

for ((attempt = 1; attempt <= 30; attempt++)); do
    if systemctl is-active --quiet "$APP_SERVICE" &&
       curl --fail --silent --output /dev/null \
           --max-time 5 "$HEALTH_URL"; then
        APP_READY=1
        break
    fi

    sleep 2
done

[[ "$APP_READY" -eq 1 ]] || {
    echo "Application failed its HTTP smoke test." >&2
    exit 1
}

[[ -s "${CURRENT_LINK}/static/Vite/.vite/manifest.json" ]] || {
    echo "Activated static release has no Vite manifest." >&2
    exit 1
}

# ---------------------------------------------------------------------------
# Commit
# ---------------------------------------------------------------------------

DEPLOYMENT_COMMITTED=1

log "Deployment successful."
log "Image: ${NEW_IMAGE}"
log "Static release: ${RELEASE_DIR}"
