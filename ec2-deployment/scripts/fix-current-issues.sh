#!/bin/bash

# Comprehensive fix script for current deployment issues
# Fixes: Database name mismatch, static files, and health check failures

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Load environment variables
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEPLOY_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$DEPLOY_DIR"

if [ -f .env ]; then
    source .env
    echo -e "${GREEN}✓ Loaded environment variables from .env${NC}"
else
    echo -e "${YELLOW}⚠️  No .env file found, using defaults${NC}"
fi

# Default values
POSTGRES_USER=${POSTGRES_USER:-backstage}
POSTGRES_PASSWORD=${POSTGRES_PASSWORD:-backstage}
POSTGRES_DB=${POSTGRES_DB:-backstage_plugin_catalog}
CONTAINER_NAME=${POSTGRES_CONTAINER_NAME:-postgres_db}
BACKSTAGE_CONTAINER=${BACKSTAGE_CONTAINER:-backstage_app}

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}  Backstage Deployment Issue Fixer${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""
echo "Configuration:"
echo "  User:       $POSTGRES_USER"
echo "  Database:   $POSTGRES_DB"
echo "  Container:  $CONTAINER_NAME"
echo ""

# Step 1: Check PostgreSQL container
echo -e "${BLUE}Step 1: Checking PostgreSQL container...${NC}"
if ! docker ps | grep -q "$CONTAINER_NAME"; then
    echo -e "${YELLOW}⚠️  PostgreSQL container is not running${NC}"
    echo "Starting PostgreSQL container..."
    if [ -f config/docker-compose.yml ]; then
        cd config
        docker-compose up -d postgres
        cd ..
        echo "Waiting for PostgreSQL to be ready..."
        sleep 10
    else
        echo -e "${RED}❌ docker-compose.yml not found${NC}"
        exit 1
    fi
else
    echo -e "${GREEN}✓ PostgreSQL container is running${NC}"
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

# Step 2: Check and create database
echo ""
echo -e "${BLUE}Step 2: Checking database...${NC}"
DB_EXISTS=$(docker exec "$CONTAINER_NAME" psql -U "$POSTGRES_USER" -tAc "SELECT 1 FROM pg_database WHERE datname='$POSTGRES_DB'" postgres 2>/dev/null || echo "")

if [ "$DB_EXISTS" = "1" ]; then
    echo -e "${GREEN}✓ Database '$POSTGRES_DB' already exists${NC}"
else
    echo -e "${YELLOW}⚠️  Database '$POSTGRES_DB' does not exist${NC}"
    echo "Creating database '$POSTGRES_DB'..."
    
    if docker exec "$CONTAINER_NAME" psql -U "$POSTGRES_USER" -c "CREATE DATABASE \"$POSTGRES_DB\" WITH ENCODING='UTF8' LC_COLLATE='en_US.UTF-8' LC_CTYPE='en_US.UTF-8';" postgres 2>/dev/null; then
        echo -e "${GREEN}✓ Database '$POSTGRES_DB' created successfully${NC}"
        
        # Grant privileges
        docker exec "$CONTAINER_NAME" psql -U "$POSTGRES_USER" -c "GRANT ALL PRIVILEGES ON DATABASE \"$POSTGRES_DB\" TO \"$POSTGRES_USER\";" postgres > /dev/null 2>&1
        echo -e "${GREEN}✓ Privileges granted${NC}"
    else
        echo -e "${RED}❌ Failed to create database '$POSTGRES_DB'${NC}"
        exit 1
    fi
fi

# Verify connection
if docker exec "$CONTAINER_NAME" psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "SELECT version();" > /dev/null 2>&1; then
    echo -e "${GREEN}✓ Successfully connected to database '$POSTGRES_DB'${NC}"
else
    echo -e "${RED}❌ Failed to connect to database '$POSTGRES_DB'${NC}"
    exit 1
fi

# Step 3: Check Backstage container environment
echo ""
echo -e "${BLUE}Step 3: Checking Backstage container environment...${NC}"
if docker ps | grep -q "$BACKSTAGE_CONTAINER"; then
    echo -e "${GREEN}✓ Backstage container is running${NC}"
    
    # Check environment variables
    BACKSTAGE_DB=$(docker exec "$BACKSTAGE_CONTAINER" env | grep POSTGRES_DB | cut -d'=' -f2 || echo "")
    if [ -z "$BACKSTAGE_DB" ]; then
        echo -e "${YELLOW}⚠️  POSTGRES_DB not set in Backstage container${NC}"
        echo "This might be the issue. The container needs to be restarted with correct environment variables."
    elif [ "$BACKSTAGE_DB" != "$POSTGRES_DB" ]; then
        echo -e "${RED}❌ Database name mismatch!${NC}"
        echo "  Container expects: $BACKSTAGE_DB"
        echo "  Should be:        $POSTGRES_DB"
        echo "Container needs to be restarted with correct environment variables."
    else
        echo -e "${GREEN}✓ POSTGRES_DB matches: $BACKSTAGE_DB${NC}"
    fi
else
    echo -e "${YELLOW}⚠️  Backstage container is not running${NC}"
fi

# Step 4: Check static files
echo ""
echo -e "${BLUE}Step 4: Checking static files in Backstage container...${NC}"
if docker ps | grep -q "$BACKSTAGE_CONTAINER"; then
    if docker exec "$BACKSTAGE_CONTAINER" test -d "/app/packages/app/dist/static" 2>/dev/null; then
        echo -e "${GREEN}✓ Static files directory exists${NC}"
        FILE_COUNT=$(docker exec "$BACKSTAGE_CONTAINER" find /app/packages/app/dist/static -type f 2>/dev/null | wc -l || echo "0")
        echo "  Found $FILE_COUNT static files"
    else
        echo -e "${RED}❌ Static files directory does not exist${NC}"
        echo "  Path: /app/packages/app/dist/static"
        echo ""
        echo "Checking what exists:"
        docker exec "$BACKSTAGE_CONTAINER" ls -la /app/packages/app/dist/ 2>/dev/null || echo "  /app/packages/app/dist/ does not exist"
        echo ""
        echo -e "${YELLOW}⚠️  Backstage container needs to be rebuilt${NC}"
        echo "The frontend build may have failed or wasn't included in the image."
    fi
else
    echo -e "${YELLOW}⚠️  Cannot check static files - container not running${NC}"
fi

# Step 5: Check .env file
echo ""
echo -e "${BLUE}Step 5: Checking .env file...${NC}"
if [ -f .env ]; then
    if grep -q "^POSTGRES_DB=" .env; then
        ENV_DB=$(grep "^POSTGRES_DB=" .env | cut -d'=' -f2 | tr -d '"' | tr -d "'")
        if [ "$ENV_DB" != "$POSTGRES_DB" ]; then
            echo -e "${YELLOW}⚠️  .env file has different database name: $ENV_DB${NC}"
            echo "Updating .env file..."
            if [[ "$OSTYPE" == "darwin"* ]]; then
                # macOS
                sed -i '' "s/^POSTGRES_DB=.*/POSTGRES_DB=$POSTGRES_DB/" .env
            else
                # Linux
                sed -i "s/^POSTGRES_DB=.*/POSTGRES_DB=$POSTGRES_DB/" .env
            fi
            echo -e "${GREEN}✓ Updated .env file${NC}"
        else
            echo -e "${GREEN}✓ .env file has correct POSTGRES_DB: $ENV_DB${NC}"
        fi
    else
        echo -e "${YELLOW}⚠️  POSTGRES_DB not found in .env file${NC}"
        echo "Adding POSTGRES_DB to .env file..."
        echo "POSTGRES_DB=$POSTGRES_DB" >> .env
        echo -e "${GREEN}✓ Added POSTGRES_DB to .env file${NC}"
    fi
else
    echo -e "${YELLOW}⚠️  .env file does not exist${NC}"
    echo "Creating .env file with default values..."
    cat > .env <<EOF
POSTGRES_USER=$POSTGRES_USER
POSTGRES_PASSWORD=$POSTGRES_PASSWORD
POSTGRES_DB=$POSTGRES_DB
EOF
    echo -e "${GREEN}✓ Created .env file${NC}"
fi

# Step 6: Recommendations
echo ""
echo -e "${BLUE}Step 6: Recommendations${NC}"
echo "=========================================="

NEEDS_REBUILD=false
NEEDS_RESTART=false

if docker ps | grep -q "$BACKSTAGE_CONTAINER"; then
    if ! docker exec "$BACKSTAGE_CONTAINER" test -d "/app/packages/app/dist/static" 2>/dev/null; then
        echo -e "${RED}❌ ACTION REQUIRED: Rebuild Backstage container${NC}"
        echo "   The static files are missing. Rebuild the image:"
        echo "   cd config && docker-compose build backstage"
        NEEDS_REBUILD=true
    fi
    
    BACKSTAGE_DB=$(docker exec "$BACKSTAGE_CONTAINER" env | grep POSTGRES_DB | cut -d'=' -f2 || echo "")
    if [ -z "$BACKSTAGE_DB" ] || [ "$BACKSTAGE_DB" != "$POSTGRES_DB" ]; then
        echo -e "${YELLOW}⚠️  ACTION REQUIRED: Restart Backstage container${NC}"
        echo "   Environment variables need to be updated:"
        echo "   cd config && docker-compose restart backstage"
        NEEDS_RESTART=true
    fi
fi

if [ "$NEEDS_REBUILD" = false ] && [ "$NEEDS_RESTART" = false ]; then
    echo -e "${GREEN}✓ All checks passed!${NC}"
    echo ""
    echo "If issues persist, try:"
    echo "  1. Restart all services: cd config && docker-compose restart"
    echo "  2. Check logs: docker-compose logs backstage"
    echo "  3. Verify health: docker-compose ps"
fi

echo ""
echo -e "${BLUE}========================================${NC}"
echo -e "${GREEN}Fix script completed!${NC}"
echo -e "${BLUE}========================================${NC}"

