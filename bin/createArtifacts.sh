#!/bin/bash


if [ ! -f storage/doDeletei.flag ];
then 
    echo Create a file named storage/doDeletei.flag to rcreate the files. 
    exit 6
else
    rm storage/doDeletei.flag
fi

if [ -z ${DOMAIN_NAME} ]
then
    echo Host FQDN not specified. Please define DOMAIN_NAME. 
    echo Example: dbstack.monimee.com, also make sure that this name has an 'A' record provisioned in your DNS. 
    echo Caddy included in this stack supports only Cloudflare DNS provider. Change Dockerfile.caddy if you need another DNS provider. You also may need to add provide specific TOKEN in docker-compose.yml and '.env' file.
    exit 2
fi

if [ -z $CLOUDFLARE_API_TOKEN ]
then
    echo CLOUDFLARE_API_TOKEN not defined
    exit 3
fi

if [ -z $CADDY_EMAIL ]
then
    echo CADDY_EMAIL not defined. Please define this.
    exit 4
fi

if [ -z $CADDY_PORT ]
then
    echo CADDY_PORT not defined. Please define external port that Caddy will listen to.
    exit 5
fi

# Create project directories
mkdir -p ./storage/postgres
mkdir -p ./storage/postgres_init
mkdir -p ./storage/postgrest
mkdir -p ./storage/caddy
mkdir -p ./storage/pgadmin
mkdir -p ./caddy
mkdir -p ./storage/python-jwt-server/data
mkdir -p ./ssl   # Directory for SSL certificates
mkdir -p ./bin   # Directory for bash scripts

COUNTRY=US
STATE=GA
CITY=Duluth
Organization=devops
CADDYPORT=${CADDYPORT:-6080}
EMAIL=${CADDY_EMAIL:-your-email@example.com}
RAND1=$(cat /dev/random  | xxd | head -1 | md5sum | cut -f 1 -d ' ')
RAND2=$(cat /dev/random  | xxd | head -1 | md5sum | cut -f 1 -d ' ')
RAND5=$(cat /dev/random  | xxd | head -1 | md5sum | cut -f 1 -d ' ')
RAND6=$(cat /dev/random  | xxd | head -1 | md5sum | cut -f 1 -d ' ')
POSTGRES_DB=sample07

# Create .env file
cat > ./.env <<EOL
# Domain name
DOMAIN_NAME=${DOMAIN_NAME}
# Postgres Configuration
POSTGRES_USER=postgres
POSTGRES_PASSWORD=$RAND1
POSTGRES_DB=$POSTGRES_DB
POSTGRES_PORT=6432
POSTGRES_HOST=postgres
POSTGRES_SSL=true
POSTGRES_UID=$(id -u)
POSTGRES_GID=$(id -g)

PGADMIN_ADMIN_USER=$EMAIL
PGADMIN_DEFAULT_PASSWORD=$RAND6

# Caddy Configuration
CADDY_PORT=$CADDY_PORT
CADDY_EMAIL=$EMAIL
CLOUDFLARE_API_TOKEN=$CLOUDFLARE_API_TOKEN
# JWT Configuration
JWT_SECRET_KEY=sec_$RAND2
AUTHSERVER_SECRET=sec_$RAND5
EOL

# Generate SSL Certificates (server and root certificates)
echo "Generating SSL certificates..."

# Generate private key and server certificate (self-signed)
openssl genpkey -algorithm RSA -out ./ssl/server.key
openssl req -new -x509 -key ./ssl/server.key -out ./ssl/server.crt -days 365 -subj "/C=$COUNTRY/ST=$STATE/L=$CITY/O=$Organization/CN=localhost"

# Generate a root certificate (for client verification)
openssl req -new -x509 -key ./ssl/server.key -out ./ssl/root.crt -days 365 -subj "/C=$COUNTRY/ST=$STATE/L=$CITY/O=$Organization/CN=RootCA"

# Ensure correct permissions for server key
chmod 600 ./ssl/server.key

