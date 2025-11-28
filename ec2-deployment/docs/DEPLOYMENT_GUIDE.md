# Complete Step-by-Step Deployment Guide

## EC2 t3.small + Docker (No RDS, No ALB)

This guide provides comprehensive instructions for deploying Mintlify docs and Backstage on a single EC2 t3.small instance using Docker containers with Nginx as a reverse proxy.

## Prerequisites

### 1. Verify AWS CLI Installation

```bash
aws --version
aws sts get-caller-identity
```

### 2. Set Environment Variables

```bash
export AWS_REGION="us-east-1"
export ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
export KEY_PAIR_NAME="t3-small-keypair"
export INSTANCE_NAME="t3-small-docker-apps"

echo "Account ID: $ACCOUNT_ID"
echo "Region: $AWS_REGION"
```

## Step 1: Create Working Directory

```bash
cd /path/to/your/project
cd ec2-deployment/scripts
```

## Step 2: Create EC2 Key Pair

The `setup-aws.sh` script will automatically create the key pair, but you can also create it manually:

```bash
aws ec2 create-key-pair \
    --key-name $KEY_PAIR_NAME \
    --query 'KeyMaterial' \
    --output text > ${KEY_PAIR_NAME}.pem

chmod 400 ${KEY_PAIR_NAME}.pem
```

## Step 3: Create Security Group

The `setup-aws.sh` script handles this automatically. It will:

1. Get the default VPC ID
2. Create security group `t3-small-docker-sg`
3. Add inbound rules:
   - SSH (port 22) from 0.0.0.0/0
   - HTTP (port 80) from 0.0.0.0/0
   - HTTPS (port 443) from 0.0.0.0/0

## Step 4: Launch EC2 Instance

Run the setup script:

```bash
./setup-aws.sh
```

