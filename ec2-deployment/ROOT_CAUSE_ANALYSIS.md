# Root Cause Analysis and Fixes

## Issues Identified

### 1. Backstage Module Not Found Error
**Error**: `Cannot find module '/app/packages/backend/src/index'`

**Root Cause**: 
- The Dockerfile production stage only copied the `dist` folder, but `backstage-cli package start` requires the source files (`src/`) to be present at runtime, even in production mode.
- The `backstage-cli` tool needs access to TypeScript source files for proper module resolution and runtime execution.

**Fix Applied**:
- Updated `Dockerfile.backstage` to copy the `src/` directory to the production stage:
  ```dockerfile
  # Copy source files - backstage-cli needs them for runtime even in production
  COPY --from=builder --chown=backstage:backstage /app/packages/backend/src ./packages/backend/src
  ```

### 2. Missing App Package in Docker Container
**Error**: `Cannot find module 'app/package.json'`

**Root Cause**:
- The backend `package.json` has `"app": "link:../app"` as a dependency (workspace link)
- The Dockerfile production stage does not copy the `packages/app` directory
- At runtime, the backend tries to resolve the `app` package but it's missing from the container
- The `@backstage/plugin-app-backend` requires the app package to be present for serving the frontend bundle

**Fix Applied**:
- Updated `Dockerfile.backstage` to copy the `app` package.json to the production stage:
  ```dockerfile
  # Copy app package for workspace resolution (backend depends on it via "app": "link:../app")
  COPY --from=builder --chown=backstage:backstage /app/packages/app/package.json ./packages/app/
  ```

### 2a. Missing App Frontend Static Files
**Error**: `Can't serve static app content from /app/packages/app/dist/static, directory doesn't exist`

**Root Cause**:
- The `@backstage/plugin-app-backend` plugin needs the built frontend static files to serve the UI
- The Dockerfile only built the backend, not the frontend app
- The `packages/app/dist` directory containing the built static files was not copied to production

**Fix Applied**:
- Added frontend build step: `RUN yarn workspace app build`
- Added copy of app dist directory:
  ```dockerfile
  # Copy app dist directory (contains static files served by app-backend plugin)
  COPY --from=builder --chown=backstage:backstage /app/packages/app/dist ./packages/app/dist
  ```

### 3. PostgreSQL Database Name Mismatch
**Error**: `FATAL: database "backstage" does not exist`

**Root Cause**:
- The docker-compose.yml creates a database named `backstage_plugin_catalog` (default from `POSTGRES_DB` environment variable)
- However, the application is trying to connect to a database named `backstage`
- This mismatch occurs because:
  1. The database volume was created initially with `POSTGRES_DB=backstage` (or no POSTGRES_DB set, defaulting to "backstage")
  2. PostgreSQL only creates the database on first initialization when the volume is empty
  3. Once the volume exists, the init scripts are skipped (see log: "PostgreSQL Database directory appears to contain a database; Skipping initialization")
  4. The app-config.production.yaml correctly uses `${POSTGRES_DB}`, but if the environment variable isn't set or the database doesn't exist, it fails

**Solution**:
- The database `backstage_plugin_catalog` needs to be created manually since the volume already exists
- Use the provided script: `./scripts/create-database.sh`
- Or create manually: `docker exec -it postgres_db psql -U backstage -d postgres -c "CREATE DATABASE backstage_plugin_catalog;"`

### 4. Health Check Returning 401 (Unauthorized)
**Error**: Health check endpoint `/api/catalog/health` returns 401, causing container to be marked unhealthy

**Root Cause**:
- The `/api/catalog/health` endpoint requires authentication
- Docker health checks don't include authentication headers
- This causes the container to be marked as unhealthy even though the service is running correctly

**Fix Applied**:
- Changed health check endpoint from `/api/catalog/health` to `/` (root endpoint)
- Root endpoint doesn't require authentication and still confirms the service is responding
- Updated both Dockerfile HEALTHCHECK and docker-compose.yml healthcheck test

**Fixes Applied**:
1. Updated `backup.sh` to use the `POSTGRES_DB` environment variable instead of hardcoded "backstage"
2. Verified that `app-config.production.yaml` correctly uses `${POSTGRES_DB}` environment variable
3. Ensured docker-compose.yml has the correct default: `POSTGRES_DB: ${POSTGRES_DB:-backstage_plugin_catalog}`

