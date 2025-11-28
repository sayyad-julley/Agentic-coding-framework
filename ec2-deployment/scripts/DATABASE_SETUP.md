# Database Setup and Management

This document describes how to set up and manage the PostgreSQL database for the Backstage deployment.

## Automatic Database Initialization

The deployment process automatically initializes the database using `scripts/init-database.sh`. This script:

1. Checks if the PostgreSQL container is running
2. Waits for PostgreSQL to be ready
3. Creates the database if it doesn't exist
4. Verifies the connection

The script is called automatically during `deploy.sh`, but can also be run manually:

```bash
cd /home/ec2-user/apps
./scripts/init-database.sh
```

## Database Configuration

The database name is configured via the `POSTGRES_DB` environment variable in `.env`:

```bash
POSTGRES_DB=backstage_plugin_catalog
```

This value is used by:
- `docker-compose.yml` - Creates the database on first initialization
- `app-config.production.yaml` - Backstage connection configuration
- All database scripts

## Manual Database Management

### Create Database Manually

If you need to create the database manually:

```bash
# Using the init script (recommended)
./scripts/init-database.sh

# Or using psql directly
docker exec -it postgres_db psql -U backstage -d postgres -c "CREATE DATABASE backstage_plugin_catalog;"
```

### Fix Database Issues

If the database was created with the wrong name or you need to recreate it:

```bash
./scripts/fix-database.sh
```

This interactive script will:
- Show all existing databases
- Create the database if it doesn't exist
- Optionally drop and recreate the database

### List All Databases

```bash
docker exec -it postgres_db psql -U backstage -c "\l"
```

### Connect to Database

```bash
docker exec -it postgres_db psql -U backstage -d backstage_plugin_catalog
```

### Drop and Recreate Database (⚠️ Will lose all data)

```bash
# Stop services
docker-compose down

# Remove volume (⚠️ This deletes all data)
docker volume rm t3small_apps_postgres_data

# Start services (will create new database)
docker-compose up -d

# Initialize database
./scripts/init-database.sh
```

## Troubleshooting

### Database doesn't exist error

If you see `FATAL: database "backstage" does not exist`:

1. Check the database name in `.env`:
   ```bash
   grep POSTGRES_DB .env
   ```

2. Verify the database exists:
   ```bash
   docker exec -it postgres_db psql -U backstage -c "\l"
   ```

3. Create the database:
   ```bash
   ./scripts/init-database.sh
   ```

### Database connection errors

1. Check if PostgreSQL is running:
   ```bash
   docker ps | grep postgres_db
   ```

2. Check PostgreSQL logs:
   ```bash
   docker-compose logs postgres
   ```

3. Verify environment variables:
   ```bash
   docker exec postgres_db env | grep POSTGRES
   ```

### Database name mismatch

If the database was created with a different name:

1. List all databases:
   ```bash
   docker exec -it postgres_db psql -U backstage -c "\l"
   ```

2. Use the fix script:
   ```bash
   ./scripts/fix-database.sh
   ```

3. Or create the correct database manually:
   ```bash
   docker exec -it postgres_db psql -U backstage -d postgres -c "CREATE DATABASE backstage_plugin_catalog;"
   ```

## Backup and Restore

### Backup Database

```bash
./scripts/backup.sh
```

Or manually:
```bash
docker exec postgres_db pg_dump -U backstage -d backstage_plugin_catalog > backup.sql
```

### Restore Database

```bash
docker exec -i postgres_db psql -U backstage -d backstage_plugin_catalog < backup.sql
```

## Environment Variables

The following environment variables control the database setup:

- `POSTGRES_USER`: Database user (default: `backstage`)
- `POSTGRES_PASSWORD`: Database password (default: `backstage`)
- `POSTGRES_DB`: Database name (default: `backstage_plugin_catalog`)
- `POSTGRES_HOST`: Database host (default: `postgres` in docker-compose)
- `POSTGRES_PORT`: Database port (default: `5432`)

These are set in the `.env` file and used by both `docker-compose.yml` and `app-config.production.yaml`.

