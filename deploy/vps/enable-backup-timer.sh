#!/usr/bin/env bash
set -Eeuo pipefail

ENVIRONMENT="${1:?usage: enable-backup-timer.sh staging|production}"
case "$ENVIRONMENT" in staging|production) ;; *) echo 'environment must be staging or production' >&2; exit 2 ;; esac

CHECK="/usr/local/sbin/maxup-${ENVIRONMENT}-check"
TIMER="maxup-${ENVIRONMENT}-backup.timer"
[ -x "$CHECK" ] || { echo "missing preflight command: $CHECK" >&2; exit 1; }
"$CHECK"
systemctl enable --now "$TIMER"
systemctl is-enabled "$TIMER" >/dev/null
systemctl is-active "$TIMER" >/dev/null
echo "Enabled ${TIMER} after successful preflight."
