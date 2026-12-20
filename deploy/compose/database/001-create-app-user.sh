#!/bin/sh
set -eu

: "${POSTGRES_APP_USER:?POSTGRES_APP_USER is required}"
: "${POSTGRES_APP_PASSWORD:?POSTGRES_APP_PASSWORD is required}"

escaped_user=$(printf '%s' "$POSTGRES_APP_USER" | sed 's/"/""/g')
escaped_password=$(printf '%s' "$POSTGRES_APP_PASSWORD" | sed "s/'/''/g")
if ! psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" -Atqc \
  "SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = '$POSTGRES_APP_USER'" | grep -qx 1; then
  psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" \
    -c "CREATE ROLE \"$escaped_user\" LOGIN PASSWORD '$escaped_password'"
else
  psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" \
    -c "ALTER ROLE \"$escaped_user\" LOGIN PASSWORD '$escaped_password'"
fi
psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" \
  -c "GRANT CONNECT ON DATABASE \"$POSTGRES_DB\" TO \"$escaped_user\""
psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" \
  -c "GRANT USAGE, CREATE ON SCHEMA public TO \"$escaped_user\""
