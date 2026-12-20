#!/usr/bin/env bash
set -Eeuo pipefail

TARGET_ENVIRONMENT="${1:-staging}"
case "$TARGET_ENVIRONMENT" in staging|production|all) ;; *) echo 'usage: install-traefik.sh staging|production|all' >&2; exit 2 ;; esac
: "${MAXUP_TRAEFIK_DYNAMIC_DIR:?set MAXUP_TRAEFIK_DYNAMIC_DIR to the existing Traefik file-provider directory}"
REPO_DIR="$(cd -- "$(dirname -- "$0")/../.." && pwd)"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
install -d -m 755 "$MAXUP_TRAEFIK_DYNAMIC_DIR"
install -m 644 "$REPO_DIR/deploy/traefik/maxup-authelia.yml" "$MAXUP_TRAEFIK_DYNAMIC_DIR/maxup-authelia.yml"
if [ "$TARGET_ENVIRONMENT" = staging ] || [ "$TARGET_ENVIRONMENT" = all ]; then
  : "${MAXUP_STAGING_DOMAIN:?set MAXUP_STAGING_DOMAIN for Staging}"
  sed "s/__MAXUP_STAGING_DOMAIN__/${MAXUP_STAGING_DOMAIN}/g" "$REPO_DIR/deploy/traefik/maxup-staging.yml" > "$TMP_DIR/maxup-staging.yml"
  install -m 644 "$TMP_DIR/maxup-staging.yml" "$MAXUP_TRAEFIK_DYNAMIC_DIR/maxup-staging.yml"
fi
if [ "$TARGET_ENVIRONMENT" = production ] || [ "$TARGET_ENVIRONMENT" = all ]; then
  : "${MAXUP_PRODUCTION_DOMAIN:?set MAXUP_PRODUCTION_DOMAIN for Production}"
  sed "s/__MAXUP_PRODUCTION_DOMAIN__/${MAXUP_PRODUCTION_DOMAIN}/g" "$REPO_DIR/deploy/traefik/maxup-production.yml" > "$TMP_DIR/maxup-production.yml"
  install -m 644 "$TMP_DIR/maxup-production.yml" "$MAXUP_TRAEFIK_DYNAMIC_DIR/maxup-production.yml"
fi
echo "Traefik ${TARGET_ENVIRONMENT} files installed; reload the existing Traefik file provider according to its current configuration."
