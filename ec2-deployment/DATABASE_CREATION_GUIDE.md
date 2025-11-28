# Database Creation and Deployment Update Guide

## Overview

This guide explains how to create a new database and update the deployment configuration for the Backstage application.

## Quick Start: Create New Database

### Option 1: Automatic (During Deployment)

The database is automatically created when you run the deployment script:

```bash
cd /home/ec2-user/apps  # or your deployment directory
./scripts/deploy.sh
```

The deployment script will:
1. Start PostgreSQL container
2. Automatically create the database using `create-database.sh`
3. Update deployment configuration
4. Verify the database connection

### Option 2: Manual Creation (Standalone)

To create the database manually without running the full deployment:

```bash
cd /home/ec2-user/apps  # or your deployment directory
./scripts/create-database.sh
```

This script will:
- Check if PostgreSQL container is running (start it if needed)
- Wait for PostgreSQL to be ready
- Create the database if it doesn't exist
- Update `.env` file with correct database name
- Verify the database connection
- Show database information

## Database Configuration

### Environment Variables

The database name is controlled by the `POSTGRES_DB` environment variable in your `.env` file:

```bash
# In .env file
POSTGRES_USER=backstage
POSTGRES_PASSWORD=your_secure_password
POSTGRES_DB=backstage_plugin_catalog
```

**Default value**: `backstage_plugin_catalog`

### Configuration Files

The database name is used in:

1. **docker-compose.yml**: Creates the database on first initialization
   ```yaml
   environment:
     POSTGRES_DB: ${POSTGRES_DB:-backstage_plugin_catalog}
   ```

2. **app-config.production.yaml**: Backstage connection configuration
   ```yaml
   database:
     connection:
       database: ${POSTGRES_DB}
   ```

3. **All database scripts**: Use the `POSTGRES_DB` environment variable

## Scripts Available

### 1. `create-database.sh` (Recommended)

**Purpose**: Create a new database and update deployment configuration

**Usage**:
```bash
./scripts/create-database.sh
```

**Features**:
- Creates database with correct name
- Updates `.env` file automatically
- Verifies database connection
- Shows database information
- Handles container startup if needed

### 2. `init-database.sh`

**Purpose**: Initialize database (ensures it exists)

**Usage**:
```bash
./scripts/init-database.sh
```

**Features**:
- Checks if database exists
- Creates database if missing
- Verifies connection
- Simpler than create-database.sh (no config updates)

### 3. `reset-database.sh`

**Purpose**: Drop and recreate database (⚠️ **WILL DELETE ALL DATA**)

**Usage**:
```bash
./scripts/reset-database.sh
```

**Features**:
- Asks for confirmation
- Drops existing database
- Creates new database
- Grants privileges

## Step-by-Step: Create New Database

### Step 1: Set Database Name (Optional)

If you want to use a custom database name, update your `.env` file:

```bash
# Edit .env file
nano .env

# Set POSTGRES_DB
POSTGRES_DB=backstage_plugin_catalog
```

### Step 2: Run Database Creation Script

```bash
cd /home/ec2-user/apps
./scripts/create-database.sh
```

### Step 3: Verify Database

```bash
# List all databases
docker exec -it postgres_db psql -U backstage -c "\l"

# Connect to database
docker exec -it postgres_db psql -U backstage -d backstage_plugin_catalog

# Test connection
docker exec postgres_db psql -U backstage -d backstage_plugin_catalog -c "SELECT version();"
```

### Step 4: Restart Backstage (if needed)

If Backstage was already running, restart it to pick up the new database:

```bash
docker-compose restart backstage
```

## Troubleshooting

### Database Already Exists

If the database already exists, the script will:
- Show a message that it already exists
- Skip creation
- Still verify the connection
- Update configuration if needed

### Container Not Running

The script will automatically:
- Detect if PostgreSQL container is not running
- Start it using docker-compose
- Wait for it to be ready
- Continue with database creation

### Wrong Database Name

If the database was created with the wrong name:

1. **Option A**: Drop and recreate (⚠️ **WILL DELETE DATA**)
   ```bash
   ./scripts/reset-database.sh
   ```

2. **Option B**: Create new database with correct name
   ```bash
   # Update .env with correct name
   POSTGRES_DB=backstage_plugin_catalog
   
   # Create database
   ./scripts/create-database.sh
   ```

### Connection Issues

If you see connection errors:

1. **Check container is running**:
   ```bash
   docker ps | grep postgres_db
   ```

2. **Check PostgreSQL is ready**:
   ```bash
   docker exec postgres_db pg_isready -U backstage
   ```

3. **Check environment variables**:
   ```bash
   docker exec postgres_db env | grep POSTGRES
   ```

4. **Check database exists**:
   ```bash
   docker exec postgres_db psql -U backstage -c "\l"
   ```

## Integration with Deployment

The `deploy.sh` script automatically calls `create-database.sh` during deployment:

```bash
# Full deployment (includes database creation)
./scripts/deploy.sh
```

The deployment process:
1. Builds Docker images
2. Starts services
3. Waits for PostgreSQL
4. Runs `create-database.sh`
5. Verifies all services are healthy

## Best Practices

1. **Always use environment variables**: Don't hardcode database names
2. **Use create-database.sh for new deployments**: It handles everything automatically
3. **Verify after creation**: Always check the database connection
4. **Backup before reset**: Use `backup.sh` before running `reset-database.sh`
5. **Keep .env file secure**: Don't commit passwords to version control

## Related Files

- `scripts/create-database.sh` - Main database creation script
- `scripts/init-database.sh` - Simple database initialization
- `scripts/reset-database.sh` - Database reset (destructive)
- `scripts/backup.sh` - Database backup
- `config/postgres-init/01-init-database.sh` - Automatic initialization on first container start
- `config/docker-compose.yml` - Docker Compose configuration
- `backstage-instance/app-config.production.yaml` - Backstage production config

## Summary

The new `create-database.sh` script provides a comprehensive solution for:
- ✅ Creating new databases
- ✅ Updating deployment configuration
- ✅ Verifying database setup
- ✅ Handling edge cases automatically

Use it during deployment or run it manually whenever you need to create or update the database configuration.

