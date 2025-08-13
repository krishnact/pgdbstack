Pre-requisites:

You must have cloudflare API token and A recrod created for the server that you want to use.

Step 1) Creating required files:
```
./bin/createArtifacts.sh
```

Step 2) Run docker comose
```
docker compose up -d
```

Step 3) Watch the logs
```
docker compose logs -f 
#or
docker compose logs -f caddy

```





Access pgadmin 
```
https://dbstack1.axcallai.com:6080/pgadmin/
```
Use the username and password from .env file. Look for PGADMIN_.

Then add the postgresql server using:
```
hostname postgres
username postgres
password POSTGRES_PASSWORD from .env file 