This script will:
- Verify AWS CLI configuration
- Create key pair (if it doesn't exist)
- Get default VPC
- Create security group
- Get latest Amazon Linux 2 AMI
- Launch t3.small instance with:
  - 20GB gp3 EBS volume
  - User data script for initialization
  - Proper tags
- Wait for instance to be running
- Create CloudWatch alarms
- Save configuration to `deployment-config.env`

## Step 5: Wait for Instance Initialization

The instance needs approximately 5 minutes to complete initialization. The user-data script will:

1. Update system packages
2. Install Docker and Docker Compose
3. Create 2GB swap file
4. Configure Docker daemon
5. Create application directories
6. Install AWS CLI v2
7. Create health check script

You can monitor the initialization by checking the instance system log in AWS Console.

## Step 6: Test SSH Connectivity

```bash
source deployment-config.env

# Test connection
ssh -i ${KEY_PAIR_NAME}.pem -o ConnectTimeout=10 \
    ec2-user@${PUBLIC_IP} "echo 'SSH connection successful'"
```

If connection fails, wait a few more minutes and try again.

## Step 7: Copy Files to EC2 Instance

```bash
# Ensure you're in the scripts directory
cd ec2-deployment/scripts
source deployment-config.env

# Copy main configuration files
scp -i ${KEY_PAIR_NAME}.pem \
    ../config/docker-compose.yml \
    ../config/nginx.conf \
    ../config/.env \
    ../scripts/deploy.sh \
    ../scripts/backup.sh \
    ../scripts/monitor.sh \
    ec2-user@${PUBLIC_IP}:/home/ec2-user/

# Copy dockerfiles directory
scp -i ${KEY_PAIR_NAME}.pem -r \
    ../config/dockerfiles \
    ec2-user@${PUBLIC_IP}:/home/ec2-user/
```

## Step 8: Configure GitHub Repositories

Before deploying, you need to configure your GitHub username and repository names. The deployment script will use these to clone your Mintlify documentation repository.

### Option 1: Use the Configuration Helper Script (Recommended)

On your local machine, run the configuration script:

```bash
cd ec2-deployment/scripts
./configure-github.sh
```

This interactive script will:
- Prompt you for your GitHub username
- Prompt you for your Mintlify repository name
- Prompt you for your Backstage repository name (optional)
- Optionally verify repository access
- Update the `deployment-config.env` file with your settings

After configuration, source the config file:

```bash
source deployment-config.env
```

### Option 2: Update deployment-config.env Manually

Edit the `deployment-config.env` file:

```bash
cd ec2-deployment/scripts
nano deployment-config.env
```

Update these lines:
```bash
export GITHUB_USERNAME="your-github-username"  # Replace with your GitHub username
export MINTLIFY_REPO="mintlify-docs"           # Replace with your Mintlify repository name
export BACKSTAGE_REPO="backstage-instance"     # Replace with your Backstage repository name
```

### Option 3: Set Environment Variables on EC2 Instance

SSH into your EC2 instance and set environment variables:

```bash
ssh -i ${KEY_PAIR_NAME}.pem ec2-user@${PUBLIC_IP}
export GITHUB_USERNAME=your-github-username
export MINTLIFY_REPO=your-mintlify-repo
export BACKSTAGE_REPO=your-backstage-repo
```

**Note**: The `deploy.sh` script will also prompt you for these values if they're not set, so you can configure them during deployment.

## Step 9: Execute Deployment

On the EC2 instance:

```bash
cd /home/ec2-user
chmod +x deploy.sh backup.sh monitor.sh
./deploy.sh
```

The deployment script will:

1. Check system resources
2. Clone/update GitHub repositories
3. Copy configuration files
4. Create Backstage app-config.production.yaml
5. Stop existing containers
6. Clean up Docker resources
7. Build images sequentially (to manage memory)
8. Start services
9. Wait for services to initialize
10. Perform health checks
11. Display status and access URLs

**Note**: The build process may take 10-15 minutes on t3.small.

## Step 10: Verify Deployment

### Check Container Status

```bash
cd /home/ec2-user/apps
docker-compose ps
```

All containers should show "Up" status.

### Test Health Endpoints

```bash
# From local machine
curl http://${PUBLIC_IP}/health

# From EC2 instance
curl http://localhost/health
```

### Access Applications

- **Mintlify Docs**: `http://${PUBLIC_IP}`
- **Backstage**: `http://${PUBLIC_IP}/backstage`
- **Health Check**: `http://${PUBLIC_IP}/health`

## Step 11: Set Up Automated Backups

On the EC2 instance:

```bash
crontab -e
```

Add the following lines:

```
0 2 * * * /home/ec2-user/backup.sh >> /home/ec2-user/backup.log 2>&1
0 8 * * * /home/ec2-user/monitor.sh >> /home/ec2-user/monitor.log 2>&1
```

This will:
- Run backups daily at 2 AM UTC
- Generate monitoring reports daily at 8 AM UTC

## Step 12: Monitor Deployment

### View Logs

```bash
cd /home/ec2-user/apps

# All services
docker-compose logs -f

# Specific service
docker-compose logs -f backstage
docker-compose logs -f mintlify
docker-compose logs -f postgres
docker-compose logs -f nginx
```

### System Monitoring

```bash
# Run monitoring script
/home/ec2-user/monitor.sh

# Check system resources
free -h
df -h
htop
```

### CloudWatch Alarms

Monitor the following alarms in AWS CloudWatch:

- `t3-small-HighCPU-<instance-id>`: CPU > 70%
- `t3-small-StatusCheck-<instance-id>`: Status check failed

## Configuration Details

### Docker Compose Configuration

The `docker-compose.yml` defines four services:

1. **postgres**: PostgreSQL 13 database
   - Memory limit: 400MB
   - CPU limit: 0.3 cores
   - Health check: pg_isready

2. **backstage**: Backstage application
   - Memory limit: 1200MB
   - CPU limit: 0.8 cores
   - Health check: /api/catalog/health

3. **mintlify**: Mintlify documentation
   - Memory limit: 300MB
   - CPU limit: 0.2 cores
   - Health check: root endpoint

4. **nginx**: Reverse proxy
   - Memory limit: 64MB
   - CPU limit: 0.1 cores
   - Ports: 80, 443

### Nginx Configuration

Key features:

- **Worker processes**: 1 (optimized for t3.small)
- **Worker connections**: 512
- **Gzip compression**: Enabled
- **Rate limiting**: 
  - API: 5 requests/second
  - General: 2 requests/second
- **Caching**: Enabled for static content
- **Security headers**: Configured

### Resource Allocation

Total memory allocation: ~2GB

- PostgreSQL: 400MB
- Backstage: 1200MB
- Mintlify: 300MB
- Nginx: 64MB
- System overhead: ~300MB
- Swap file: 2GB (for overflow)

## Troubleshooting

### Issue: Services Not Starting

**Symptoms**: Containers exit immediately or fail to start

**Solutions**:

1. Check logs:
   ```bash
   docker-compose logs <service-name>
   ```

2. Check memory:
   ```bash
   free -h
   swapon --show
   ```

3. Verify swap is active:
   ```bash
   sudo swapon --show
   ```

4. Restart Docker:
   ```bash
   sudo systemctl restart docker
   ```

### Issue: Out of Memory

**Symptoms**: Containers killed, OOM errors in logs

**Solutions**:

1. Verify swap file:
   ```bash
   free -h
   swapon --show
   ```

2. Increase swap (if needed):
   ```bash
   sudo fallocate -l 4G /swapfile2
   sudo chmod 600 /swapfile2
   sudo mkswap /swapfile2
   sudo swapon /swapfile2
   echo '/swapfile2 none swap sw 0 0' | sudo tee -a /etc/fstab
   ```

3. Reduce container memory limits in `docker-compose.yml`

4. Consider upgrading to t3.medium

### Issue: Database Connection Errors

**Symptoms**: Backstage cannot connect to PostgreSQL

**Solutions**:

1. Verify PostgreSQL is running:
   ```bash
   docker-compose ps postgres
   ```

2. Check PostgreSQL logs:
   ```bash
   docker-compose logs postgres
   ```

3. Verify environment variables:
   ```bash
   cat .env
   ```

4. Test connection:
   ```bash
   docker exec postgres_db psql -U backstage -d backstage -c "SELECT 1;"
   ```

### Issue: Build Failures

**Symptoms**: Docker build fails during deployment

**Solutions**:

1. Check available disk space:
   ```bash
   df -h
   ```

2. Clean up Docker:
   ```bash
   docker system prune -a
   ```

3. Build images individually:
   ```bash
   docker-compose build mintlify
   docker-compose build backstage
   ```

4. Check build logs for specific errors

### Issue: Nginx 502 Bad Gateway

**Symptoms**: Nginx returns 502 errors

**Solutions**:

1. Verify backend services are running:
   ```bash
   docker-compose ps
   ```

2. Check service health:
   ```bash
   curl http://localhost:3000  # Mintlify
   curl http://localhost:7007/api/catalog/health  # Backstage
   ```

3. Check Nginx logs:
   ```bash
   docker-compose logs nginx
   ```

4. Verify network connectivity:
   ```bash
   docker network inspect t3small_apps_app-network
   ```

## Performance Optimization

### Memory Management

1. **Swap File**: Essential for t3.small. Already configured (2GB)
2. **Container Limits**: Strictly enforced to prevent OOM
3. **Docker Logging**: Limited to prevent disk fill

### CPU Management

1. **CPU Limits**: Set for all containers
2. **Worker Processes**: Nginx uses 1 worker (optimal for 2 vCPU)
3. **Build Process**: Sequential builds prevent CPU overload

### Disk Management

1. **Log Rotation**: Docker logs limited to 10MB per container
2. **Backup Cleanup**: Old backups automatically removed (7 days)
3. **Docker Pruning**: Regular cleanup recommended

## Security Considerations

### Network Security

- Only necessary ports exposed (22, 80, 443)
- Security group restricts access
- Rate limiting in Nginx prevents abuse

### Container Security

- Containers run as non-root users
- Minimal base images (Alpine Linux)
- No unnecessary packages installed

### Application Security

- Security headers configured in Nginx
- Database password should be changed
- GitHub tokens should use least privilege

## Backup and Recovery

### Manual Backup

```bash
cd /home/ec2-user
./backup.sh
```

This creates:
- PostgreSQL database dump
- Docker volume backup
- Configuration files backup

### Restore from Backup

```bash
# Restore database
docker exec -i postgres_db psql -U backstage -d backstage < backup.sql

# Restore volume
docker run --rm \
    -v t3small_apps_postgres_data:/data \
    -v $(pwd):/backup \
    alpine tar xzf /backup/postgres_volume_YYYYMMDD_HHMMSS.tar.gz -C /data
```

## Scaling Considerations

### When to Upgrade

Consider upgrading to t3.medium if:

- CPU consistently > 70%
- Memory usage consistently high
- Frequent OOM errors
- Slow response times
- Multiple concurrent users

### Upgrade Process

1. Create snapshot of current instance
2. Launch new t3.medium instance
3. Copy configuration files
4. Deploy applications
5. Update DNS/load balancer
6. Terminate old instance

## Cost Optimization

### Current Costs (~$22.72/month)

- EC2 t3.small: $15.18
- EBS 20GB: $1.60
- Data Transfer: $4.41
- CloudWatch: $1.53

### Cost Reduction Tips

1. Use Reserved Instances (save ~30-40%)
2. Optimize data transfer
3. Reduce CloudWatch retention
4. Use S3 for backups (cheaper than EBS snapshots)

## Maintenance

### Regular Tasks

1. **Weekly**: Review logs and monitoring reports
2. **Monthly**: Review CloudWatch costs
3. **Quarterly**: Update Docker images
4. **As needed**: Security patches

### Updates

To update applications:

```bash
cd /home/ec2-user/apps

# Update repositories
cd mintlify-docs && git pull && cd ..
cd backstage && git pull && cd ..

# Rebuild and restart
docker-compose build
docker-compose up -d
```

## Cleanup

To remove all resources:

```bash
cd ec2-deployment/scripts
source deployment-config.env
./cleanup.sh
```

This will:
- Terminate EC2 instance
- Delete security group
- Delete key pair
- Delete CloudWatch alarms
- Optionally delete local files

## Additional Resources

- [AWS EC2 Documentation](https://docs.aws.amazon.com/ec2/)
- [Docker Compose Documentation](https://docs.docker.com/compose/)
- [Nginx Documentation](https://nginx.org/en/docs/)
- [Backstage Documentation](https://backstage.io/docs)
- [Mintlify Documentation](https://mintlify.com/docs)

## Support

For issues:

1. Check troubleshooting section above
2. Review container logs
3. Check CloudWatch alarms
4. Review system resources
5. Check GitHub issues for known problems

## Next Steps

After successful deployment:

1. Set up custom domain
2. Configure SSL/TLS (Let's Encrypt)
3. Set up S3 backups
4. Configure additional monitoring
5. Set up CI/CD for updates
6. Configure custom Backstage plugins
7. Set up Mintlify customizations

