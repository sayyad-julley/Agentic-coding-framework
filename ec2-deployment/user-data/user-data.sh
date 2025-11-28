#!/bin/bash

# Update system
yum update -y

# Install Docker
yum install -y docker git htop

# Install Docker Compose (pinned to v2.24.0 for stability - avoids aggressive buildx checks)
# Using a stable version that doesn't require buildx when COMPOSE_DOCKER_CLI_BUILD is not set
curl -L "https://github.com/docker/compose/releases/download/v2.24.0/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
chmod +x /usr/local/bin/docker-compose

# Start Docker service
systemctl start docker
systemctl enable docker

# Add ec2-user to docker group
usermod -a -G docker ec2-user

# Create swap file for t3.small (important for memory management)
fallocate -l 2G /swapfile
chmod 600 /swapfile
mkswap /swapfile
swapon /swapfile
echo '/swapfile none swap sw 0 0' >> /etc/fstab

# Optimize Docker for limited resources
mkdir -p /etc/docker
cat > /etc/docker/daemon.json << DOCKEREOF
{
  "log-driver": "json-file",
  "log-opts": {
    "max-size": "10m",
    "max-file": "3"
  },
  "storage-driver": "overlay2"
}
DOCKEREOF

# Restart Docker with new config
systemctl restart docker

# Install Docker Buildx
echo "Installing Docker Buildx..."
mkdir -p /home/ec2-user/.docker/cli-plugins
sudo mkdir -p /usr/lib/docker/cli-plugins
sudo mkdir -p /usr/local/lib/docker/cli-plugins
sudo mkdir -p /usr/libexec/docker/cli-plugins
mkdir -p /root/.docker/cli-plugins

# Remove any existing old buildx installations first
echo "Removing any existing old Buildx installations..."
rm -f /home/ec2-user/.docker/cli-plugins/docker-buildx
rm -f /usr/lib/docker/cli-plugins/docker-buildx
rm -f /usr/local/lib/docker/cli-plugins/docker-buildx
rm -f /usr/libexec/docker/cli-plugins/docker-buildx
rm -f /root/.docker/cli-plugins/docker-buildx

# Download and install Buildx v0.17.0 (meets requirement: >= 0.17)
BUILDX_VERSION="v0.17.0"
BUILDX_URL="https://github.com/docker/buildx/releases/download/${BUILDX_VERSION}/buildx-${BUILDX_VERSION}.linux-amd64"
BUILDX_TMP=$(mktemp)

echo "Downloading Buildx ${BUILDX_VERSION}..."
curl -SL "$BUILDX_URL" -o "$BUILDX_TMP" || {
    echo "Failed to download Buildx, trying alternative method..."
    exit 1
}
chmod +x "$BUILDX_TMP"

# Install for ec2-user
cp "$BUILDX_TMP" /home/ec2-user/.docker/cli-plugins/docker-buildx
chmod +x /home/ec2-user/.docker/cli-plugins/docker-buildx
chown -R ec2-user:ec2-user /home/ec2-user/.docker

# Install in standard system location (Docker's primary plugin directory)
# This is the FIRST location Docker CLI checks for plugins
cp "$BUILDX_TMP" /usr/lib/docker/cli-plugins/docker-buildx
chmod +x /usr/lib/docker/cli-plugins/docker-buildx
chown root:root /usr/lib/docker/cli-plugins/docker-buildx

# Also install in /usr/local (backup location)
cp "$BUILDX_TMP" /usr/local/lib/docker/cli-plugins/docker-buildx
chmod +x /usr/local/lib/docker/cli-plugins/docker-buildx

# Also install in /usr/libexec (alternative system location)
cp "$BUILDX_TMP" /usr/libexec/docker/cli-plugins/docker-buildx
chmod +x /usr/libexec/docker/cli-plugins/docker-buildx
chown root:root /usr/libexec/docker/cli-plugins/docker-buildx

# Also install Buildx for root user (for user-data script execution)
cp "$BUILDX_TMP" /root/.docker/cli-plugins/docker-buildx
chmod +x /root/.docker/cli-plugins/docker-buildx

# Clean up temp file
rm -f "$BUILDX_TMP"

echo "Buildx ${BUILDX_VERSION} installed successfully"

# Initialize Buildx builder for ec2-user
# Wait a moment for Docker to be fully ready
sleep 5

# Set DOCKER_CLI_PLUGINS_DIR in ec2-user's profile to ensure buildx is always found
# This helps when docker-compose invokes Docker CLI
cat >> /home/ec2-user/.bashrc << 'BASHRCEOF'
# Docker CLI plugins directory - ensures buildx is discoverable
export DOCKER_CLI_PLUGINS_DIR=/usr/lib/docker/cli-plugins
BASHRCEOF

# Initialize buildx builder for ec2-user
su - ec2-user -c "export DOCKER_CLI_PLUGINS_DIR=/usr/lib/docker/cli-plugins && docker buildx create --use --name builder 2>/dev/null || docker buildx use builder 2>/dev/null || true"
su - ec2-user -c "export DOCKER_CLI_PLUGINS_DIR=/usr/lib/docker/cli-plugins && docker buildx inspect --bootstrap builder >/dev/null 2>&1 || true"

# Create application directories
mkdir -p /home/ec2-user/apps
mkdir -p /home/ec2-user/backups
mkdir -p /home/ec2-user/ssl

# Set ownership
chown -R ec2-user:ec2-user /home/ec2-user/apps
chown -R ec2-user:ec2-user /home/ec2-user/backups
chown -R ec2-user:ec2-user /home/ec2-user/ssl

# Install AWS CLI v2
curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
unzip awscliv2.zip
./aws/install
rm -rf aws awscliv2.zip

# Create a simple health check script
cat > /home/ec2-user/health-check.sh << HEALTHEOF
#!/bin/bash
echo "=== System Health Check ==="
echo "Date: \$(date)"
echo "Uptime: \$(uptime)"
echo "Memory Usage:"
free -h
echo "Disk Usage:"
df -h
echo "Docker Status:"
docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
echo "=========================="
HEALTHEOF

chmod +x /home/ec2-user/health-check.sh
chown ec2-user:ec2-user /home/ec2-user/health-check.sh

# Signal completion
/opt/aws/bin/cfn-signal -e $? --stack ${AWS::StackName} --resource AutoScalingGroup --region ${AWS::Region} 2>/dev/null || echo "Instance ready"

