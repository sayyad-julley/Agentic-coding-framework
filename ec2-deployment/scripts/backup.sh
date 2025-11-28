#!/bin/bash

set -e

# Configuration
BACKUP_DIR="/home/ec2-user/backups"
DATE=$(date +%Y%m%d_%H%M%S)
RETENTION_DAYS=7

echo "🔄 Starting backup process..."

# Create backup directory
mkdir -p "$BACKUP_DIR"

# Backup PostgreSQL database
echo "📦 Backing up PostgreSQL database..."

if docker ps | grep -q postgres_db; then
    # Get database name from environment or use default
    DB_NAME="${POSTGRES_DB:-backstage_plugin_catalog}"
    docker exec postgres_db pg_dump -U backstage -d "$DB_NAME" > "$BACKUP_DIR/postgres_backup_$DATE.sql"
    echo "✅ Database backup created: postgres_backup_$DATE.sql"
else
    echo "⚠️  PostgreSQL container is not running. Skipping database backup."
fi

# Backup Docker volumes
echo "📦 Backing up Docker volumes..."

if docker volume ls | grep -q t3small_apps_postgres_data; then
    docker run --rm \
        -v t3small_apps_postgres_data:/data \
        -v "$BACKUP_DIR":/backup \
        alpine tar czf /backup/postgres_volume_$DATE.tar.gz -C /data .
    echo "✅ Volume backup created: postgres_volume_$DATE.tar.gz"
else
    echo "⚠️  PostgreSQL volume not found. Skipping volume backup."
fi

# Backup application configurations
echo "📦 Backing up configurations..."

if [ -d "/home/ec2-user/apps" ]; then
    cd /home/ec2-user/apps
    tar czf "$BACKUP_DIR/app_config_$DATE.tar.gz" docker-compose.yml nginx.conf .env 2>/dev/null || {
        echo "⚠️  Some configuration files may be missing"
    }
    echo "✅ Configuration backup created: app_config_$DATE.tar.gz"
else
    echo "⚠️  Application directory not found. Skipping configuration backup."
fi

# Clean up old backups
echo "🧹 Cleaning up old backups..."

find "$BACKUP_DIR" -name "*.sql" -mtime +$RETENTION_DAYS -delete 2>/dev/null || true
find "$BACKUP_DIR" -name "*.tar.gz" -mtime +$RETENTION_DAYS -delete 2>/dev/null || true

# Show backup status
echo ""
echo "✅ Backup completed: $DATE"
echo ""
echo "📊 Backup directory contents:"
ls -lh "$BACKUP_DIR" 2>/dev/null || echo "No backups found"
echo ""
echo "💾 Disk usage:"
df -h "$BACKUP_DIR"

