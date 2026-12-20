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
case "$MAXUP_ENVIRONMENT" in staging|production) ;; *) die "invalid environment" ;; esac
! grep -q 'REPLACE_' "$MAXUP_ENV_FILE" || die 'configuration contains a REPLACE_* placeholder'
required_vars=(MAXUP_IMAGE_REPOSITORY MAXUP_DOMAIN POSTGRES_ADMIN_USER POSTGRES_ADMIN_PASSWORD POSTGRES_APP_USER POSTGRES_APP_PASSWORD RESTIC_WRAPPER RESTIC_CREDENTIALS_FILE RESTIC_PASSWORD_FILE SMTP_HOST SMTP_PORT SMTP_SECURE SMTP_FROM INQUIRY_RECIPIENT)
for variable in "${required_vars[@]}"; do
  [ -n "${!variable:-}" ] || die "missing ${variable}"
  [[ "${!variable}" != *REPLACE_* ]] || die "${variable} contains a REPLACE_* placeholder"
done
[ "$MAXUP_IMAGE_REPOSITORY" = 'ghcr.io/ginojm/maxup' ] || die 'MAXUP_IMAGE_REPOSITORY must be ghcr.io/ginojm/maxup'
case "$MAXUP_ENVIRONMENT:$RESTIC_WRAPPER:$RESTIC_CREDENTIALS_FILE" in
  staging:/usr/local/sbin/maxup-staging-restic:/etc/restic/maxup-staging/credentials|production:/usr/local/sbin/maxup-production-restic:/etc/restic/maxup-production/credentials) ;;
  *) die 'Restic wrapper or credentials path does not match the environment' ;;
esac
if [ "$MAXUP_ENVIRONMENT" = staging ]; then
  [ "${RESTIC_REPOSITORY:-}" = 's3:https://s3.eu-west-par.io.cloud.ovh.net/ginot-maxup-staging-backups' ] || die 'invalid Staging Restic repository'
else
  [ "${RESTIC_REPOSITORY_FILE:-}" = '/etc/restic/maxup-production/repository' ] || die 'invalid Production Restic repository file'
fi
[ "$POSTGRES_ADMIN_USER" != "$POSTGRES_APP_USER" ] || die 'PostgreSQL admin and application users must differ'
[[ "$POSTGRES_ADMIN_USER" =~ ^[a-z_][a-z0-9_]*$ ]] || die 'invalid PostgreSQL admin username'
[[ "$POSTGRES_APP_USER" =~ ^[a-z_][a-z0-9_]*$ ]] || die 'invalid PostgreSQL application username'
[ "$POSTGRES_ADMIN_PASSWORD" != "$POSTGRES_APP_PASSWORD" ] || die 'PostgreSQL admin and application passwords must differ'
case "$POSTGRES_ADMIN_PASSWORD:$POSTGRES_APP_PASSWORD" in *maxup_local*|*password*|*changeme*) die 'default or weak PostgreSQL password detected' ;; esac
case "$MAXUP_ENVIRONMENT:$RESTIC_PASSWORD_FILE" in
  staging:/opt/projects/maxup/staging/secrets/restic-password|production:/opt/projects/maxup/production/secrets/restic-password) ;;
  *) die 'RESTIC_PASSWORD_FILE must be unique to the MaxUp environment' ;;
esac
[ "$SMTP_SECURE" = true ] || [ "$SMTP_SECURE" = false ] || die 'SMTP_SECURE must be true or false'
if [ "$MAXUP_ENVIRONMENT" = staging ]; then
  [ "$SMTP_HOST" = mailpit ] || die 'Staging SMTP_HOST must be mailpit'
else
  [ "$SMTP_HOST" != mailpit ] || die 'Production must not use Mailpit'
fi
[ -x "$RESTIC_WRAPPER" ] || die "missing Restic wrapper: $RESTIC_WRAPPER"
[ "$(stat -c '%u:%g' "$RESTIC_WRAPPER")" = '0:0' ] || die 'Restic wrapper must be root:root'
[ "$(stat -c '%a' "$RESTIC_WRAPPER")" = 750 ] || die 'Restic wrapper must be mode 750'
[ -f "$RESTIC_CREDENTIALS_FILE" ] || die "missing Restic credentials: $RESTIC_CREDENTIALS_FILE"
[ "$(stat -c '%u:%g' "$RESTIC_CREDENTIALS_FILE")" = '0:0' ] || die 'Restic credentials must be root:root'
[ "$(stat -c '%a' "$RESTIC_CREDENTIALS_FILE")" = 600 ] || die 'Restic credentials must be mode 600'
[ -f "$RESTIC_PASSWORD_FILE" ] || die "missing Restic password file: $RESTIC_PASSWORD_FILE"
[ "$(stat -c '%u:%g' "$RESTIC_PASSWORD_FILE")" = '0:0' ] || die 'Restic password must be root:root'
[ "$(stat -c '%a' "$RESTIC_PASSWORD_FILE")" = 600 ] || die 'Restic password must be mode 600'
if [ "$MAXUP_ENVIRONMENT" = production ]; then
  [ -f "${RESTIC_REPOSITORY_FILE}" ] || die "missing Production Restic repository file: ${RESTIC_REPOSITORY_FILE}"
  [ "$(stat -c '%u:%g' "${RESTIC_REPOSITORY_FILE}")" = '0:0' ] || die 'Production Restic repository must be root:root'
  [ "$(stat -c '%a' "${RESTIC_REPOSITORY_FILE}")" = 600 ] || die 'Production Restic repository must be mode 600'
fi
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
verify_image_digest() {
  local digest="$1" expected configured actual
  [[ "$digest" =~ ^sha256:[0-9a-f]{64}$ ]] || die "invalid image digest"
  expected="${MAXUP_IMAGE_REPOSITORY}@${digest}"
  configured="$(compose config --images | grep -Fx "$expected" || true)"
  [ "$configured" = "$expected" ] || die "Compose image does not match requested digest: ${expected}"
  docker image inspect "$expected" >/dev/null || die "requested image digest is not present locally: ${expected}"
  if docker inspect "$MAXUP_APP_CONTAINER" >/dev/null 2>&1; then
    actual="$(docker inspect --format '{{.Config.Image}}' "$MAXUP_APP_CONTAINER")"
    [ "$actual" = "$expected" ] || die "running app image does not match requested digest: ${actual}"
  fi
}
schema_fingerprint() {
  compose exec -T -e "PGPASSWORD=${POSTGRES_APP_PASSWORD}" db psql -U "${POSTGRES_APP_USER}" -d maxup -Atqc \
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
  export MAXUP_IMAGE_DIGEST="$digest"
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
