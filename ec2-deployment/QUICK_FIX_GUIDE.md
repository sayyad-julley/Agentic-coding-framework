# Quick Fix Guide for Current Deployment Issues

## Issues Identified

1. **Database "backstage" does not exist** - App trying to connect to wrong database name
2. **Static files missing** - Frontend build not available in container
3. **Health check failing** - Returns 404 due to missing static files

## Quick Fix Steps

### Option 1: Automated Fix (Recommended)

Run the comprehensive fix script:

```bash
cd /home/ec2-user/apps  # or your deployment directory
./scripts/fix-current-issues.sh
```

This script will:
- ✅ Check and create the correct database (`backstage_plugin_catalog`)
- ✅ Verify environment variables
- ✅ Check static files in container
- ✅ Update .env file if needed
- ✅ Provide specific recommendations

### Option 2: Manual Fix

#### Step 1: Create the Database

```bash
# Connect to PostgreSQL and create the database
docker exec -it postgres_db psql -U backstage -d postgres -c "CREATE DATABASE backstage_plugin_catalog;"

# Grant privileges
docker exec -it postgres_db psql -U backstage -d postgres -c "GRANT ALL PRIVILEGES ON DATABASE backstage_plugin_catalog TO backstage;"

# Verify
docker exec -it postgres_db psql -U backstage -d backstage_plugin_catalog -c "SELECT version();"
```

#### Step 2: Check Environment Variables

```bash
# Check what database name Backstage is trying to use
docker exec backstage_app env | grep POSTGRES_DB

# If it's wrong, check your .env file
cat .env | grep POSTGRES_DB

# Update if needed (should be: POSTGRES_DB=backstage_plugin_catalog)
```

#### Step 3: Check Static Files

```bash
# Check if static files exist in container
docker exec backstage_app ls -la /app/packages/app/dist/

# If missing, rebuild the Backstage image
cd config
docker-compose build backstage
docker-compose up -d backstage
```

#### Step 4: Restart Services

```bash
cd config
docker-compose restart backstage
docker-compose ps  # Check status
docker-compose logs backstage  # Check logs
```

## Verification

After applying fixes, verify everything works:

```bash
# 1. Check database exists
docker exec postgres_db psql -U backstage -l | grep backstage_plugin_catalog

# 2. Check Backstage container health
docker-compose ps

# 3. Check logs for errors
docker-compose logs backstage | tail -50

# 4. Test health endpoint
docker exec backstage_app wget --spider http://localhost:7007/ 2>&1
```

## Expected Results

After fixes:
- ✅ Database `backstage_plugin_catalog` exists and is accessible
- ✅ Backstage container shows as "healthy"
- ✅ Static files exist in `/app/packages/app/dist/static`
- ✅ Health check returns 200 (not 404)
- ✅ All services start successfully

## If Issues Persist

1. **Check the root cause analysis**: See `ROOT_CAUSE_ANALYSIS_CURRENT.md`
2. **Rebuild everything**:
   ```bash
   cd config
   docker-compose down
   docker-compose build --no-cache backstage
   docker-compose up -d
   ```
3. **Check deployment configuration**: Verify `docker-compose.yml` and `.env` files
4. **Review logs**: `docker-compose logs -f backstage`

