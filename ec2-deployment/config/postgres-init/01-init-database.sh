#!/bin/bash
# PostgreSQL initialization script
# This script runs automatically when PostgreSQL container starts for the first time
# It ensures the database exists with the correct name

set -e

# Get database name from environment variable
DB_NAME="${POSTGRES_DB:-backstage_plugin_catalog}"
DB_USER="${POSTGRES_USER:-backstage}"

echo "🗄️  Initializing PostgreSQL database..."
echo "Database name: $DB_NAME"
echo "Database user: $DB_USER"

# Check if database already exists (PostgreSQL creates the default database from POSTGRES_DB)
# This script is mainly for ensuring the database exists if POSTGRES_DB wasn't set initially
if [ "$POSTGRES_DB" != "" ] && [ "$POSTGRES_DB" != "postgres" ]; then
    # Check if database exists
    DB_EXISTS=$(psql -U "$POSTGRES_USER" -tAc "SELECT 1 FROM pg_database WHERE datname='$DB_NAME'" postgres 2>/dev/null || echo "")
    
    if [ "$DB_EXISTS" != "1" ]; then
        echo "Creating database '$DB_NAME'..."
        psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" <<-EOSQL
            CREATE DATABASE "$DB_NAME";
            GRANT ALL PRIVILEGES ON DATABASE "$DB_NAME" TO "$DB_USER";
EOSQL
        echo "✓ Database '$DB_NAME' created successfully"
    else
        echo "✓ Database '$DB_NAME' already exists"
    fi
else
    echo "⚠️  POSTGRES_DB not set or is 'postgres', skipping custom database creation"
fi

echo "✅ Database initialization complete"

