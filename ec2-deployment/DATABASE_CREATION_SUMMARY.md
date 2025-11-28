# Database Creation and Deployment Update Summary

## What Was Created

### 1. PostgreSQL Initialization Scripts

**Location**: `config/postgres-init/`

- **`01-init-database.sql`**: SQL script that automatically creates the database when PostgreSQL container starts for the first time
- **`01-init-database.sh`**: Shell script version that uses environment variables (more flexible)

These scripts run automatically when the PostgreSQL container is first created (before any data exists).

### 2. Database Management Scripts

**Location**: `scripts/`

- **`init-database.sh`**: Manual script to ensure database exists (already existed, now documented)
- **`reset-database.sh`**: **NEW** - Script to drop and recreate the database (use with caution!)

### 3. Documentation

- **`DATABASE_SETUP.md`**: Comprehensive guide for database setup and management
- **`ROOT_CAUSE_ANALYSIS.md`**: Analysis of the original errors and fixes

## Quick Start: Create New Database

### Option 1: Automatic (Recommended for Fresh Deployment)

The database will be created automatically when you deploy:

```bash
cd /home/ec2-user/apps
./scripts/deploy.sh
```

The deployment script will:
1. Start PostgreSQL container
2. Run initialization scripts automatically
3. Verify database creation

### Option 2: Manual Initialization

If you need to create the database manually:

```bash
cd /home/ec2-user/apps
./scripts/init-database.sh
```

### Option 3: Reset Existing Database

**⚠️ WARNING: This deletes all data!**

If you need to start fresh:

```bash
cd /home/ec2-user/apps
./scripts/reset-database.sh
```

This will:
1. Ask for confirmation
2. Drop the existing database
3. Create a new database with the correct name
4. Verify the connection

## Configuration

The database name is controlled by the `POSTGRES_DB` environment variable in your `.env` file:

```bash
# In .env file
POSTGRES_DB=backstage_plugin_catalog
```

Default value: `backstage_plugin_catalog`

## Verification

After creating the database, verify it works:

```bash
# Check if database exists
docker exec postgres_db psql -U backstage -l

# Test connection
docker exec postgres_db psql -U backstage -d backstage_plugin_catalog -c "SELECT version();"
```

## Files Modified

1. **`config/docker-compose.yml`**: 
   - Already had postgres-init mount (verified correct)

2. **`config/postgres-init/01-init-database.sql`**: 
   - Updated to grant privileges

3. **`scripts/deploy.sh`**: 
   - Enhanced database initialization section
   - Added better error handling and guidance

4. **`scripts/backup.sh`**: 
   - Already updated to use `POSTGRES_DB` environment variable

## Next Steps

1. **If deploying fresh**:
   ```bash
   ./scripts/deploy.sh
   ```
   The database will be created automatically.

2. **If fixing existing deployment**:
   ```bash
   # Option A: Just create the database if it doesn't exist
   ./scripts/init-database.sh
   
   # Option B: Reset everything (loses data)
   ./scripts/reset-database.sh
   ```

3. **Verify everything works**:
   ```bash
   docker-compose logs backstage
   docker-compose logs postgres
   ```

## Troubleshooting

If you still see database errors:

1. **Check environment variables**:
   ```bash
   cat .env | grep POSTGRES
   ```

2. **Check what database actually exists**:
   ```bash
   docker exec postgres_db psql -U backstage -l
   ```

3. **Check Backstage logs**:
   ```bash
   docker-compose logs backstage | grep -i database
   ```

4. **See full troubleshooting guide**: `DATABASE_SETUP.md`

## Summary

✅ Automatic database creation on first deployment
✅ Manual database initialization script
✅ Database reset script (with safety confirmation)
✅ Comprehensive documentation
✅ Environment variable support
✅ Proper error handling and verification

The database will now be created automatically with the correct name (`backstage_plugin_catalog`) when you deploy, and you have tools to manage it manually if needed.

