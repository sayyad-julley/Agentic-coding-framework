#!/bin/bash

# Create New Database Script for Backstage Deployment
# This script creates a new PostgreSQL database and updates deployment configuration

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Load environment variables
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEPLOY_DIR="$(dirname "$SCRIPT_DIR")"

# Try to load .env from deployment directory
if [ -f "$DEPLOY_DIR/.env" ]; then
    source "$DEPLOY_DIR/.env"
elif [ -f ".env" ]; then
    source ".env"
fi

# Default values
POSTGRES_USER=${POSTGRES_USER:-backstage}
POSTGRES_PASSWORD=${POSTGRES_PASSWORD:-backstage}
POSTGRES_DB=${POSTGRES_DB:-backstage_plugin_catalog}
CONTAINER_NAME=${POSTGRES_CONTAINER_NAME:-postgres_db}

echo -e "${BLUE}═══════════════════════════════════════════════════════════${NC}"
echo -e "${GREEN}🗄️  Create New Database for Backstage Deployment${NC}"
echo -e "${BLUE}═══════════════════════════════════════════════════════════${NC}"
echo ""
echo "Configuration:"
echo "  User:       $POSTGRES_USER"
echo "  Database:   $POSTGRES_DB"
echo "  Container:  $CONTAINER_NAME"
echo ""

# Function to check if container is running
check_container() {
    if ! docker ps | grep -q "$CONTAINER_NAME"; then
        echo -e "${YELLOW}⚠️  PostgreSQL container '$CONTAINER_NAME' is not running${NC}"
        echo "Starting PostgreSQL container..."
        
        # Try to find docker-compose.yml
        if [ -f "$DEPLOY_DIR/docker-compose.yml" ]; then
            cd "$DEPLOY_DIR"
            docker-compose up -d postgres
        elif [ -f "$DEPLOY_DIR/config/docker-compose.yml" ]; then
            cd "$DEPLOY_DIR/config"
            docker-compose up -d postgres
        elif [ -f "docker-compose.yml" ]; then
            docker-compose up -d postgres
        else
            echo -e "${RED}❌ docker-compose.yml not found${NC}"
            echo "Please start PostgreSQL manually or run from the deployment directory"
            exit 1
        fi
        
        echo "Waiting for PostgreSQL to be ready..."
        sleep 10
    fi
}

# Function to wait for PostgreSQL to be ready
wait_for_postgres() {
    echo "Waiting for PostgreSQL to accept connections..."
    for i in {1..30}; do
        if docker exec "$CONTAINER_NAME" pg_isready -U "$POSTGRES_USER" > /dev/null 2>&1; then
            echo -e "${GREEN}✓ PostgreSQL is ready${NC}"
            return 0
        fi
        if [ $i -eq 30 ]; then
            echo -e "${RED}❌ PostgreSQL failed to become ready after 30 seconds${NC}"
            exit 1
        fi
        sleep 1
    done
}

# Function to check if database exists
check_database_exists() {
    DB_EXISTS=$(docker exec "$CONTAINER_NAME" psql -U "$POSTGRES_USER" -tAc "SELECT 1 FROM pg_database WHERE datname='$POSTGRES_DB'" postgres 2>/dev/null || echo "")
    if [ "$DB_EXISTS" = "1" ]; then
        return 0
    else
        return 1
    fi
}

# Function to create database
create_database() {
    echo -e "${YELLOW}Creating database '$POSTGRES_DB'...${NC}"
    
    # Create database with proper encoding and settings
    if docker exec "$CONTAINER_NAME" psql -U "$POSTGRES_USER" -c "CREATE DATABASE \"$POSTGRES_DB\" WITH ENCODING='UTF8' LC_COLLATE='en_US.UTF-8' LC_CTYPE='en_US.UTF-8';" postgres 2>/dev/null; then
        echo -e "${GREEN}✓ Database '$POSTGRES_DB' created successfully${NC}"
        
        # Grant privileges
        docker exec "$CONTAINER_NAME" psql -U "$POSTGRES_USER" -c "GRANT ALL PRIVILEGES ON DATABASE \"$POSTGRES_DB\" TO \"$POSTGRES_USER\";" postgres > /dev/null 2>&1
        echo -e "${GREEN}✓ Privileges granted${NC}"
        return 0
    else
        echo -e "${RED}❌ Failed to create database '$POSTGRES_DB'${NC}"
        return 1
    fi
}

