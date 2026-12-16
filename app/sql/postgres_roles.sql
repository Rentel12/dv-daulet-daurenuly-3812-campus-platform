SET password_encryption = 'scram-sha-256';
SELECT 'CREATE ROLE app_rw LOGIN' WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname='app_rw') \gexec
SELECT 'CREATE ROLE app_ro LOGIN' WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname='app_ro') \gexec
ALTER ROLE app_rw PASSWORD :'rw';
ALTER ROLE app_ro PASSWORD :'ro';
REVOKE CREATE ON SCHEMA public FROM PUBLIC;
REVOKE ALL ON DATABASE campus FROM PUBLIC;
GRANT CONNECT ON DATABASE campus TO app_rw,app_ro;
CREATE TABLE IF NOT EXISTS items (
 id serial PRIMARY KEY, title varchar(200) NOT NULL, description text NOT NULL,
 created_at timestamp NOT NULL, attachment_key varchar(300),
 attachment_name varchar(200), attachment_type varchar(100)
);
GRANT USAGE ON SCHEMA public TO app_rw, app_ro;
GRANT SELECT,INSERT,UPDATE,DELETE ON items TO app_rw;
GRANT USAGE ON SEQUENCE items_id_seq TO app_rw;
GRANT SELECT ON items TO app_ro;
GRANT pg_monitor TO app_ro;
