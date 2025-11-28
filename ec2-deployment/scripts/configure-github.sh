#!/bin/bash

# GitHub Configuration Helper Script
# This script helps configure GitHub repository settings for Mintlify deployment

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

log() {
    echo -e "${GREEN}[$(date +'%Y-%m-%d %H:%M:%S')] $1${NC}"
}

warn() {
    echo -e "${YELLOW}[$(date +'%Y-%m-%d %H:%M:%S')] WARNING: $1${NC}"
}

error() {
    echo -e "${RED}[$(date +'%Y-%m-%d %H:%M:%S')] ERROR: $1${NC}"
}

info() {
    echo -e "${BLUE}[$(date +'%Y-%m-%d %H:%M:%S')] INFO: $1${NC}"
}

echo ""
log "GitHub Repository Configuration for Mintlify Deployment"
echo "======================================================"
echo ""

# Get script directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_FILE="${SCRIPT_DIR}/deployment-config.env"

# Check if config file exists
if [ ! -f "$CONFIG_FILE" ]; then
    warn "Configuration file not found: $CONFIG_FILE"
    info "Creating new configuration file..."
    touch "$CONFIG_FILE"
fi

# Source existing config if available
if [ -f "$CONFIG_FILE" ]; then
    source "$CONFIG_FILE" 2>/dev/null || true
fi

# Get current values or defaults
CURRENT_USERNAME="${GITHUB_USERNAME:-your-github-username}"
CURRENT_MINTLIFY_REPO="${MINTLIFY_REPO:-mintlify-docs}"
CURRENT_BACKSTAGE_REPO="${BACKSTAGE_REPO:-backstage-instance}"

echo ""
info "Current Configuration:"
echo "  GitHub Username: $CURRENT_USERNAME"
echo "  Mintlify Repository: $CURRENT_MINTLIFY_REPO"
echo "  Backstage Repository: $CURRENT_BACKSTAGE_REPO"
echo ""

# Prompt for GitHub username
read -p "Enter your GitHub username [$CURRENT_USERNAME]: " GITHUB_USERNAME_INPUT
if [ -n "$GITHUB_USERNAME_INPUT" ]; then
    GITHUB_USERNAME="$GITHUB_USERNAME_INPUT"
else
    GITHUB_USERNAME="$CURRENT_USERNAME"
fi

# Prompt for Mintlify repository
read -p "Enter your Mintlify repository name [$CURRENT_MINTLIFY_REPO]: " MINTLIFY_REPO_INPUT
if [ -n "$MINTLIFY_REPO_INPUT" ]; then
    MINTLIFY_REPO="$MINTLIFY_REPO_INPUT"
else
    MINTLIFY_REPO="$CURRENT_MINTLIFY_REPO"
fi

# Prompt for Backstage repository (optional)
read -p "Enter your Backstage repository name (optional) [$CURRENT_BACKSTAGE_REPO]: " BACKSTAGE_REPO_INPUT
if [ -n "$BACKSTAGE_REPO_INPUT" ]; then
    BACKSTAGE_REPO="$BACKSTAGE_REPO_INPUT"
else
    BACKSTAGE_REPO="$CURRENT_BACKSTAGE_REPO"
fi

echo ""
log "Updated Configuration:"
echo "  GitHub Username: $GITHUB_USERNAME"
echo "  Mintlify Repository: $MINTLIFY_REPO"
echo "  Backstage Repository: $BACKSTAGE_REPO"
echo ""

# Verify repository access (optional)
read -p "Do you want to verify the Mintlify repository is accessible? (y/n) [n]: " VERIFY_INPUT
if [[ "$VERIFY_INPUT" =~ ^[Yy]$ ]]; then
    info "Checking repository access..."
    REPO_URL="https://github.com/${GITHUB_USERNAME}/${MINTLIFY_REPO}"
    
    if curl -s -o /dev/null -w "%{http_code}" "$REPO_URL" | grep -q "200\|301\|302"; then
        log "✓ Repository is accessible: $REPO_URL"
    else
        warn "⚠ Could not verify repository access. Please ensure:"
        warn "  1. The repository exists at: $REPO_URL"
        warn "  2. The repository is public or you have access"
        warn "  3. The repository name is correct"
    fi
fi

# Update configuration file
echo ""
info "Updating configuration file: $CONFIG_FILE"

# Backup existing config
if [ -f "$CONFIG_FILE" ]; then
    cp "$CONFIG_FILE" "${CONFIG_FILE}.backup.$(date +%Y%m%d_%H%M%S)"
fi

# Read existing config and update GitHub variables
if [ -f "$CONFIG_FILE" ]; then
    # Remove old GitHub config lines
    grep -v "^export GITHUB_USERNAME=" "$CONFIG_FILE" | \
    grep -v "^export MINTLIFY_REPO=" | \
    grep -v "^export BACKSTAGE_REPO=" | \
    grep -v "^# GitHub Repository Configuration" > "${CONFIG_FILE}.tmp" || true
    
    mv "${CONFIG_FILE}.tmp" "$CONFIG_FILE"
fi

# Append new GitHub configuration
cat >> "$CONFIG_FILE" << EOF

# GitHub Repository Configuration for Mintlify Deployment
# Configured on $(date +'%Y-%m-%d %H:%M:%S')
export GITHUB_USERNAME="$GITHUB_USERNAME"
export MINTLIFY_REPO="$MINTLIFY_REPO"
export BACKSTAGE_REPO="$BACKSTAGE_REPO"
EOF

log "Configuration saved successfully!"
echo ""
info "To use this configuration:"
info "  1. Source the config file: source $CONFIG_FILE"
info "  2. Or export variables manually:"
info "     export GITHUB_USERNAME=\"$GITHUB_USERNAME\""
info "     export MINTLIFY_REPO=\"$MINTLIFY_REPO\""
info "     export BACKSTAGE_REPO=\"$BACKSTAGE_REPO\""
echo ""
info "When deploying on EC2, you can:"
info "  1. Set these as environment variables before running deploy.sh"
info "  2. Or the deploy.sh script will prompt you for them"
echo ""

