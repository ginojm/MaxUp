#!/usr/bin/env bash
set -Eeuo pipefail

MAXUP_ENVIRONMENT="${1:?environment is required}"
MAXUP_ROOT="/opt/projects/maxup/${MAXUP_ENVIRONMENT}"
MAXUP_COMPOSE_FILE="${MAXUP_ROOT}/compose.yml"
MAXUP_ENV_FILE="${MAXUP_ROOT}/.env"
MAXUP_RELEASES="${MAXUP_ROOT}/releases"
MAXUP_BACKUP_DIR="${MAXUP_ROOT}/backups"
MAXUP_LOG_DIR="${MAXUP_ROOT}/deployment-logs"
MAXUP_LOCK_FILE="${MAXUP_ROOT}/.deploy.lock"
MAXUP_AUTO_FILE="${MAXUP_ROOT}/AUTO"

die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }
log() { printf '%s [%s] %s\n' "$(date -u +%FT%TZ)" "$MAXUP_ENVIRONMENT" "$*" | tee -a "${MAXUP_LOG_DIR}/deploy.log"; }

[ "$(id -u)" -eq 0 ] || die "this command must run as root"
[ -r "$MAXUP_ENV_FILE" ] || die "missing ${MAXUP_ENV_FILE}"
[ -r "$MAXUP_COMPOSE_FILE" ] || die "missing ${MAXUP_COMPOSE_FILE}"

set -a
. "$MAXUP_ENV_FILE"
set +a
MAXUP_RELEASES="${MAXUP_RELEASES:-${MAXUP_ROOT}/releases}"
MAXUP_BACKUP_DIR="${MAXUP_BACKUP_DIR:-${MAXUP_ROOT}/backups}"
MAXUP_LOG_DIR="${MAXUP_LOG_DIR:-${MAXUP_ROOT}/deployment-logs}"

if [ "${MAXUP_REQUIRE_AUTO:-1}" = 1 ]; then
  [ -f "$MAXUP_AUTO_FILE" ] || die "automatic deployment is disabled"
  grep -qx 'enabled' "$MAXUP_AUTO_FILE" || die "automatic deployment is disabled"
fi

mkdir -p "$MAXUP_RELEASES" "$MAXUP_BACKUP_DIR" "$MAXUP_LOG_DIR"
chmod 700 "$MAXUP_ROOT" "$MAXUP_RELEASES" "$MAXUP_BACKUP_DIR" "$MAXUP_LOG_DIR"
if [ "${MAXUP_SKIP_LOCK:-0}" != 1 ]; then
  exec 9>"$MAXUP_LOCK_FILE"
  flock -n 9 || die "another deployment is already running"
fi

compose() { docker compose --env-file "$MAXUP_ENV_FILE" -f "$MAXUP_COMPOSE_FILE" "$@"; }
schema_fingerprint() {
  compose exec -T db psql -U maxup -d maxup -Atqc \
    "SELECT COALESCE(string_agg(version || ':' || checksum, ',' ORDER BY version), '') FROM schema_migrations" \
    | sha256sum | awk '{print $1}'
}
set_digest() {
  local digest="$1" tmp
  [[ "$digest" =~ ^sha256:[0-9a-f]{64}$ ]] || die "invalid image digest"
  tmp="$(mktemp "${MAXUP_ENV_FILE}.XXXXXX")"
  awk -v digest="$digest" '
    BEGIN { replaced=0 }
    /^MAXUP_IMAGE_DIGEST=/ { print "MAXUP_IMAGE_DIGEST=" digest; replaced=1; next }
    { print }
    END { if (!replaced) print "MAXUP_IMAGE_DIGEST=" digest }
  ' "$MAXUP_ENV_FILE" > "$tmp"
  chmod 600 "$tmp"
  mv "$tmp" "$MAXUP_ENV_FILE"
}
healthcheck() {
  compose ps --status running app >/dev/null || die "app is not running"
  status="$(docker inspect --format '{{.State.Health.Status}}' "${MAXUP_APP_CONTAINER}")"
  [ "$status" = healthy ] || die "app healthcheck status: ${status}"
  public_status="$(curl --silent --show-error --retry 10 --retry-delay 2 --output /dev/null --write-out '%{http_code}' "https://${MAXUP_DOMAIN}/api/health")"
  if [ "$MAXUP_ENVIRONMENT" = staging ]; then
    case "$public_status" in 2??|3??|401) ;; *) die "unexpected HTTPS status: ${public_status}" ;; esac
  else
    [[ "$public_status" =~ ^2[0-9][0-9]$ ]] || die "unexpected HTTPS status: ${public_status}"
  fi
}
