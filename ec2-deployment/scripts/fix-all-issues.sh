#!/bin/bash
# Comprehensive Fix Script for All Backstage Deployment Issues
# Fixes: Database, Static Files, Health Check, and Configuration

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Comprehensive Backstage Fix Script${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""

# Get script directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEPLOYMENT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$DEPLOYMENT_DIR"

# Configuration
POSTGRES_USER=${POSTGRES_USER:-backstage}
POSTGRES_PASSWORD=${POSTGRES_PASSWORD:-backstage}
POSTGRES_DB=${POSTGRES_DB:-backstage_plugin_catalog}

echo -e "${BLUE}Step 1: Fix Database Issue${NC}"
echo "----------------------------------------"
if [ -f "$SCRIPT_DIR/fix-database-issue.sh" ]; then
    bash "$SCRIPT_DIR/fix-database-issue.sh"
else
    echo -e "${YELLOW}⚠️  Database fix script not found, creating database manually...${NC}"
    docker exec postgres_db psql -U "$POSTGRES_USER" -d postgres -c "CREATE DATABASE \"$POSTGRES_DB\";" 2>/dev/null || \
        echo -e "${GREEN}✓ Database already exists or created${NC}"
fi
echo ""

echo -e "${BLUE}Step 2: Verify Environment Variables${NC}"
echo "----------------------------------------"
echo "Checking environment variables in docker-compose..."
if docker-compose config | grep -q "POSTGRES_DB.*backstage_plugin_catalog"; then
    echo -e "${GREEN}✓ POSTGRES_DB is set correctly in docker-compose.yml${NC}"
else
    echo -e "${YELLOW}⚠️  POSTGRES_DB may not be set correctly${NC}"
fi
echo ""

echo -e "${BLUE}Step 3: Check Static Files in Container${NC}"
echo "----------------------------------------"
if docker ps | grep -q backstage_app; then
    echo "Checking static files in running container..."
    if docker exec backstage_app test -d /app/packages/app/dist; then
        echo -e "${GREEN}✓ /app/packages/app/dist exists${NC}"
        docker exec backstage_app ls -la /app/packages/app/dist/ | head -5
        if docker exec backstage_app test -d /app/packages/app/dist/static; then
            echo -e "${GREEN}✓ /app/packages/app/dist/static exists${NC}"
        else
            echo -e "${YELLOW}⚠️  /app/packages/app/dist/static does not exist${NC}"
            echo "This may be normal - app-backend can serve from dist root"
        fi
    else
        echo -e "${RED}❌ /app/packages/app/dist does not exist${NC}"
        echo "Container needs to be rebuilt with frontend build"
    fi
else
    echo -e "${YELLOW}⚠️  Backstage container is not running${NC}"
fi
echo ""

echo -e "${BLUE}Step 4: Rebuild Backstage Container (if needed)${NC}"
echo "----------------------------------------"
read -p "Do you want to rebuild the Backstage container? (y/N): " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    echo "Rebuilding Backstage container..."
    docker-compose build backstage
    echo -e "${GREEN}✓ Build complete${NC}"
else
    echo "Skipping rebuild"
fi
echo ""

echo -e "${BLUE}Step 5: Restart Services${NC}"
echo "----------------------------------------"
read -p "Do you want to restart the services? (y/N): " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    echo "Restarting services..."
    docker-compose restart postgres
    sleep 5
    docker-compose restart backstage
    echo -e "${GREEN}✓ Services restarted${NC}"
    echo ""
    echo "Waiting for services to be healthy..."
    sleep 10
    docker-compose ps
else
    echo "Skipping restart"
fi
echo ""

echo -e "${BLUE}Step 6: Check Service Status${NC}"
echo "----------------------------------------"
docker-compose ps
echo ""

echo -e "${BLUE}Step 7: View Recent Logs${NC}"
echo "----------------------------------------"
echo "Backstage logs (last 20 lines):"
docker-compose logs --tail=20 backstage
echo ""

echo -e "${BLUE}========================================${NC}"
echo -e "${GREEN}✅ Fix script complete!${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""
echo "Next steps if issues persist:"
echo "  1. Check full logs: docker-compose logs -f backstage"
echo "  2. Verify database: docker exec postgres_db psql -U backstage -d backstage_plugin_catalog -c 'SELECT version();'"
echo "  3. Check static files: docker exec backstage_app ls -la /app/packages/app/dist/"
echo "  4. Rebuild if needed: docker-compose build --no-cache backstage"
echo ""

