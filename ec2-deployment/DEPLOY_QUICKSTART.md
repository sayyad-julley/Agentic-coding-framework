# Quick Deployment Guide

## Prerequisites Check

✅ GitHub configuration is already set:
- Mintlify Username: `r`
- Mintlify Repo: `docs`
- Backstage Username: `s`
- Backstage Repo: `backstage-instance`

## Step 1: Navigate to Scripts Directory

```bash
cd ec2-deployment/scripts
```

## Step 2: Load Configuration

```bash
source deployment-config.env
```

This loads your EC2 instance details and GitHub configuration.

## Step 3: Copy Files to EC2 Instance

Copy the necessary deployment files to your EC2 instance:

```bash
# Copy main configuration files
scp -i ${KEY_PAIR_NAME}.pem \
    ../config/docker-compose.yml \
    ../config/nginx.conf \
    ../scripts/deploy.sh \
    ../scripts/backup.sh \
    ../scripts/monitor.sh \
    ec2-user@${PUBLIC_IP}:/home/ec2-user/

# Copy dockerfiles directory
scp -i ${KEY_PAIR_NAME}.pem -r \
    ../config/dockerfiles \
    ec2-user@${PUBLIC_IP}:/home/ec2-user/
```

**Note**: If you don't have a `.env` file, the deploy script will create a default one.

## Step 4: Connect to EC2 Instance

```bash
./connect.sh
```

Or manually:
```bash
ssh -i ${KEY_PAIR_NAME}.pem ec2-user@${PUBLIC_IP}
```

## Step 5: Run Deployment on EC2 Instance

Once connected to the EC2 instance, run:

```bash
# Make scripts executable
chmod +x deploy.sh backup.sh monitor.sh

# Export GitHub configuration (if not already set)
export MINTLIFY_GITHUB_USERNAME="ruchithaab-byte"
export MINTLIFY_REPO="docs"
export BACKSTAGE_GITHUB_USERNAME="sayyad-julley"
export BACKSTAGE_REPO="backstage-instance"

# Run the deployment script
./deploy.sh
```

The deployment script will:
1. ✅ Check system resources
2. ✅ Clone/update your Mintlify repository from GitHub
3. ✅ Set up Docker configuration
4. ✅ Build Docker images
5. ✅ Start all services (PostgreSQL, Backstage, Mintlify, Nginx)
6. ✅ Perform health checks
7. ✅ Display access URLs

**Expected Duration**: 20-30 minutes on t3.small instance (Backstage build takes longer)

## Step 6: Verify Deployment

After deployment completes, you should see output like:

```
🌐 Access URLs:
   Mintlify Docs: http://3.236.215.225
   Mintlify Docs (alt): http://3.236.215.225/docs
   Backstage: http://3.236.215.225/backstage
   Health Check: http://3.236.215.225/health
```

### Test from Local Machine

```bash
# Test health endpoint
curl http://${PUBLIC_IP}/health

# Test Mintlify
curl http://${PUBLIC_IP}

# Test Backstage
curl http://${PUBLIC_IP}/backstage
```

### Check Container Status

On the EC2 instance:
```bash
cd /home/ec2-user/apps
docker-compose ps
```

All containers should show "Up" status.

## Troubleshooting

### If deployment fails:

1. **Check logs**:
   ```bash
   docker-compose logs
   ```

2. **Check system resources**:
   ```bash
   free -h
   df -h
   ```

3. **Verify GitHub repository access**:
   - Ensure the repositories `r/docs` and `s/backstage-instance` exist and are accessible
   - If they're private, you may need to set up SSH keys or use a personal access token

4. **Check Docker**:
   ```bash
   docker --version
   docker-compose --version
   ```

### Common Issues

**Issue**: Repository clone fails
- **Solution**: Verify the repository name and that it's public or you have access

**Issue**: Out of memory
- **Solution**: Check swap file is active: `swapon --show`

**Issue**: Services not starting
- **Solution**: Check logs: `docker-compose logs <service-name>`

## Next Steps

After successful deployment:

1. **Set up automated backups** (optional):
   ```bash
   crontab -e
   # Add: 0 2 * * * /home/ec2-user/backup.sh >> /home/ec2-user/backup.log 2>&1
   ```

2. **Monitor deployment**:
   ```bash
   /home/ec2-user/monitor.sh
   ```

3. **View logs**:
   ```bash
   cd /home/ec2-user/apps
   docker-compose logs -f
   ```

## Management Commands

### Restart Services
```bash
cd /home/ec2-user/apps
docker-compose restart
```

### Stop Services
```bash
cd /home/ec2-user/apps
docker-compose down
```

### Start Services
```bash
cd /home/ec2-user/apps
docker-compose up -d
```

### View Logs
```bash
cd /home/ec2-user/apps
docker-compose logs -f mintlify
docker-compose logs -f backstage
docker-compose logs -f postgres
docker-compose logs -f nginx
```

## Access Your Applications

- **Mintlify Docs**: http://3.236.215.225
- **Backstage**: http://3.236.215.225/backstage
- **Health Check**: http://3.236.215.225/health