**Additional Action Required**:
If the database was created with the wrong name, you can use the provided scripts:

- **Option 1** (Recommended): Use the new `create-database.sh` script:
  ```bash
  cd /home/ec2-user/apps
  ./scripts/create-database.sh
  ```
  This script will:
  - Create the database with the correct name
  - Update deployment configuration automatically
  - Verify the connection
  - Handle container startup if needed

- **Option 2**: Use the automatic initialization script:
  ```bash
  cd /home/ec2-user/apps
  ./scripts/init-database.sh
  ```

- **Option 3**: Drop and recreate the database volume (will lose data):
  ```bash
  docker-compose down -v
  docker-compose up -d
  ```

- **Option 4**: Create the database manually:
  ```bash
  docker exec -it postgres_db psql -U backstage -d postgres -c "CREATE DATABASE backstage_plugin_catalog;"
  ```

## New Database Initialization Scripts

Three scripts are available to automate database creation:

1. **`scripts/create-database.sh`** (NEW - Recommended): Comprehensive database creation script
   - Creates database with correct name
   - Updates `.env` file automatically
   - Updates deployment configuration
   - Verifies database connection
   - Handles container startup if needed
   - Called automatically during deployment

2. **`scripts/init-database.sh`**: Simple database initialization
   - Creates the database if it doesn't exist
   - Verifies connection
   - Safe to run multiple times
   - Used as fallback if create-database.sh fails

3. **`scripts/reset-database.sh`**: Database reset (destructive)
   - Drops and recreates database
   - ⚠️ **WILL DELETE ALL DATA**
   - Useful for fresh starts

All scripts:
- Read configuration from `.env` file
- Check if PostgreSQL container is running
- Wait for PostgreSQL to be ready
- Use `POSTGRES_DB` environment variable
- Verify the connection

## Files Modified

1. **`ec2-deployment/config/dockerfiles/Dockerfile.backstage`**:
   - Added copy of `src/` directory to production stage
   - Added build step for frontend app: `yarn workspace app build`
   - Added copy of `packages/app/package.json` for workspace resolution
   - Added copy of `packages/app/dist` directory for static frontend files
   - Changed health check endpoint from `/api/catalog/health` to `/` to avoid authentication issues
   - Fixed app-config file copying to use builder stage

2. **`ec2-deployment/config/docker-compose.yml`**:
   - Updated health check endpoint from `/api/catalog/health` to `/` to avoid authentication issues

2. **`ec2-deployment/scripts/backup.sh`**:
   - Updated to use `POSTGRES_DB` environment variable instead of hardcoded "backstage"

3. **`ec2-deployment/scripts/create-database.sh`** (NEW):
   - Comprehensive script to create new database
   - Automatically updates deployment configuration
   - Verifies database connection
   - Handles container startup if needed

4. **`ec2-deployment/scripts/deploy.sh`**:
   - Updated to use `create-database.sh` for database initialization
   - Falls back to `init-database.sh` if needed

## Verification Steps

1. **Rebuild the Backstage image**:
   ```bash
   docker-compose build backstage
   ```

2. **Ensure environment variables are set**:
   ```bash
   # Check if .env file exists and has POSTGRES_DB set
   cat .env | grep POSTGRES_DB
   ```

3. **Restart services**:
   ```bash
   docker-compose down
   docker-compose up -d
   ```

4. **Check logs**:
   ```bash
   docker-compose logs backstage
   docker-compose logs postgres
   ```

5. **Verify database exists**:
   ```bash
   docker exec -it postgres_db psql -U backstage -l
   ```

## Expected Behavior After Fixes

1. Backstage container should start successfully without module errors
2. Database connection should use the correct database name (`backstage_plugin_catalog`)
3. All services should be healthy and running

## Notes

- The `backstage-cli package start` command requires source files even in production, which is different from typical Node.js deployments
- Backstage automatically loads `app-config.production.yaml` when `NODE_ENV=production` is set
- The database name must match between docker-compose.yml and app-config.production.yaml

