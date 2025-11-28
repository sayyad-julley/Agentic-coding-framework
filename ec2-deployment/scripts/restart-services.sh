#!/bin/bash

# Load configuration if available
if [ -f "deployment-config.env" ]; then
    source deployment-config.env
fi

# Check if required variables are set
if [ -z "$PUBLIC_IP" ] || [ -z "$KEY_PAIR_NAME" ]; then
    echo "❌ Error: PUBLIC_IP and KEY_PAIR_NAME must be set"
    echo ""
    echo "Either:"
    echo "  1. Source deployment-config.env: source deployment-config.env"
    echo "  2. Or set environment variables:"
    echo "     export PUBLIC_IP=<your-instance-ip>"
    echo "     export KEY_PAIR_NAME=<your-key-pair-name>"
    exit 1
fi

# Check if key file exists
KEY_FILE="${KEY_PAIR_NAME}.pem"
if [ ! -f "$KEY_FILE" ]; then
    echo "❌ Error: Key file not found: $KEY_FILE"
    echo "   Please ensure the key file is in the current directory"
    exit 1
fi

echo "🔄 Restarting services on EC2..."

ssh -i "$KEY_FILE" -o StrictHostKeyChecking=no ec2-user@"$PUBLIC_IP" << 'ENDSSH'
cd /home/ec2-user/apps

if [ ! -f "docker-compose.yml" ]; then
    echo "❌ Error: docker-compose.yml not found in /home/ec2-user/apps"
    exit 1
fi

echo "Restarting Docker containers..."
docker-compose restart

echo "Waiting for services to start..."
sleep 30

echo "Container status:"
docker-compose ps

echo ""
echo "✅ Services restarted!"
ENDSSH

if [ $? -eq 0 ]; then
    echo ""
    echo "✅ Services restarted successfully"
else
    echo ""
    echo "❌ Failed to restart services"
    exit 1
fi

