#!/bin/bash
#rm -rf Caddyfile   Dockerfile.caddy  create_token.py     init.sql  storage Dockerfile  docker-compose.yml  ssl

if [ ! -f storage/doDeletei.flag ];
then
    echo Create a file named storage/doDeletei.flag to rcreate the files. 
    exit 6
else
    rm storage/doDeletei.flag
fi

rm -r storage/*
rm Caddyfile         Dockerfile.postgres  docker-compose.yml  Dockerfile.caddy  Dockerfile.python    