# Function to verify database connection
verify_connection() {
    echo "Verifying database connection..."
    if docker exec "$CONTAINER_NAME" psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "SELECT version();" > /dev/null 2>&1; then
        echo -e "${GREEN}✓ Successfully connected to database '$POSTGRES_DB'${NC}"
        return 0
    else
        echo -e "${RED}❌ Failed to connect to database '$POSTGRES_DB'${NC}"
        return 1
    fi
}

# Function to update deployment configuration
update_deployment_config() {
    echo ""
    echo -e "${BLUE}Updating deployment configuration...${NC}"
    
    # Update .env file if it exists
    if [ -f "$DEPLOY_DIR/.env" ]; then
        ENV_FILE="$DEPLOY_DIR/.env"
    elif [ -f ".env" ]; then
        ENV_FILE=".env"
    else
        echo -e "${YELLOW}⚠️  .env file not found, skipping configuration update${NC}"
        return 0
    fi
    
    # Update POSTGRES_DB in .env if it's different
    if grep -q "^POSTGRES_DB=" "$ENV_FILE"; then
        CURRENT_DB=$(grep "^POSTGRES_DB=" "$ENV_FILE" | cut -d'=' -f2)
        if [ "$CURRENT_DB" != "$POSTGRES_DB" ]; then
            echo "Updating POSTGRES_DB in .env from '$CURRENT_DB' to '$POSTGRES_DB'"
            sed -i.bak "s/^POSTGRES_DB=.*/POSTGRES_DB=$POSTGRES_DB/" "$ENV_FILE"
            echo -e "${GREEN}✓ Updated .env file${NC}"
        else
            echo -e "${GREEN}✓ .env file already has correct POSTGRES_DB value${NC}"
        fi
    else
        echo "Adding POSTGRES_DB to .env file"
        echo "POSTGRES_DB=$POSTGRES_DB" >> "$ENV_FILE"
        echo -e "${GREEN}✓ Added POSTGRES_DB to .env file${NC}"
    fi
    
    # Verify app-config.production.yaml has correct database name
    if [ -f "$DEPLOY_DIR/backstage-instance/app-config.production.yaml" ]; then
        CONFIG_FILE="$DEPLOY_DIR/backstage-instance/app-config.production.yaml"
    elif [ -f "backstage-instance/app-config.production.yaml" ]; then
        CONFIG_FILE="backstage-instance/app-config.production.yaml"
    fi
    
    if [ -n "$CONFIG_FILE" ] && [ -f "$CONFIG_FILE" ]; then
        if grep -q "database: \${POSTGRES_DB}" "$CONFIG_FILE"; then
            echo -e "${GREEN}✓ app-config.production.yaml already uses \${POSTGRES_DB} variable${NC}"
        else
            echo -e "${YELLOW}⚠️  app-config.production.yaml may need to be updated to use \${POSTGRES_DB}${NC}"
        fi
    fi
}

# Main execution
main() {
    # Check and start container if needed
    check_container
    
    # Wait for PostgreSQL to be ready
    wait_for_postgres
    
    # Check if database exists
    if check_database_exists; then
        echo -e "${GREEN}✓ Database '$POSTGRES_DB' already exists${NC}"
        echo ""
        echo "Database Information:"
        docker exec "$CONTAINER_NAME" psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "\conninfo" 2>/dev/null || true
    else
        # Create the database
        if create_database; then
            # Verify connection
            if verify_connection; then
                echo ""
                echo "Database Information:"
                docker exec "$CONTAINER_NAME" psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "\conninfo" 2>/dev/null || true
            fi
        else
            exit 1
        fi
    fi
    
    # Update deployment configuration
    update_deployment_config
    
    echo ""
    echo -e "${BLUE}═══════════════════════════════════════════════════════════${NC}"
    echo -e "${GREEN}✅ Database setup complete!${NC}"
    echo -e "${BLUE}═══════════════════════════════════════════════════════════${NC}"
    echo ""
    echo "Next steps:"
    echo "  1. Restart Backstage service: docker-compose restart backstage"
    echo "  2. Check logs: docker-compose logs backstage"
    echo "  3. Verify connection: docker exec $CONTAINER_NAME psql -U $POSTGRES_USER -d $POSTGRES_DB -c 'SELECT version();'"
    echo ""
}

# Run main function
main

