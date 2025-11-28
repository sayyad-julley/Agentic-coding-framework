# Next Steps - Deployment Complete ✅

## Current Status

All services are now running successfully:
- ✅ **PostgreSQL**: Healthy
- ✅ **Mintlify Docs**: Healthy  
- ✅ **Backstage**: Healthy
- ✅ **Nginx**: Starting (will be healthy shortly)

## Immediate Actions

### 1. Verify Application Access

Test that your applications are accessible:

```bash
# Get your server IP (if on EC2)
PUBLIC_IP=$(curl -s http://169.254.169.254/latest/meta-data/public-ipv4)
echo "Server IP: $PUBLIC_IP"

# Test endpoints
curl -I http://localhost/health          # Health check
curl -I http://localhost/                 # Mintlify docs
curl -I http://localhost/backstage         # Backstage
```

Or from your local machine (replace with your server IP):
```bash
curl -I http://YOUR_SERVER_IP/health
curl -I http://YOUR_SERVER_IP/
curl -I http://YOUR_SERVER_IP/backstage
```

### 2. Access the Applications

**Mintlify Documentation**:
- URL: `http://YOUR_SERVER_IP/` or `http://YOUR_SERVER_IP/docs`
- Status: Should be accessible immediately

**Backstage**:
- URL: `http://YOUR_SERVER_IP/backstage`
- Default login: Guest mode (no authentication required)
- Status: Should be accessible immediately

### 3. Monitor Service Health

```bash
cd /Users/julley/Agentic-coding-framework/ec2-deployment/config

# Check all services status
docker-compose ps

# Watch logs in real-time
docker-compose logs -f

# Check specific service logs
docker-compose logs -f backstage
docker-compose logs -f mintlify
docker-compose logs -f nginx
docker-compose logs -f postgres
```

## Configuration & Customization

### 4. Configure Backstage Catalog

The current warnings about missing example files are non-critical. To add catalog entities:

**Option A: Add example files to Backstage instance**

```bash
# On your local machine or in the backstage-instance repo
cd backstage-instance

# Create example entities
mkdir -p examples
# Add your entities.yaml, org.yaml, and template files
```

**Option B: Configure catalog locations in app-config.production.yaml**

Edit `backstage-instance/app-config.production.yaml`:

```yaml
catalog:
  locations:
    # Add your catalog locations here
    - type: url
      target: https://github.com/your-org/your-catalog/blob/main/catalog-info.yaml
```

Then rebuild:
```bash
cd config
docker-compose build backstage
docker-compose up -d backstage
```

### 5. Set Up Authentication (Optional)

Currently using guest authentication. To add proper auth:

1. Edit `backstage-instance/app-config.production.yaml`
2. Configure your auth provider (GitHub, Google, etc.)
3. Rebuild and restart Backstage

### 6. Configure Environment Variables

Update `.env` file in the deployment directory:

```bash
cd /Users/julley/Agentic-coding-framework/ec2-deployment
cat .env

# Edit if needed
nano .env  # or use your preferred editor
```

Key variables:
- `POSTGRES_USER`: Database user (default: backstage)
- `POSTGRES_PASSWORD`: Database password (change from default!)
- `POSTGRES_DB`: Database name (default: backstage_plugin_catalog)

After changes, restart services:
```bash
cd config
docker-compose restart
```

## Security & Production Readiness

### 7. Set Up SSL/HTTPS (Recommended for Production)

**Option A: Let's Encrypt with Certbot**

```bash
# Install certbot on the server
sudo apt-get update
sudo apt-get install certbot python3-certbot-nginx

# Generate certificate
sudo certbot --nginx -d your-domain.com

# Certbot will automatically update nginx.conf
```

**Option B: Use existing certificates**

1. Place certificates in `config/ssl/` directory
2. Update `config/nginx.conf` to use SSL
3. Restart nginx: `docker-compose restart nginx`

### 8. Change Default Passwords

**IMPORTANT**: Change default database password:

```bash
# Update .env file
POSTGRES_PASSWORD=your_secure_password_here

# Restart services
cd config
docker-compose down
docker-compose up -d
```

### 9. Configure Firewall Rules

Ensure only necessary ports are open:

