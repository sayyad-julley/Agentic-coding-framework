# Current Root Cause Analysis (2025-11-28)

## Critical Issues Identified

### Issue 1: Database Name Mismatch ⚠️ CRITICAL
**Error**: `FATAL: database "backstage" does not exist` (lines 217-241)

**Root Cause**:
- The Backstage application is trying to connect to a database named `"backstage"`
- However, the PostgreSQL container was configured to create `backstage_plugin_catalog` (from `POSTGRES_DB` env var)
- The database volume was likely initialized with a different `POSTGRES_DB` value, or the environment variable wasn't set correctly
- PostgreSQL only runs init scripts on first startup when the volume is empty
- Log shows: "PostgreSQL Database directory appears to contain a database; Skipping initialization" (line 209)
- This means the init scripts in `/docker-entrypoint-initdb.d/` were skipped

**Evidence**:
- Error logs show repeated attempts to connect to database "backstage"
- Docker-compose.yml sets `POSTGRES_DB: ${POSTGRES_DB:-backstage_plugin_catalog}`
- app-config.production.yaml uses `${POSTGRES_DB}` which should resolve to `backstage_plugin_catalog`
- But the actual connection attempts are for "backstage"

**Possible Causes**:
1. Environment variable `POSTGRES_DB` is set to "backstage" in `.env` file or deployment config
2. Database volume was created with old configuration before `POSTGRES_DB` was set correctly
3. Backstage app is not receiving the environment variable correctly

### Issue 2: Missing Static Files ⚠️ CRITICAL
**Error**: `Can't serve static app content from /app/packages/app/dist/static, directory doesn't exist` (line 168)

**Root Cause**:
- The Backstage frontend app needs built static files in `/app/packages/app/dist/static`
- The Dockerfile should build the frontend with `yarn workspace app build` and copy the dist directory
- Either:
  1. The build step failed silently
  2. The dist directory structure is different than expected
  3. The copy step in Dockerfile didn't work correctly

**Impact**:
- Backstage cannot serve the frontend UI
- Health check fails because root endpoint returns 404

### Issue 3: Health Check Failing ⚠️ CRITICAL
**Error**: `HEAD / HTTP/1.1 404` (lines 198-207)

**Root Cause**:
- Health check uses: `wget --no-verbose --tries=1 --spider http://localhost:7007/`
- Returns 404 because static files aren't being served
- Container marked as unhealthy after 5 retries
- This prevents dependent services (nginx) from starting

**Chain of Failures**:
1. Database connection fails → Backstage can't initialize properly
2. Static files missing → Backstage can't serve frontend
3. Health check fails → Container marked unhealthy
4. Nginx depends on healthy backstage → Deployment fails

## Solution Strategy

### Step 1: Fix Database Issue
1. Check current database name in PostgreSQL
2. Create the correct database (`backstage_plugin_catalog`) if it doesn't exist
3. Verify environment variables are set correctly
4. Ensure app-config.production.yaml uses the correct database name

### Step 2: Fix Static Files Issue
1. Verify Dockerfile builds frontend correctly
2. Check if dist directory exists in container
3. Rebuild Backstage image if needed
4. Verify static files are copied correctly

### Step 3: Verify Health Check
1. Once static files are available, health check should pass
2. Verify root endpoint returns 200 instead of 404

## Immediate Actions Required

1. **Create the correct database**:
   ```bash
   docker exec -it postgres_db psql -U backstage -d postgres -c "CREATE DATABASE backstage_plugin_catalog;"
   ```

2. **Check environment variables**:
   ```bash
   docker exec backstage_app env | grep POSTGRES_DB
   ```

3. **Verify static files in container**:
   ```bash
   docker exec backstage_app ls -la /app/packages/app/dist/
   ```

4. **Rebuild if needed**:
   ```bash
   docker-compose build backstage
   docker-compose up -d backstage
   ```

## Files to Check

1. `/home/ec2-user/apps/.env` - Check `POSTGRES_DB` value
2. `backstage-instance/app-config.production.yaml` - Verify database config
3. `ec2-deployment/config/dockerfiles/Dockerfile.backstage` - Verify build steps
4. `ec2-deployment/config/docker-compose.yml` - Verify environment variables