# Create Docker Compose file with SSL enabled for PostgreSQL
cat > ./docker-compose.yml <<EOL
version: '3.7'
services:
  # PostgreSQL Service with SSL Configuration
  postgres:
    build:
      context: . # Current directory (where Dockerfile.caddy is)
      dockerfile: Dockerfile.postgres # Specify the Dockerfile name
    container_name: postgres
    environment:
      - POSTGRES_USER=\${POSTGRES_USER}
      - POSTGRES_PASSWORD=\${POSTGRES_PASSWORD}
      - POSTGRES_DB=\${POSTGRES_DB}
    volumes:
      - ./storage/postgres:/var/lib/postgresql/data
      - ./ssl:/etc/ssl  # Mount SSL certificates
      - ./storage/postgres_init:/docker-entrypoint-initdb.d
    ports:
      - "\${POSTGRES_PORT}:5432"
    user: "$(id -u):$(id -g)"
    networks:
      - backend
    command: postgres -c ssl=on -c ssl_cert_file=/etc/ssl/server.crt -c ssl_key_file=/etc/ssl/server.key -c ssl_ca_file=/etc/ssl/root.crt

  # PostgREST Service
  postgrest_${POSTGRES_DB}:
    image: postgrest/postgrest:latest
    container_name: postgrest_${POSTGRES_DB} 
    environment:
      PGRST_DB_URI: "postgres://\${POSTGRES_USER}:\${POSTGRES_PASSWORD}@/\${POSTGRES_DB}?host=postgres&port=5432"
      PGRST_JWT_SECRET: \${JWT_SECRET_KEY}

    depends_on:
      - postgres
    ports:
      - 3000:3000
    networks:
      - backend

  # Caddy Service for reverse proxy and cert management
  caddy:
    build: # Add this build section
      context: . # Current directory (where Dockerfile.caddy is)
      dockerfile: Dockerfile.caddy # Specify the Dockerfile name
      args: # Optional: if you want to pass the Caddy version as a build arg
        CADDY_VERSION: 2.10.0

    container_name: caddy
    environment:
      - CLOUDFLARE_API_TOKEN=${CLOUDFLARE_API_TOKEN}
      - DOMAIN_NAME=${DOMAIN_NAME}
      - CADDY_HOST_HTTPS_PORT=${CADDY_PORT}
      - CADDY_EMAIL=\${CADDY_EMAIL}
    volumes:
      - ./caddy:/data
      - ./Caddyfile:/etc/caddy/Caddyfile
    ports:
      - "\${CADDY_PORT}:\${CADDY_PORT}"
    networks:
      - backend

  # PGAdmin Service
  pgadmin:
    image: dpage/pgadmin4:latest
    container_name: pgadmin
    environment:
      PGADMIN_DEFAULT_EMAIL: \${PGADMIN_ADMIN_USER} 
      PGADMIN_DEFAULT_PASSWORD: \${PGADMIN_DEFAULT_PASSWORD}
      PGADMIN_ROOT_URL: "/pgadmin"
    ports:
      - "8080:80"
    networks:
      - backend

  # Python JWT Server
  python-jwt-server:
    build:
      context: .
      dockerfile: Dockerfile.python
    container_name: python-jwt-server
    environment:
      JWT_SECRET_KEY: \${JWT_SECRET_KEY}
      AUTHSERVER_SECRET: \${AUTHSERVER_SECRET}
    ports:
      - "5000:5000"
    networks:
      - backend
    volumes:
      - ./storage/python-jwt-server:/app

networks:
  backend:
    driver: bridge
EOL


cat > Dockerfile.postgres << EOL
#ARG POSTGRES_UID
#ARG POSTGRES_GID

FROM postgres:latest
# Set the postgres user UID and GID to match your host
#RUN useradd -m postgres
#RUN groupadd postgres
RUN usermod -u $(id -u) postgres
RUN groupmod -g $(id -g) postgres
RUN chown -R $(id -u):$(id -g) /var/lib/postgresql

EOL

# Create Dockerfile for Python JWT Server
cat > ./Dockerfile.python <<EOL
FROM python:3.9-slim

WORKDIR /app

# Install dependencies
RUN pip install flask pyjwt

# Copy the Python script for JWT creation
COPY ./bin/create_token.py /app/create_token.py

# Expose port 5000 for JWT server
EXPOSE 5000

CMD ["python", "create_token.py"]
EOL

