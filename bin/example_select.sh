#!/bin/bash
set -a
source ./.env
set +a
export TOKEN=$(cat ~/var/dbstack/postgrest.jwt.token | grep access_token | cut -f 4 -d '"')

POSTGRES_DB=${$1:sample07}
URL=https://${DOMAIN_NAME}:${CADDY_PORT}
curl  ${URL}/db/$POSTGRES_DB/books -H "Authorization: Bearer $TOKEN"   

