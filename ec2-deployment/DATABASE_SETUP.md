# Database Setup and Management Guide

## Overview

This guide explains how to set up and manage the PostgreSQL database for the Backstage deployment.

## Database Configuration

The default database configuration is:
- **Database Name**: `backstage_plugin_catalog`
- **User**: `backstage`
- **Password**: Set in `.env` file (default: `backstage`)

These values can be customized by setting environment variables in the `.env` file:
```bash
POSTGRES_USER=backstage
POSTGRES_PASSWORD=your_secure_password
POSTGRES_DB=backstage_plugin_catalog
```

## Automatic Database Initialization

The database is automatically initialized in two ways:

### 1. PostgreSQL Init Scripts (First-time setup)
When the PostgreSQL container starts for the first time, it automatically runs scripts in `/docker-entrypoint-initdb.d/`. 

The `config/postgres-init/` directory contains:
- `01-init-database.sql` - SQL script that creates the database if it doesn't exist
- `01-init-database.sh` - Shell script for more complex initialization (uses environment variables)

These scripts are mounted into the container via docker-compose.yml.

### 2. Deployment Script Initialization
The `deploy.sh` script also runs `scripts/init-database.sh` after starting services to ensure the database exists.

## Manual Database Operations

### Initialize/Create Database

If the database doesn't exist or you need to ensure it's created:

```bash
cd /home/ec2-user/apps  # or your deployment directory
./scripts/init-database.sh
```

This script will:
1. Check if the PostgreSQL container is running
2. Wait for PostgreSQL to be ready
3. Check if the database exists
4. Create the database if it doesn't exist
5. Verify the connection

### Reset/Recreate Database

**⚠️ WARNING: This will delete all data in the database!**

To drop and recreate the database with a fresh start:

```bash
cd /home/ec2-user/apps
./scripts/reset-database.sh
```

This script will:
1. Ask for confirmation
2. Terminate all connections to the database
3. Drop the existing database
4. Create a new database
5. Grant privileges
6. Verify the connection

### Check Database Status

```bash
# List all databases
docker exec postgres_db psql -U backstage -l

# Connect to the database
docker exec -it postgres_db psql -U backstage -d backstage_plugin_catalog

# Check database connection info
docker exec postgres_db psql -U backstage -d backstage_plugin_catalog -c "\conninfo"
```

### Backup Database

```bash
./scripts/backup.sh
```

This creates a backup in `/home/ec2-user/backups/` with timestamp.

## Troubleshooting

### Database "backstage" does not exist

If you see errors about database "backstage" not existing, but your configuration uses "backstage_plugin_catalog":

1. **Check environment variables**:
   ```bash
   cat .env | grep POSTGRES_DB
   ```

2. **Verify docker-compose is using the correct value**:
   ```bash
   docker-compose config | grep POSTGRES_DB
   ```

3. **Check what database actually exists**:
   ```bash
   docker exec postgres_db psql -U backstage -l
   ```

4. **Create the database manually** (if it doesn't exist):
   ```bash
   docker exec postgres_db psql -U backstage -d postgres -c "CREATE DATABASE backstage_plugin_catalog;"
   ```

5. **Or reset the database**:
   ```bash
   ./scripts/reset-database.sh
   ```

### Database was created with wrong name

If the database was created with a different name (e.g., "backstage" instead of "backstage_plugin_catalog"):

**Option 1: Reset the database** (loses all data):
```bash
./scripts/reset-database.sh
```

**Option 2: Drop and recreate volume** (loses all data):
```bash
docker-compose down -v
docker-compose up -d postgres
# Wait for PostgreSQL to initialize, then run:
./scripts/init-database.sh
```

**Option 3: Rename the database** (keeps data):
```bash
# Connect to PostgreSQL
docker exec -it postgres_db psql -U backstage -d postgres

# Terminate connections to old database
SELECT pg_terminate_backend(pg_stat_activity.pid)
FROM pg_stat_activity
WHERE pg_stat_activity.datname = 'backstage'
AND pid <> pg_backend_pid();

# Rename database
ALTER DATABASE backstage RENAME TO backstage_plugin_catalog;
```

### PostgreSQL container not starting

1. **Check logs**:
   ```bash
   docker-compose logs postgres
   ```

2. **Check if port is already in use**:
   ```bash
   netstat -tuln | grep 5432
   ```

3. **Check volume permissions**:
   ```bash
   docker volume inspect t3small_apps_postgres_data
   ```

## Environment Variables

The following environment variables control database configuration:

| Variable | Default | Description |
|----------|---------|-------------|
| `POSTGRES_USER` | `backstage` | PostgreSQL username |
| `POSTGRES_PASSWORD` | `backstage` | PostgreSQL password |
| `POSTGRES_DB` | `backstage_plugin_catalog` | Database name |
| `POSTGRES_HOST` | `postgres` | Database host (container name) |
| `POSTGRES_PORT` | `5432` | Database port |

Set these in your `.env` file before running `deploy.sh`.

## Files Reference

- `config/postgres-init/01-init-database.sql` - SQL initialization script
- `config/postgres-init/01-init-database.sh` - Shell initialization script
- `scripts/init-database.sh` - Manual database initialization script
- `scripts/reset-database.sh` - Database reset/recreation script
- `scripts/backup.sh` - Database backup script

## Best Practices

1. **Always backup before resetting**: Use `./scripts/backup.sh` before running `reset-database.sh`
2. **Use environment variables**: Don't hardcode database names in scripts
3. **Check logs**: Always check `docker-compose logs postgres` if there are issues
4. **Verify configuration**: Ensure `.env` file has correct values before deployment
5. **Test connection**: After setup, verify the connection works:
   ```bash
   docker exec postgres_db psql -U backstage -d backstage_plugin_catalog -c "SELECT 1;"
   ```

