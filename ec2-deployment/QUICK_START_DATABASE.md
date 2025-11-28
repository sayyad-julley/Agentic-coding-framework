# Quick Start: Create New Database

## One-Command Solution

To create a new database and update your deployment configuration:

```bash
cd /home/ec2-user/apps  # or your deployment directory
./scripts/create-database.sh
```

That's it! The script will:
- ✅ Start PostgreSQL if needed
- ✅ Create the database with the correct name
- ✅ Update your `.env` file
- ✅ Verify the connection
- ✅ Show database information

## During Deployment

The database is automatically created when you run:

```bash
./scripts/deploy.sh
```

## What Gets Created

- **Database Name**: `backstage_plugin_catalog` (or value from `POSTGRES_DB` in `.env`)
- **Database User**: `backstage` (or value from `POSTGRES_USER` in `.env`)
- **Location**: PostgreSQL container (`postgres_db`)

## Verify It Worked

```bash
# Check database exists
docker exec postgres_db psql -U backstage -c "\l" | grep backstage_plugin_catalog

# Test connection
docker exec postgres_db psql -U backstage -d backstage_plugin_catalog -c "SELECT version();"
```

## Need Help?

See the full guide: [DATABASE_CREATION_GUIDE.md](./DATABASE_CREATION_GUIDE.md)

