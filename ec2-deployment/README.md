# EC2 t3.small Docker Deployment

Complete deployment infrastructure for Mintlify documentation and Backstage on a single EC2 t3.small instance using Docker containers with Nginx reverse proxy.

## Overview

This deployment package provides a cost-effective solution (~$22.72/month) for running both Mintlify docs and Backstage on a single EC2 t3.small instance (2 vCPU, 2GB RAM). The setup is optimized for limited resources and includes comprehensive monitoring, backup, and management capabilities.

## Architecture

- **Instance Type**: EC2 t3.small (2 vCPU, 2GB RAM)
- **Reverse Proxy**: Nginx (port 80/443)
- **Applications**:
  - Mintlify Docs (port 3000, containerized)
  - Backstage (port 7007, containerized)
- **Database**: PostgreSQL 13 (containerized)
- **Memory Allocation**:
  - PostgreSQL: 400MB
  - Backstage: 1200MB
  - Mintlify: 300MB
  - Nginx: 64MB
  - System: ~300MB

## Prerequisites

1. **AWS Account** with appropriate permissions
2. **AWS CLI** installed and configured
3. **GitHub repositories** for Mintlify and Backstage
4. **SSH access** to EC2 instance

## Quick Start

### 1. Configure AWS

```bash
cd ec2-deployment/scripts
./setup-aws.sh
```

This will:
- Create EC2 key pair
- Create security group
- Launch t3.small instance
- Set up CloudWatch alarms
- Save configuration to `deployment-config.env`

### 2. Wait for Instance Initialization

Wait approximately 5 minutes for the instance to complete initialization (Docker installation, swap file creation, etc.).

### 3. Copy Files to EC2

```bash
source deployment-config.env

# Copy configuration files
scp -i ${KEY_PAIR_NAME}.pem \
    ../config/docker-compose.yml \
    ../config/nginx.conf \
    ../config/.env \
    ../scripts/deploy.sh \
    ../scripts/backup.sh \
    ../scripts/monitor.sh \
    ec2-user@${PUBLIC_IP}:/home/ec2-user/

# Copy Dockerfiles
scp -i ${KEY_PAIR_NAME}.pem -r \
    ../config/dockerfiles \
    ec2-user@${PUBLIC_IP}:/home/ec2-user/
```

### 4. Configure GitHub Repositories

Before deploying, configure your GitHub username and repository names:

**Option A: Use the configuration helper (Recommended)**
```bash
cd ec2-deployment/scripts
./configure-github.sh
source deployment-config.env
```

**Option B: Set environment variables manually**
```bash
cd ec2-deployment/scripts
source deployment-config.env
export GITHUB_USERNAME=your-github-username
export MINTLIFY_REPO=your-mintlify-repo
export BACKSTAGE_REPO=your-backstage-repo
```

### 5. Deploy Applications

```bash
# Connect to instance
./connect.sh

# On the instance, run deployment
# The script will prompt for GitHub info if not set
./deploy.sh
```

**Note**: If you haven't set the GitHub environment variables, the `deploy.sh` script will interactively prompt you for them during deployment.

## Cost Breakdown

Monthly estimated costs (~$22.72):

- **EC2 t3.small**: $15.18
- **EBS 20GB gp3**: $1.60
- **Data Transfer**: $4.41
- **CloudWatch**: $1.53

## Access URLs

After deployment, access your applications at:

- **Mintlify Docs**: `http://<PUBLIC_IP>`
- **Backstage**: `http://<PUBLIC_IP>/backstage`
- **Health Check**: `http://<PUBLIC_IP>/health`
- **Nginx Status**: `http://<PUBLIC_IP>/nginx_status` (internal networks only)

## Management Commands

### On Local Machine

```bash
# Connect to instance
./connect.sh

# Restart services remotely
./restart-services.sh

# Clean up infrastructure
./cleanup.sh
```

### On EC2 Instance

```bash
cd /home/ec2-user/apps

# View container status
docker-compose ps

# View logs
docker-compose logs -f
docker-compose logs -f <service-name>

# Restart services
docker-compose restart
docker-compose restart <service-name>

# Stop services
docker-compose down

# Start services
docker-compose up -d

# Monitor system
~/monitor.sh

# Backup data
~/backup.sh
```

## Automated Tasks

