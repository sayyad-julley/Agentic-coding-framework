# Root Cause Analysis & Fixes

## Issues Identified from Terminal Logs (Lines 800-1025)

### Issue 1: Database Name Mismatch ⚠️ CRITICAL
**Error**: `FATAL: database "backstage" does not exist` (repeated in logs)

**Root Cause**:
- Backstage app is trying to connect to database named `"backstage"`
- PostgreSQL container is configured with `POSTGRES_DB: backstage_plugin_catalog`
- Database volume was initialized before `POSTGRES_DB` was set correctly
- PostgreSQL skips initialization scripts when volume already contains data
- Log shows: "PostgreSQL Database directory appears to contain a database; Skipping initialization"

**Impact**: Backstage cannot connect to database → fails to start → marked unhealthy

**Fix**: Create the correct database manually since init scripts were skipped

---

### Issue 2: Missing Static Files ⚠️ CRITICAL
**Error**: `Can't serve static app content from /app/packages/app/dist/static, directory doesn't exist`

**Root Cause**:
- Dockerfile copies `/app/packages/app/dist` but app expects `/app/packages/app/dist/static`
- The build process may not be creating the `static` subdirectory
- Or the directory structure is different than expected

**Impact**: Backstage cannot serve frontend UI → health check fails → container marked unhealthy

**Fix**: Verify build process creates correct directory structure, ensure static files are copied correctly

---

### Issue 3: Health Check Failing ⚠️ CRITICAL
**Error**: 
- `HEAD /api/catalog/health HTTP/1.1" 401` (unauthorized)
- `HEAD / HTTP/1.1" 404` (not found)

**Root Cause**:
- `/api/catalog/health` requires authentication (returns 401)
- `/` returns 404 because static files aren't being served
- Docker-compose health check tries both endpoints but both fail
- Dockerfile health check only uses `/` which also fails due to missing static files

**Impact**: Container marked unhealthy → dependent services (nginx) cannot start

**Fix**: 
1. Fix static files issue first (Issue 2)
2. Align health check endpoints between docker-compose and Dockerfile
3. Use a health endpoint that doesn't require authentication

---

### Issue 4: Missing Example Files ⚠️ WARNING
**Error**: 
- `file /app/examples/entities.yaml does not exist`
- `file /app/examples/template/template.yaml does not exist`
- `file /app/examples/org.yaml does not exist`

**Root Cause**:
- `app-config.production.yaml` references example files that don't exist in container
- These files are not copied in the Dockerfile
- Catalog tries to load them on startup

**Impact**: Non-critical warnings, but should be fixed for clean startup

**Fix**: Remove or comment out example file references in production config

---

## Fix Implementation

### Fix 1: Database Creation Script
Create a script to ensure the correct database exists.

### Fix 2: Static Files Verification
Update Dockerfile to verify static directory structure after build.

### Fix 3: Health Check Alignment
Update docker-compose health check to match Dockerfile and use working endpoint.

### Fix 4: Production Config Cleanup
Remove example file references from production configuration.

---

## Chain of Failures

1. Database doesn't exist → Backstage can't connect
2. Static files missing → Backstage can't serve UI
3. Health check fails → Container marked unhealthy
4. Nginx depends on healthy backstage → Deployment fails

## Resolution Order

1. **First**: Create the database (`backstage_plugin_catalog`)
2. **Second**: Fix static files issue (verify build and copy process)
3. **Third**: Fix health check configuration
4. **Fourth**: Clean up production config (remove example file references)

