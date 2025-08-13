create role authenticator noinherit login password 'seuwnw32nna8';
create role dbuser nologin;
grant dbuser to authenticator;

grant usage on schema public to dbuser;
-- GRANT SELECT ON ALL TABLES IN SCHEMA public TO dbuser;
ALTER DEFAULT PRIVILEGES
    FOR ROLE postgres -- For tables created BY app_user
    IN SCHEMA public  -- In the public schema
    GRANT SELECT ON TABLES TO dbuser;
	
-- GRANT USAGE ON ALL SEQUENCES IN SCHEMA public TO dbuser;	
ALTER DEFAULT PRIVILEGES
    FOR ROLE postgres
    IN SCHEMA public
    GRANT USAGE ON SEQUENCES TO dbuser; -- Or whichever role needs it	

--GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA public TO dbuser;
ALTER DEFAULT PRIVILEGES
    FOR ROLE postgres
    IN SCHEMA public
    GRANT EXECUTE ON FUNCTIONS TO dbuser;	

