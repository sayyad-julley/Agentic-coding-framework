-- PostgreSQL initialization script
-- This script ensures the database exists even if POSTGRES_DB wasn't set correctly on first run
-- It's safe to run multiple times (idempotent)
-- Note: This script uses the default database name. The shell script version uses environment variables.

-- Create database if it doesn't exist
-- Note: This uses a DO block because CREATE DATABASE cannot be executed conditionally in a function
-- Default database name: backstage_plugin_catalog
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_database WHERE datname = 'backstage_plugin_catalog') THEN
        CREATE DATABASE backstage_plugin_catalog;
        RAISE NOTICE 'Database backstage_plugin_catalog created';
    ELSE
        RAISE NOTICE 'Database backstage_plugin_catalog already exists';
    END IF;
END
$$;

-- Grant privileges to the backstage user
GRANT ALL PRIVILEGES ON DATABASE backstage_plugin_catalog TO backstage;

