#!/usr/bin/env bash
set -Eeuo pipefail

ENVIRONMENT="${1:?usage: install.sh staging|production}"
case "$ENVIRONMENT" in staging|production) ;; *) echo 'environment must be staging or production' >&2; exit 2 ;; esac
DEPLOY_USER="maxup-${ENVIRONMENT}-deploy"
id "$DEPLOY_USER" >/dev/null 2>&1 || { echo "missing existing user: $DEPLOY_USER" >&2; exit 1; }
REPO_DIR="$(cd -- "$(dirname -- "$0")/../.." && pwd)"
ROOT="/opt/projects/maxup/${ENVIRONMENT}"

install -d -m 700 "$ROOT" "$ROOT/releases" "$ROOT/backups" "$ROOT/deployment-logs" "$ROOT/secrets"
install -d -m 700 "$ROOT/database"
install -m 640 "$REPO_DIR/deploy/compose/compose.yml" "$ROOT/compose.yml"
install -m 755 "$REPO_DIR/deploy/compose/database/001-create-app-user.sh" "$ROOT/database/001-create-app-user.sh"
chown root:root "$ROOT/compose.yml" "$ROOT/database/001-create-app-user.sh"
chmod 640 "$ROOT/compose.yml"
chmod 755 "$ROOT/database/001-create-app-user.sh"
install -d -m 755 /usr/local/lib
install -m 644 "$REPO_DIR/deploy/lib/maxup-common.sh" /usr/local/lib/maxup-common.sh
if [ ! -e "$ROOT/.env" ]; then
  install -m 600 "$REPO_DIR/deploy/env/${ENVIRONMENT}.env.example" "$ROOT/.env"
  echo "Edit $ROOT/.env before enabling AUTO" >&2
fi
chown root:root "$ROOT/.env"
chmod 600 "$ROOT/.env"
install -m 755 "$REPO_DIR"/deploy/bin/* /usr/local/sbin/
install -m 755 "$REPO_DIR/deploy/vps/maxup-ssh-gateway" /usr/local/sbin/maxup-ssh-gateway
install -o root -g root -m 440 "$REPO_DIR/deploy/vps/maxup-sudoers" /etc/sudoers.d/maxup-maxup
visudo -cf /etc/sudoers.d/maxup-maxup
install -o root -g root -m 644 "$REPO_DIR/deploy/systemd/maxup-${ENVIRONMENT}-backup.service" "/etc/systemd/system/maxup-${ENVIRONMENT}-backup.service"
install -o root -g root -m 644 "$REPO_DIR/deploy/systemd/maxup-${ENVIRONMENT}-backup.timer" "/etc/systemd/system/maxup-${ENVIRONMENT}-backup.timer"
systemctl daemon-reload
systemctl enable --now "maxup-${ENVIRONMENT}-backup.timer"
if [ "$ENVIRONMENT" = production ]; then
  docker network inspect maxup-production-proxy >/dev/null 2>&1 || docker network create maxup-production-proxy
  docker network connect maxup-production-proxy ginot-traefik 2>/dev/null || true
else
  docker network inspect ginot-proxy >/dev/null
fi
if [ ! -e "$ROOT/AUTO" ] && [ ! -e "$ROOT/AUTO.disabled" ]; then
  printf 'disabled\n' > "$ROOT/AUTO.disabled"
  chmod 600 "$ROOT/AUTO.disabled"
fi
echo "Installed MaxUp ${ENVIRONMENT} in ${ROOT}; configure secrets, then create AUTO with only 'enabled'."