- **Backups**: Configured via cron (daily at 2 AM UTC)
- **Monitoring**: Daily reports at 8 AM UTC
- **Backup Retention**: 7 days

To set up automated tasks:

```bash
# On EC2 instance
crontab -e

# Add:
0 2 * * * /home/ec2-user/backup.sh >> /home/ec2-user/backup.log 2>&1
0 8 * * * /home/ec2-user/monitor.sh >> /home/ec2-user/monitor.log 2>&1
```

## Configuration

### Environment Variables

Edit `.env` file to configure:

```bash
DB_PASSWORD=BackstageDB123!  # Change this!
NODE_ENV=production
COMPOSE_PROJECT_NAME=t3small_apps
```

### GitHub Repositories

The deployment requires your GitHub username and repository names to clone the Mintlify documentation repository.

**Quick Configuration:**
```bash
cd ec2-deployment/scripts
./configure-github.sh
```

**Manual Configuration:**
```bash
# Update deployment-config.env
export GITHUB_USERNAME=your-github-username
export MINTLIFY_REPO=your-mintlify-repo
export BACKSTAGE_REPO=your-backstage-repo

# Or set as environment variables before running deploy.sh
export GITHUB_USERNAME=your-github-username
export MINTLIFY_REPO=your-mintlify-repo
export BACKSTAGE_REPO=your-backstage-repo
```

The `deploy.sh` script will also prompt you for these values if they're not set.

## Troubleshooting

### Services Not Starting

1. Check container logs:
   ```bash
   docker-compose logs <service-name>
   ```

2. Check system resources:
   ```bash
   free -h
   df -h
   ```

3. Verify swap file:
   ```bash
   swapon --show
   ```

### Out of Memory

- Check memory usage: `free -h`
- Verify swap is active: `swapon --show`
- Restart containers one at a time
- Consider upgrading to t3.medium

### Connection Issues

1. Verify security group rules allow SSH (port 22)
2. Check instance status in AWS Console
3. Verify key file permissions: `chmod 400 <key>.pem`

### Database Connection Errors

1. Verify PostgreSQL container is running: `docker-compose ps postgres`
2. Check database logs: `docker-compose logs postgres`
3. Verify environment variables in `.env`

## Performance Optimization

The deployment includes several optimizations for t3.small:

- **Swap File**: 2GB for memory management
- **Docker Logging**: Limited to 10MB per container
- **Nginx Caching**: Enabled for static content
- **Resource Limits**: Set for all containers
- **Gzip Compression**: Enabled in Nginx
- **Rate Limiting**: Protection against overload

## Security Considerations

- Containers run as non-root users
- Security headers configured in Nginx
- Rate limiting enabled
- Only necessary ports exposed (22, 80, 443)
- Database password should be changed in production

## File Structure

```
ec2-deployment/
├── README.md                    # This file
├── config/
│   ├── docker-compose.yml       # Container orchestration
│   ├── nginx.conf               # Nginx configuration
│   ├── .env                     # Environment variables
│   └── dockerfiles/
│       ├── Dockerfile.mintlify   # Mintlify container
│       └── Dockerfile.backstage # Backstage container
├── scripts/
│   ├── setup-aws.sh             # AWS infrastructure setup
│   ├── configure-github.sh      # GitHub repository configuration helper
│   ├── deploy.sh                # Application deployment
│   ├── backup.sh                # Backup script
│   ├── monitor.sh               # Monitoring script
│   ├── connect.sh               # SSH connection helper
│   ├── restart-services.sh     # Service restart
│   └── cleanup.sh               # Infrastructure cleanup
├── user-data/
│   └── user-data.sh             # EC2 initialization
└── docs/
    └── DEPLOYMENT_GUIDE.md      # Detailed guide
```

## Next Steps

1. **Custom Domain**: Set up DNS and configure Nginx
2. **SSL/TLS**: Configure Let's Encrypt for HTTPS
3. **Monitoring**: Set up additional CloudWatch metrics
4. **Backups**: Configure S3 backup storage
5. **Scaling**: Consider upgrading to t3.medium if needed

## Support

For detailed deployment instructions, see [DEPLOYMENT_GUIDE.md](docs/DEPLOYMENT_GUIDE.md).

For issues or questions:
1. Check the troubleshooting section above
2. Review container logs
3. Check CloudWatch alarms
4. Review the detailed deployment guide

## License

This deployment package is provided as-is for use with Mintlify and Backstage applications.

