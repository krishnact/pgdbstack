#!/bin/bash

# Ensure the .env file is sourced
set -a
source ./.env
set +a

# Get JWT token and verify its validity
curl -X POST https://dbstack1.axcallai.com:6080/pgrestauth/verify -H "Content-Type: application/json" -d @$1 
