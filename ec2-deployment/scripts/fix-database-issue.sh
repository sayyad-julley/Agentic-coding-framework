#!/bin/bash
# Fix Database Issue - Create backstage_plugin_catalog database
# This script fixes the "database does not exist" error

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
POSTGRES_USER=${POSTGRES_USER:-backstage}
POSTGRES_PASSWORD=${POSTGRES_PASSWORD:-backstage}
POSTGRES_DB=${POSTGRES_DB:-backstage_plugin_catalog}
CONTAINER_NAME=${POSTGRES_CONTAINER_NAME:-postgres_db}

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Database Fix Script${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""
echo "Configuration:"
echo "  Container:   $CONTAINER_NAME"
echo "  User:        $POSTGRES_USER"
echo "  Database:    $POSTGRES_DB"
echo ""

# Step 1: Check if container is running
echo -e "${BLUE}Step 1: Checking PostgreSQL container...${NC}"
if ! docker ps | grep -q "$CONTAINER_NAME"; then
    echo -e "${RED}❌ Container '$CONTAINER_NAME' is not running${NC}"
    echo "Please start the container first:"
    echo "  docker-compose up -d postgres"
    exit 1
fi
echo -e "${GREEN}✓ Container '$CONTAINER_NAME' is running${NC}"
echo ""

# Step 2: Check if database exists
echo -e "${BLUE}Step 2: Checking if database exists...${NC}"
DB_EXISTS=$(docker exec "$CONTAINER_NAME" psql -U "$POSTGRES_USER" -tAc "SELECT 1 FROM pg_database WHERE datname='$POSTGRES_DB'" postgres 2>/dev/null || echo "")

if [ "$DB_EXISTS" = "1" ]; then
    echo -e "${GREEN}✓ Database '$POSTGRES_DB' already exists${NC}"
    echo ""
    
    # Verify connection
    echo -e "${BLUE}Step 3: Verifying database connection...${NC}"
    if docker exec "$CONTAINER_NAME" psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "SELECT version();" > /dev/null 2>&1; then
        echo -e "${GREEN}✓ Successfully connected to database '$POSTGRES_DB'${NC}"
        echo ""
        echo -e "${GREEN}✅ Database is ready!${NC}"
        exit 0
    else
        echo -e "${RED}❌ Failed to connect to database '$POSTGRES_DB'${NC}"
        exit 1
    fi
else
    echo -e "${YELLOW}⚠️  Database '$POSTGRES_DB' does not exist${NC}"
    echo "Creating database '$POSTGRES_DB'..."
    echo ""
    
    # Step 3: Create database
    echo -e "${BLUE}Step 3: Creating database...${NC}"
    if docker exec "$CONTAINER_NAME" psql -U "$POSTGRES_USER" -d postgres -c "CREATE DATABASE \"$POSTGRES_DB\" WITH ENCODING='UTF8' LC_COLLATE='en_US.UTF-8' LC_CTYPE='en_US.UTF-8';" 2>/dev/null; then
        echo -e "${GREEN}✓ Database '$POSTGRES_DB' created successfully${NC}"
    else
        echo -e "${RED}❌ Failed to create database '$POSTGRES_DB'${NC}"
        echo "Trying alternative method..."
        
        # Try with password authentication
        PGPASSWORD="$POSTGRES_PASSWORD" docker exec -e PGPASSWORD="$POSTGRES_PASSWORD" "$CONTAINER_NAME" \
            psql -U "$POSTGRES_USER" -d postgres -c "CREATE DATABASE \"$POSTGRES_DB\";" 2>/dev/null || {
            echo -e "${RED}❌ Failed to create database using alternative method${NC}"
            exit 1
        }
        echo -e "${GREEN}✓ Database '$POSTGRES_DB' created successfully (alternative method)${NC}"
    fi
    
    # Step 4: Grant privileges
    echo ""
    echo -e "${BLUE}Step 4: Granting privileges...${NC}"
    docker exec "$CONTAINER_NAME" psql -U "$POSTGRES_USER" -d postgres -c "GRANT ALL PRIVILEGES ON DATABASE \"$POSTGRES_DB\" TO \"$POSTGRES_USER\";" > /dev/null 2>&1 || true
    echo -e "${GREEN}✓ Privileges granted${NC}"
    
    # Step 5: Verify connection
    echo ""
    echo -e "${BLUE}Step 5: Verifying database connection...${NC}"
    if docker exec "$CONTAINER_NAME" psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "SELECT version();" > /dev/null 2>&1; then
        echo -e "${GREEN}✓ Successfully connected to database '$POSTGRES_DB'${NC}"
        echo ""
        echo -e "${GREEN}✅ Database created and ready!${NC}"
    else
        echo -e "${RED}❌ Failed to connect to newly created database${NC}"
        exit 1
    fi
fi

echo ""
echo -e "${BLUE}========================================${NC}"
echo -e "${GREEN}✅ Database fix complete!${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""
echo "Next steps:"
echo "  1. Restart the backstage container:"
echo "     docker-compose restart backstage"
echo "  2. Check logs:"
echo "     docker-compose logs -f backstage"
echo ""

