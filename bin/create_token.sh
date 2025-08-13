#!/bin/bash

# Ensure the .env file is sourced
set -a
source ./.env
set +a
mkdir -p ~/var/dbstack
# Call the Python server to create a JWT token
curl -k -X POST https://dbstack1.axcallai.com:6080/pgrestauth/login -H "Content-Type: application/json" -H "Authorization: Token ${AUTHSERVER_SECRET}" -d '{"role": "dbuser"}' -o ~/var/dbstack/postgrest.jwt.token

echo Token cerated in ~/var/dbstack/postgrest.jwt.token
