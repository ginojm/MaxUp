#!/usr/bin/env bash
set -Eeuo pipefail

: "${MAXUP_TRAEFIK_DYNAMIC_DIR:?set MAXUP_TRAEFIK_DYNAMIC_DIR to the existing Traefik file-provider directory}"
: "${MAXUP_STAGING_DOMAIN:?set MAXUP_STAGING_DOMAIN}"
: "${MAXUP_PRODUCTION_DOMAIN:?set MAXUP_PRODUCTION_DOMAIN}"
REPO_DIR="$(cd -- "$(dirname -- "$0")/../.." && pwd)"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
sed "s/__MAXUP_STAGING_DOMAIN__/${MAXUP_STAGING_DOMAIN}/g" "$REPO_DIR/deploy/traefik/maxup-staging.yml" > "$TMP_DIR/maxup-staging.yml"
sed "s/__MAXUP_PRODUCTION_DOMAIN__/${MAXUP_PRODUCTION_DOMAIN}/g" "$REPO_DIR/deploy/traefik/maxup-production.yml" > "$TMP_DIR/maxup-production.yml"
install -d -m 755 "$MAXUP_TRAEFIK_DYNAMIC_DIR"
install -m 644 "$TMP_DIR/maxup-staging.yml" "$MAXUP_TRAEFIK_DYNAMIC_DIR/maxup-staging.yml"
install -m 644 "$TMP_DIR/maxup-production.yml" "$MAXUP_TRAEFIK_DYNAMIC_DIR/maxup-production.yml"
install -m 644 "$REPO_DIR/deploy/traefik/maxup-authelia.yml" "$MAXUP_TRAEFIK_DYNAMIC_DIR/maxup-authelia.yml"
echo 'Traefik files installed; reload the existing Traefik file provider according to its current configuration.'
