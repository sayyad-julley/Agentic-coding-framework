#!/bin/bash

# Database fix script - Creates database if it doesn't exist or recreates it
# This is useful when the database was created with the wrong name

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
fi

# Default values
POSTGRES_USER=${POSTGRES_USER:-backstage}
POSTGRES_PASSWORD=${POSTGRES_PASSWORD:-backstage}
POSTGRES_DB=${POSTGRES_DB:-backstage_plugin_catalog}
CONTAINER_NAME=${POSTGRES_CONTAINER_NAME:-postgres_db}

echo -e "${BLUE}🔧 Database Fix Script${NC}"
echo "=================================="
echo "This script will:"
echo "1. Check if the correct database exists"
echo "2. Create it if it doesn't exist"
echo "3. Optionally drop and recreate if needed"
echo ""
echo "Current configuration:"
echo "  User: $POSTGRES_USER"
echo "  Database: $POSTGRES_DB"
echo "  Container: $CONTAINER_NAME"
echo ""

# Check if container is running
if ! docker ps | grep -q "$CONTAINER_NAME"; then
    echo -e "${YELLOW}⚠️  PostgreSQL container '$CONTAINER_NAME' is not running${NC}"
    echo "Please start it first with: docker-compose up -d postgres"
    exit 1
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

# List all databases
echo ""
echo "Current databases:"
docker exec "$CONTAINER_NAME" psql -U "$POSTGRES_USER" -c "\l" postgres

# Check if target database exists
DB_EXISTS=$(docker exec "$CONTAINER_NAME" psql -U "$POSTGRES_USER" -tAc "SELECT 1 FROM pg_database WHERE datname='$POSTGRES_DB'" postgres 2>/dev/null || echo "")

if [ "$DB_EXISTS" = "1" ]; then
    echo -e "${GREEN}✓ Database '$POSTGRES_DB' already exists${NC}"
    echo ""
    read -p "Do you want to drop and recreate it? (y/N): " -n 1 -r
    echo ""
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        echo -e "${YELLOW}⚠️  Dropping database '$POSTGRES_DB'...${NC}"
        docker exec "$CONTAINER_NAME" psql -U "$POSTGRES_USER" -c "DROP DATABASE IF EXISTS \"$POSTGRES_DB\";" postgres
        echo -e "${GREEN}✓ Database dropped${NC}"
        
        echo "Creating database '$POSTGRES_DB'..."
        docker exec "$CONTAINER_NAME" psql -U "$POSTGRES_USER" -c "CREATE DATABASE \"$POSTGRES_DB\";" postgres
        echo -e "${GREEN}✓ Database created${NC}"
    else
        echo "Keeping existing database."
    fi
else
    echo -e "${YELLOW}⚠️  Database '$POSTGRES_DB' does not exist${NC}"
    echo "Creating database '$POSTGRES_DB'..."
    
    if docker exec "$CONTAINER_NAME" psql -U "$POSTGRES_USER" -c "CREATE DATABASE \"$POSTGRES_DB\";" postgres; then
        echo -e "${GREEN}✓ Database '$POSTGRES_DB' created successfully${NC}"
    else
        echo -e "${RED}❌ Failed to create database '$POSTGRES_DB'${NC}"
        exit 1
    fi
fi

# Verify database connection
echo ""
echo "Verifying database connection..."
if docker exec "$CONTAINER_NAME" psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "SELECT version();" > /dev/null 2>&1; then
    echo -e "${GREEN}✓ Successfully connected to database '$POSTGRES_DB'${NC}"
    echo ""
    echo -e "${GREEN}✅ Database fix complete!${NC}"
    echo ""
    echo "You can now restart the Backstage service:"
    echo "  docker-compose restart backstage"
else
    echo -e "${RED}❌ Failed to connect to database '$POSTGRES_DB'${NC}"
    exit 1
fi

