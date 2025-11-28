#!/bin/bash

# Database initialization script for Backstage deployment
# This script ensures the PostgreSQL database exists with the correct name

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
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

echo -e "${GREEN}🗄️  Database Initialization Script${NC}"
echo "=================================="
echo "User: $POSTGRES_USER"
echo "Database: $POSTGRES_DB"
echo "Container: $CONTAINER_NAME"
echo ""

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

# Check if database exists
echo "Checking if database '$POSTGRES_DB' exists..."
DB_EXISTS=$(docker exec "$CONTAINER_NAME" psql -U "$POSTGRES_USER" -tAc "SELECT 1 FROM pg_database WHERE datname='$POSTGRES_DB'" postgres 2>/dev/null || echo "")

if [ "$DB_EXISTS" = "1" ]; then
    echo -e "${GREEN}✓ Database '$POSTGRES_DB' already exists${NC}"
else
    echo -e "${YELLOW}⚠️  Database '$POSTGRES_DB' does not exist. Creating it...${NC}"
    
    # Create the database
    if docker exec "$CONTAINER_NAME" psql -U "$POSTGRES_USER" -c "CREATE DATABASE \"$POSTGRES_DB\";" postgres; then
        echo -e "${GREEN}✓ Database '$POSTGRES_DB' created successfully${NC}"
    else
        echo -e "${RED}❌ Failed to create database '$POSTGRES_DB'${NC}"
        exit 1
    fi
fi

# Verify database connection
echo "Verifying database connection..."
if docker exec "$CONTAINER_NAME" psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "SELECT version();" > /dev/null 2>&1; then
    echo -e "${GREEN}✓ Successfully connected to database '$POSTGRES_DB'${NC}"
    
    # Show database info
    echo ""
    echo "Database Information:"
    docker exec "$CONTAINER_NAME" psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "\conninfo"
    echo ""
    echo -e "${GREEN}✅ Database initialization complete!${NC}"
else
    echo -e "${RED}❌ Failed to connect to database '$POSTGRES_DB'${NC}"
    exit 1
fi

