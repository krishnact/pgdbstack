# pgdbstack

## How to add new database?

### Create a database (lets say 'appdb') and give rights to 

#### How to create user for Postgrest and give it right to all tables/schemas/functions?
```sql
CREATE DATABASE appdb;
COMMENT ON DATABASE appdb IS 'appdb Database';

-- If these are not executed earlear do it now.
create role anon nologin;
create role service_role nologin;
create role authenticated login password 'dsai9938yhi';
grant anon to authenticated;
grant service_role to authenticated;

-- Now database specific part.
grant usage on schema public to service_role;

-- Grant rights to existing tables/schemas/functions.
GRANT SELECT ON ALL TABLES IN SCHEMA public TO service_role;
GRANT USAGE ON ALL SEQUENCES IN SCHEMA public TO service_role;	
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA public TO service_role;

-- Grant rights to future tables/schemas/functions.
ALTER DEFAULT PRIVILEGES
    FOR ROLE postgres -- For tables created BY app_user
    IN SCHEMA public  -- In the public schema
    GRANT SELECT ON TABLES TO service_role;
	
ALTER DEFAULT PRIVILEGES
    FOR ROLE postgres
    IN SCHEMA public
    GRANT USAGE ON SEQUENCES TO service_role; -- Or whichever role needs it	

ALTER DEFAULT PRIVILEGES
    FOR ROLE postgres
    IN SCHEMA public
    GRANT EXECUTE ON FUNCTIONS TO service_role;	
	
-- Create sample table to test
create table public.todos (
  id serial primary key,
  done boolean not null default false,
  task text not null,
  due timestamptz
);

insert into public.todos (task) values
  ('finish tutorial 0'), ('pat self on back');
  
```

### Add a new instance of postgrest in docker-compose.override.yml

```
services:
  postgrest_appdb:
    image: postgrest/postgrest:latest
    container_name: postgrest_appdb
    environment:
      PGRST_DB_URI: "postgres://${POSTGRES_USER}:${POSTGRES_PASSWORD}@/appdb?host=postgres&port=5432"
      PGRST_JWT_SECRET: ${JWT_SECRET_KEY}

    depends_on:
      - postgres
    ports:
      - 3000:3000
    networks:
      - backend
```
### Add this section in Caddyfile.
```
    # Forward /db/appdb to postgrest_appdb
    handle_path /db/appdb/* {
        reverse_proxy postgrest_appdb:3000
    }

```

### start services
```
docker compose up -d
docker compose restart caddy
```

### Test
```
./bin/example_select.sh appdb
```

You should see output like shown below:
```
[{"id":1,"done":false,"task":"finish tutorial 0","due":null},
 {"id":2,"done":false,"task":"pat self on back","due":null}]
``` 

### How to create a new user?
```sql
CREATE ROLE appuser1 WITH
	LOGIN
	NOSUPERUSER
	NOCREATEDB
	NOCREATEROLE
	INHERIT
	REPLICATION
	BYPASSRLS
	CONNECTION LIMIT -1
	PASSWORD 'xxxxxx';
COMMENT ON ROLE appuser IS 'User1 for App';
```

