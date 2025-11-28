#!/bin/bash

echo "🔍 System and Application Monitoring"
echo "===================================="
echo "Date: $(date)"
echo ""

echo "📊 System Resources:"
echo "CPU Usage:"
top -bn1 | grep "Cpu(s)" | awk '{print $2 $3 $4 $5}' || echo "Unable to get CPU usage"
echo ""

echo "Memory Usage:"
free -h
echo ""

echo "Disk Usage:"
df -h
echo ""

echo "🐳 Docker Status:"
echo "Container Status:"
if [ -f "/home/ec2-user/apps/docker-compose.yml" ]; then
    cd /home/ec2-user/apps
    docker-compose ps 2>/dev/null || echo "Docker Compose not running in current directory"
else
    echo "Docker Compose configuration not found"
fi
echo ""

echo "Docker System Info:"
docker system df
echo ""

echo "🌐 Service Health:"
PUBLIC_IP=$(curl -s http://169.254.169.254/latest/meta-data/public-ipv4 2>/dev/null || echo "unknown")

# Test Nginx
if curl -f -s http://localhost/health >/dev/null 2>&1; then
    echo "✅ Nginx: Healthy"
else
    echo "❌ Nginx: Unhealthy"
fi

# Test Mintlify
if curl -f -s http://localhost:3000 >/dev/null 2>&1; then
    echo "✅ Mintlify: Healthy"
else
    echo "❌ Mintlify: Unhealthy (may be behind Nginx)"
fi

# Test Backstage
if curl -f -s http://localhost:7007/api/catalog/health >/dev/null 2>&1; then
    echo "✅ Backstage: Healthy"
else
    echo "❌ Backstage: Unhealthy (may be behind Nginx)"
fi

echo ""
echo "🔗 Access URLs:"
echo "   Mintlify: http://$PUBLIC_IP"
echo "   Backstage: http://$PUBLIC_IP/backstage"
echo ""

echo "📈 Recent Logs (last 10 lines):"
if [ -f "/home/ec2-user/apps/docker-compose.yml" ]; then
    cd /home/ec2-user/apps
    docker-compose logs --tail=10 2>/dev/null || echo "No recent logs available"
else
    echo "Docker Compose configuration not found"
fi

