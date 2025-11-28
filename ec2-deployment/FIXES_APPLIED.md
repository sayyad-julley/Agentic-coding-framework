# Fixes Applied - Root Cause Analysis Resolution

## Summary

This document summarizes the root cause analysis and fixes applied to resolve the Backstage deployment issues identified in terminal logs (lines 800-1025).

## Issues Fixed

### ✅ Issue 1: Database Name Mismatch
**Problem**: `FATAL: database "backstage" does not exist`

**Root Cause**: 
- Backstage app was trying to connect to database "backstage"
- PostgreSQL container was configured with `POSTGRES_DB: backstage_plugin_catalog`
- Database volume was initialized before `POSTGRES_DB` was set correctly
- PostgreSQL init scripts were skipped because volume already contained data

**Fix Applied**:
- Created `scripts/fix-database-issue.sh` to manually create the correct database
- Script checks if database exists and creates it if needed
- Grants proper privileges to the backstage user

**Files Modified**:
- `scripts/fix-database-issue.sh` (new)

---

### ✅ Issue 2: Missing Static Files
**Problem**: `Can't serve static app content from /app/packages/app/dist/static, directory doesn't exist`

**Root Cause**:
- Dockerfile builds frontend but may not create expected directory structure
- App-backend plugin looks for `/app/packages/app/dist/static` but structure may differ

**Fix Applied**:
- Added verification steps in Dockerfile to check dist directory structure
- Added build-time verification to ensure static files are created
- Added production-stage verification to ensure files are copied correctly
- Dockerfile now provides better error messages if static files are missing

**Files Modified**:
- `config/dockerfiles/Dockerfile.backstage`

---

### ✅ Issue 3: Health Check Failing
**Problem**: 
- `HEAD /api/catalog/health HTTP/1.1" 401` (unauthorized)
- `HEAD / HTTP/1.1" 404` (not found)

**Root Cause**:
- `/api/catalog/health` requires authentication (returns 401)
- `/` returns 404 because static files weren't being served
- Docker-compose health check tried both endpoints but both failed
- Mismatch between Dockerfile health check and docker-compose health check

**Fix Applied**:
- Updated docker-compose.yml health check to use only root endpoint `/`
- Aligned with Dockerfile health check configuration
- Root endpoint should work once static files are properly served

**Files Modified**:
- `config/docker-compose.yml`

---

### ✅ Issue 4: Missing Example Files
**Problem**: 
- `file /app/examples/entities.yaml does not exist`
- `file /app/examples/template/template.yaml does not exist`
- `file /app/examples/org.yaml does not exist`

**Root Cause**:
- `app-config.production.yaml` referenced example files that don't exist in container
- These files are not copied in the Dockerfile
- Catalog tries to load them on startup, causing warnings

**Fix Applied**:
- Commented out example file references in production config
- Added comments explaining how to add production catalog locations
- Prevents startup warnings while maintaining configuration structure

**Files Modified**:
- `backstage-instance/app-config.production.yaml`

---

## How to Apply Fixes

### Option 1: Use the Comprehensive Fix Script (Recommended)

```bash
cd /Users/julley/Agentic-coding-framework/ec2-deployment
./scripts/fix-all-issues.sh
```

This script will:
1. Fix the database issue
2. Verify environment variables
3. Check static files in container
4. Optionally rebuild the container
5. Restart services
6. Show status and logs

### Option 2: Manual Step-by-Step

#### Step 1: Fix Database
```bash
cd /Users/julley/Agentic-coding-framework/ec2-deployment
./scripts/fix-database-issue.sh
```

#### Step 2: Rebuild Backstage Container
```bash
cd /Users/julley/Agentic-coding-framework/ec2-deployment/config
docker-compose build backstage
```

#### Step 3: Restart Services
```bash
docker-compose restart postgres
sleep 5
docker-compose restart backstage
```

#### Step 4: Verify Services
```bash
docker-compose ps
docker-compose logs -f backstage
```

---

## Verification Steps

### 1. Check Database
```bash
docker exec postgres_db psql -U backstage -d backstage_plugin_catalog -c "SELECT version();"
```

Expected: Should return PostgreSQL version without errors

### 2. Check Static Files
```bash
docker exec backstage_app ls -la /app/packages/app/dist/
```

Expected: Should show dist directory with files

### 3. Check Health Status
```bash
docker-compose ps
```

Expected: All services should show "healthy" status

### 4. Check Logs
```bash
docker-compose logs --tail=50 backstage | grep -i error
```

Expected: No database connection errors, no static file errors

---

## Files Changed Summary

1. **config/docker-compose.yml**
   - Updated health check to use root endpoint only
   - Aligned with Dockerfile health check

2. **config/dockerfiles/Dockerfile.backstage**
   - Added verification steps for static files
   - Better error messages for build issues

3. **backstage-instance/app-config.production.yaml**
   - Commented out example file references
   - Added instructions for production catalog configuration

4. **scripts/fix-database-issue.sh** (new)
   - Script to create and verify database

5. **scripts/fix-all-issues.sh** (new)
   - Comprehensive fix script for all issues

6. **ROOT_CAUSE_ANALYSIS_FIX.md** (new)
   - Detailed root cause analysis document

---

## Expected Results After Fixes

1. ✅ Database `backstage_plugin_catalog` exists and is accessible
2. ✅ Static files are present in `/app/packages/app/dist/`
3. ✅ Health check passes (returns 200 instead of 404)
4. ✅ No catalog warnings about missing example files
5. ✅ Backstage container shows as "healthy"
6. ✅ Nginx can start (depends on healthy backstage)
7. ✅ All services running successfully

---

## Troubleshooting

### If Database Still Fails
- Check environment variables: `docker exec backstage_app env | grep POSTGRES`
- Verify database exists: `docker exec postgres_db psql -U backstage -l`
- Check connection: `docker exec postgres_db psql -U backstage -d backstage_plugin_catalog -c "SELECT 1;"`

### If Static Files Still Missing
- Rebuild container: `docker-compose build --no-cache backstage`
- Check build logs for frontend build errors
- Verify dist directory in builder stage

### If Health Check Still Fails
- Check if Backstage is actually running: `docker exec backstage_app ps aux | grep node`
- Check logs for startup errors: `docker-compose logs backstage`
- Verify port 7007 is listening: `docker exec backstage_app netstat -tlnp | grep 7007`

---

## Next Steps

1. Apply fixes using one of the methods above
2. Monitor logs: `docker-compose logs -f`
3. Verify all services are healthy: `docker-compose ps`
4. Test access to Backstage UI (if nginx is configured)
5. Add production catalog locations to `app-config.production.yaml` as needed

---

## Notes

- The database fix script is idempotent - safe to run multiple times
- The static files verification in Dockerfile will help catch build issues early
- Health check alignment ensures consistent behavior
- Production config cleanup prevents unnecessary warnings

