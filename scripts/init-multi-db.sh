#!/bin/bash
set -e

for db in directus keycloak gitea; do
  echo "Création de la base : $db"
  psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" <<-EOSQL
    CREATE DATABASE $db;
    GRANT ALL PRIVILEGES ON DATABASE $db TO $POSTGRES_USER;
EOSQL
done

echo "=== Toutes les bases ont été créées ==="