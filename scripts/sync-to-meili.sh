#!/bin/bash
# Synchronise les contenus de Directus vers Meilisearch

DIRECTUS_URL="http://localhost:8055"
MEILI_URL="http://localhost:7700"
MEILI_KEY="masterKey123"

echo "Synchro des vidéos..."
curl -s "${DIRECTUS_URL}/items/videos?fields=id,title,description,genre,duration,status,thumbnail" | \
  jq '.data' | \
  curl -s -X POST "${MEILI_URL}/indexes/videos/documents" \
    -H "Content-Type: application/json" \
    -H "Authorization: Bearer ${MEILI_KEY}" \
    --data-binary @-

echo "Synchro des ebooks..."
curl -s "${DIRECTUS_URL}/items/ebooks?fields=id,title,description,author,genre,status,thumbnail" | \
  jq '.data' | \
  curl -s -X POST "${MEILI_URL}/indexes/ebooks/documents" \
    -H "Content-Type: application/json" \
    -H "Authorization: Bearer ${MEILI_KEY}" \
    --data-binary @-

echo "=== Synchronisation terminée ==="