cat > Dockerfile.caddy <<EOL
# Dockerfile.caddy
ARG CADDY_VERSION=2.10.0 # Or use 'latest' if you prefer, but a specific version is often better for reproducibility

FROM caddy:\${CADDY_VERSION}-builder AS builder

# This command tells xcaddy (Caddy's build tool) to build Caddy
# with the Cloudflare DNS plugin.
RUN xcaddy build \
    --with github.com/caddy-dns/cloudflare

# Start from the official Caddy image for the runtime environment
FROM caddy:\${CADDY_VERSION}

# Copy the custom-built Caddy binary (with the plugin) from the builder stage
COPY --from=builder /usr/bin/caddy /usr/bin/caddy

EOL


# Create Caddyfile for reverse proxy and cert management
cat > ./Caddyfile <<EOL
$DOMAIN_NAME:$CADDY_PORT {
    # TLS management for Caddy
    tls {
        dns cloudflare {env.CLOUDFLARE_API_TOKEN}
    }

    # Forward /db/${database_name} to PostgREST
    handle_path /db/sample07/* {
        reverse_proxy postgrest_sample07:3000
    }

    # Forward /pgadmin to PGAdmin
    handle_path /pgadmin/* {
        reverse_proxy pgadmin:80 {
            header_up Host {http.request.host}
            header_up X-Real-IP {http.request.remote.host}
            header_up X-Forwarded-For {http.request.remote.host}
            header_up X-Forwarded-Port {http.request.port}
            header_up X-Forwarded-Proto {http.request.scheme}
            header_up X-Script-Name /pgadmin
        }
        header {
            X-Script-Name /pgadmin
            Host {host}
        }
    }

    # Forward /db/api to our API server 
    handle_path /pgrestauth/* {
        reverse_proxy python-jwt-server:5000 {
            header_up Host {http.request.host}
            header_up X-Real-IP {http.request.remote.host}
            header_up X-Forwarded-For {http.request.remote.host}
            header_up X-Forwarded-Port {http.request.port}
            header_up X-Forwarded-Proto {http.request.scheme}
        }
        header {
            X-Script-Name /pgadmin
            Host {host}
        }
    }
    log {
        output stdout
        format json
    }
}

EOL

# Creating SQL file to initialize the sample database
RAND3=$(cat /dev/random  | xxd | head -1 | md5sum | cut -f 1 -d ' ')
RAND4=$(cat /dev/random  | xxd | head -1 | md5sum | cut -f 1 -d ' ')

cat > ./storage/postgres_init/01-init-auth.sh << EOL
#!/bin/sh
set -e

# Append a rule to pg_hba.conf to allow password-based authentication
# for all users from any IP address. scram-sha-256 is the modern standard.
echo "host all all 0.0.0.0/0 scram-sha-256" >> "\$PGDATA/pg_hba.conf"
echo "host all all ::/0 scram-sha-256" >> "\$PGDATA/pg_hba.conf"

EOL

cat > ./storage/postgres_init/05-init.sql <<EOL
-- Create Roles
CREATE ROLE dbadmin WITH LOGIN PASSWORD 'pgq_${RAND3}';
CREATE ROLE dbuser WITH LOGIN PASSWORD 'pgq_${RAND4}';

-- Grant dbadmin role
GRANT dbadmin TO dbadmin;

-- Create tables in sample07 database
CREATE TABLE "user" (
    id SERIAL PRIMARY KEY,
    username TEXT NOT NULL,
    email TEXT NOT NULL
);

CREATE TABLE book (
    id SERIAL PRIMARY KEY,
    title TEXT NOT NULL,
    author_id INTEGER REFERENCES author(id)
);

CREATE TABLE author (
    id SERIAL PRIMARY KEY,
    name TEXT NOT NULL
);

-- Sample data for tables
INSERT INTO author (name) VALUES ('Author A');
INSERT INTO book (title, author_id) VALUES ('Book A', 1);

-- Grant dbuser rights but not the ability to drop tables
GRANT SELECT, INSERT, UPDATE ON ALL TABLES IN SCHEMA public TO dbuser;
REVOKE DELETE, DROP ON ALL TABLES IN SCHEMA public FROM dbuser;
EOL

cp ./bin/create_token.py ./storage/python-jwt-server


echo "SSL certificates generated and Docker Compose setup completed."


