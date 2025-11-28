#!/bin/bash

# Script to reset/recreate the PostgreSQL database
# This will drop the existing database and create a new one with the correct name
# WARNING: This will delete all data in the database!

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Load environment variables
if [ -f .env ]; then
    source .env
    echo -e "${BLUE}📄 Loaded environment variables from .env${NC}"
fi

# Default values
POSTGRES_USER=${POSTGRES_USER:-backstage}
POSTGRES_PASSWORD=${POSTGRES_PASSWORD:-backstage}
POSTGRES_DB=${POSTGRES_DB:-backstage_plugin_catalog}
CONTAINER_NAME=${POSTGRES_CONTAINER_NAME:-postgres_db}

echo -e "${YELLOW}⚠️  WARNING: This script will DROP and RECREATE the database!${NC}"
echo "=========================================="
echo "User: $POSTGRES_USER"
echo "Database: $POSTGRES_DB"
echo "Container: $CONTAINER_NAME"
echo ""
read -p "Are you sure you want to continue? (yes/no): " CONFIRM

if [ "$CONFIRM" != "yes" ]; then
    echo -e "${RED}❌ Operation cancelled${NC}"
    exit 1
fi

# Check if container is running
if ! docker ps | grep -q "$CONTAINER_NAME"; then
    echo -e "${YELLOW}⚠️  PostgreSQL container '$CONTAINER_NAME' is not running${NC}"
    echo "Starting PostgreSQL container..."
    if [ -f docker-compose.yml ]; then
        docker-compose up -d postgres
        echo "Waiting for PostgreSQL to be ready..."
        sleep 10
    else
        echo -e "${RED}❌ docker-compose.yml not found. Please start PostgreSQL manually.${NC}"
        exit 1
    fi
fi

# Wait for PostgreSQL to be ready
echo "Waiting for PostgreSQL to accept connections..."
for i in {1..30}; do
    if docker exec "$CONTAINER_NAME" pg_isready -U "$POSTGRES_USER" > /dev/null 2>&1; then
        echo -e "${GREEN}✓ PostgreSQL is ready${NC}"
        break
    fi
    if [ $i -eq 30 ]; then
        echo -e "${RED}❌ PostgreSQL failed to become ready${NC}"
        exit 1
    fi
    sleep 1
done

# Drop existing database if it exists
echo "Checking for existing database..."
DB_EXISTS=$(docker exec "$CONTAINER_NAME" psql -U "$POSTGRES_USER" -tAc "SELECT 1 FROM pg_database WHERE datname='$POSTGRES_DB'" postgres 2>/dev/null || echo "")

if [ "$DB_EXISTS" = "1" ]; then
    echo -e "${YELLOW}⚠️  Database '$POSTGRES_DB' exists. Dropping it...${NC}"
    
    # Terminate all connections to the database
    docker exec "$CONTAINER_NAME" psql -U "$POSTGRES_USER" -c "
        SELECT pg_terminate_backend(pg_stat_activity.pid)
        FROM pg_stat_activity
        WHERE pg_stat_activity.datname = '$POSTGRES_DB'
        AND pid <> pg_backend_pid();
    " postgres || true
    
    # Drop the database
    if docker exec "$CONTAINER_NAME" psql -U "$POSTGRES_USER" -c "DROP DATABASE \"$POSTGRES_DB\";" postgres; then
        echo -e "${GREEN}✓ Database '$POSTGRES_DB' dropped successfully${NC}"
    else
        echo -e "${RED}❌ Failed to drop database '$POSTGRES_DB'${NC}"
        exit 1
    fi
else
    echo "Database '$POSTGRES_DB' does not exist"
fi

# Create the new database
echo "Creating new database '$POSTGRES_DB'..."
if docker exec "$CONTAINER_NAME" psql -U "$POSTGRES_USER" -c "CREATE DATABASE \"$POSTGRES_DB\";" postgres; then
    echo -e "${GREEN}✓ Database '$POSTGRES_DB' created successfully${NC}"
else
    echo -e "${RED}❌ Failed to create database '$POSTGRES_DB'${NC}"
    exit 1
fi

# Grant privileges
echo "Setting up database privileges..."
docker exec "$CONTAINER_NAME" psql -U "$POSTGRES_USER" -c "GRANT ALL PRIVILEGES ON DATABASE \"$POSTGRES_DB\" TO \"$POSTGRES_USER\";" postgres || true

# Verify database connection
echo "Verifying database connection..."
if docker exec "$CONTAINER_NAME" psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "SELECT version();" > /dev/null 2>&1; then
    echo -e "${GREEN}✓ Successfully connected to database '$POSTGRES_DB'${NC}"
    
    # Show database info
    echo ""
    echo "Database Information:"
    docker exec "$CONTAINER_NAME" psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "\conninfo"
    echo ""
    echo -e "${GREEN}✅ Database reset complete!${NC}"
    echo ""
    echo "Next steps:"
    echo "1. Restart the Backstage service: docker-compose restart backstage"
    echo "2. Check logs: docker-compose logs -f backstage"
else
    echo -e "${RED}❌ Failed to connect to database '$POSTGRES_DB'${NC}"
    exit 1
fi