```bash
# On EC2, configure security group:
# - Port 80 (HTTP): Open to 0.0.0.0/0 or specific IPs
# - Port 443 (HTTPS): Open to 0.0.0.0/0 or specific IPs
# - Port 22 (SSH): Open only to your IP
# - Close all other ports
```

## Monitoring & Maintenance

### 10. Set Up Automated Backups

```bash
cd /Users/julley/Agentic-coding-framework/ec2-deployment

# Make backup script executable
chmod +x scripts/backup.sh

# Test backup
./scripts/backup.sh

# Set up cron job (on the server)
crontab -e
# Add: 0 2 * * * /path/to/backup.sh >> /path/to/backup.log 2>&1
```

### 11. Monitor Resource Usage

```bash
# Check container resource usage
docker stats

# Check disk space
df -h

# Check memory
free -h

# Monitor logs
cd config
docker-compose logs --tail=100 -f
```

### 12. Set Up Health Monitoring

Create a simple monitoring script or use the provided one:

```bash
# Use the monitor script
./scripts/monitor.sh

# Or create a simple health check
curl -f http://localhost/health || echo "Health check failed!"
```

## Performance Optimization

### 13. Optimize Backstage Performance

If Backstage is slow:

1. **Increase memory** (if available):
   ```yaml
   # In docker-compose.yml
   backstage:
     mem_limit: 1536m  # Increase from 1024m
   ```

2. **Enable caching** in `app-config.production.yaml`

3. **Optimize database queries** - ensure proper indexes

### 14. Optimize Docker Resources

Review and adjust resource limits in `config/docker-compose.yml` based on your instance size.

## Troubleshooting

### Common Issues

**Issue**: Services not accessible
- **Check**: `docker-compose ps` - all should be healthy
- **Check**: `docker-compose logs` for errors
- **Check**: Firewall/security group rules

**Issue**: Out of memory
- **Solution**: Check `docker stats` and adjust limits
- **Solution**: Ensure swap file is active

**Issue**: Database connection errors
- **Solution**: Run `./scripts/fix-current-issues.sh`
- **Solution**: Verify `.env` file has correct database name

**Issue**: Static files missing
- **Solution**: Rebuild Backstage: `docker-compose build backstage`

## Useful Commands Reference

```bash
# Service management
cd config
docker-compose ps                    # Status
docker-compose restart               # Restart all
docker-compose restart backstage     # Restart specific service
docker-compose logs -f               # Follow logs
docker-compose down                  # Stop all
docker-compose up -d                 # Start all

# Database management
docker exec -it postgres_db psql -U backstage -d backstage_plugin_catalog
./scripts/fix-current-issues.sh     # Fix common issues
./scripts/backup.sh                 # Backup database

# Monitoring
docker stats                         # Resource usage
docker-compose logs --tail=50        # Recent logs
curl http://localhost/health         # Health check
```

## Documentation

- **Root Cause Analysis**: `ROOT_CAUSE_ANALYSIS_CURRENT.md`
- **Quick Fix Guide**: `QUICK_FIX_GUIDE.md`
- **Error Analysis**: `ERROR_ANALYSIS_SUMMARY.md`
- **Database Setup**: `DATABASE_SETUP.md`
- **Deployment Guide**: `README.md`

## Next Level Enhancements

1. **Set up CI/CD** for automatic deployments
2. **Add monitoring tools** (Prometheus, Grafana)
3. **Set up log aggregation** (ELK stack, CloudWatch)
4. **Configure auto-scaling** (if using multiple instances)
5. **Add backup automation** to S3 or other storage
6. **Set up alerts** for service failures
7. **Configure custom domains** with DNS
8. **Add authentication providers** to Backstage
9. **Set up TechDocs** for documentation
10. **Configure software templates** in Backstage

## Support

If you encounter issues:

1. Check the logs: `docker-compose logs`
2. Run the fix script: `./scripts/fix-current-issues.sh`
3. Review the root cause analysis documents
4. Check service status: `docker-compose ps`

---

**Deployment Status**: ✅ All services operational
**Last Updated**: 2025-11-28
**Next Review**: Monitor for 24-48 hours to ensure stability

