#!/bin/bash

set -e

echo "🚀 Starting Backstage and Mintlify deployment..."

# Configuration
GITHUB_USERNAME="${GITHUB_USERNAME:-your-github-username}"  # Replace with your GitHub username
MINTLIFY_REPO="${MINTLIFY_REPO:-mintlify-docs}"          # Replace with your repo name
BACKSTAGE_REPO="${BACKSTAGE_REPO:-backstage-instance}"   # Replace with your Backstage repo name or use local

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

# Prompt for GitHub configuration if not set
prompt_for_github_config() {
    if [ "$GITHUB_USERNAME" == "your-github-username" ] || [ -z "$GITHUB_USERNAME" ]; then
        echo ""
        warn "GitHub username not configured!"
        info "The deployment script needs your GitHub username to clone the Mintlify repository."
        echo ""
        read -p "Enter your GitHub username: " GITHUB_USERNAME
        if [ -z "$GITHUB_USERNAME" ]; then
            error "GitHub username is required. Exiting."
            exit 1
        fi
        export GITHUB_USERNAME
        log "GitHub username set to: $GITHUB_USERNAME"
    fi
    
    if [ -z "$MINTLIFY_REPO" ] || [ "$MINTLIFY_REPO" == "mintlify-docs" ]; then
        echo ""
        info "Mintlify repository name not explicitly set."
        read -p "Enter your Mintlify repository name (default: mintlify-docs): " MINTLIFY_REPO_INPUT
        if [ -n "$MINTLIFY_REPO_INPUT" ]; then
            MINTLIFY_REPO="$MINTLIFY_REPO_INPUT"
        fi
        export MINTLIFY_REPO
        log "Mintlify repository set to: $MINTLIFY_REPO"
    fi
    
    if [ -z "$BACKSTAGE_REPO" ] || [ "$BACKSTAGE_REPO" == "backstage-instance" ]; then
        echo ""
        info "Backstage repository name not explicitly set."
        read -p "Enter your Backstage repository name (default: backstage-instance): " BACKSTAGE_REPO_INPUT
        if [ -n "$BACKSTAGE_REPO_INPUT" ]; then
            BACKSTAGE_REPO="$BACKSTAGE_REPO_INPUT"
        fi
        export BACKSTAGE_REPO
        log "Backstage repository set to: $BACKSTAGE_REPO"
    fi
    
    echo ""
    info "GitHub Configuration:"
    info "  Username: $GITHUB_USERNAME"
    info "  Mintlify Repo: $MINTLIFY_REPO"
    info "  Backstage Repo: $BACKSTAGE_REPO"
    echo ""
}

# Check if running as ec2-user
if [ "$USER" != "ec2-user" ]; then
    error "This script should be run as ec2-user"
    exit 1
fi

# Prompt for GitHub configuration if needed
prompt_for_github_config

# Create application directory
log "Setting up application directory..."

mkdir -p /home/ec2-user/apps
cd /home/ec2-user/apps

# Check available memory
log "Checking system resources..."
free -h
df -h

# Clone or update repositories
log "Setting up repositories..."

if [ ! -d "mintlify-docs" ]; then
    log "Cloning Mintlify repository from: https://github.com/${GITHUB_USERNAME}/${MINTLIFY_REPO}.git"
    git clone "https://github.com/${GITHUB_USERNAME}/${MINTLIFY_REPO}.git" mintlify-docs || {
        error "Failed to clone Mintlify repository."
        error "Repository URL: https://github.com/${GITHUB_USERNAME}/${MINTLIFY_REPO}.git"
        error "Please verify:"
        error "  1. The repository exists and is accessible"
        error "  2. The repository name is correct"
        error "  3. Your GitHub username is correct"
        error "  4. The repository is public or you have access"
        exit 1
    }
    log "Successfully cloned Mintlify repository"
else
    log "Mintlify repository already exists, updating..."
    cd mintlify-docs && git pull && cd ..
    log "Mintlify repository updated"
fi

# Clone or update Backstage repository
if [ ! -d "backstage-instance" ]; then
    log "Cloning Backstage repository from: https://github.com/${GITHUB_USERNAME}/${BACKSTAGE_REPO}.git"
    git clone "https://github.com/${GITHUB_USERNAME}/${BACKSTAGE_REPO}.git" backstage-instance || {
        error "Failed to clone Backstage repository."
        error "Repository URL: https://github.com/${GITHUB_USERNAME}/${BACKSTAGE_REPO}.git"
        error "Please verify:"
        error "  1. The repository exists and is accessible"
        error "  2. The repository name is correct"
        error "  3. Your GitHub username is correct"
        error "  4. The repository is public or you have access"
        exit 1
    }
    log "Successfully cloned Backstage repository"
else
    log "Backstage repository already exists, updating..."
    cd backstage-instance && git pull && cd ..
    log "Backstage repository updated"
fi


# Copy configuration files
log "Setting up Docker configuration..."

# Check if config files exist in expected location
if [ -f "/home/ec2-user/docker-compose.yml" ]; then
    cp /home/ec2-user/docker-compose.yml .
elif [ -f "/home/ec2-user/apps/docker-compose.yml" ]; then
    # Already in place
    log "Docker compose file already in place"
else
    error "docker-compose.yml not found. Please copy it to /home/ec2-user/"
    exit 1
fi

if [ -f "/home/ec2-user/nginx.conf" ]; then
    cp /home/ec2-user/nginx.conf .
elif [ -f "/home/ec2-user/apps/nginx.conf" ]; then
    log "Nginx config already in place"
else
    error "nginx.conf not found. Please copy it to /home/ec2-user/"
    exit 1
fi

if [ -f "/home/ec2-user/.env" ]; then
    cp /home/ec2-user/.env .
elif [ -f "/home/ec2-user/apps/.env" ]; then
    log ".env file already in place"
else
    warn ".env file not found. Creating default..."
    # Generate random password for PostgreSQL
    POSTGRES_PASSWORD=$(openssl rand -base64 32 | tr -d "=+/" | cut -c1-25)
    cat > .env << ENVEOF
NODE_ENV=production
COMPOSE_PROJECT_NAME=t3small_backstage_mintlify
POSTGRES_USER=backstage
POSTGRES_PASSWORD=${POSTGRES_PASSWORD}
POSTGRES_DB=backstage_plugin_catalog
ENVEOF
    log "Created .env file with PostgreSQL configuration"
fi

# Copy Dockerfiles
log "Copying Dockerfiles..."

if [ -f "/home/ec2-user/dockerfiles/Dockerfile.mintlify" ]; then
    cp /home/ec2-user/dockerfiles/Dockerfile.mintlify ./mintlify-docs/Dockerfile
elif [ -f "/home/ec2-user/apps/dockerfiles/Dockerfile.mintlify" ]; then
    cp /home/ec2-user/apps/dockerfiles/Dockerfile.mintlify ./mintlify-docs/Dockerfile
else
    error "Dockerfile.mintlify not found"
    exit 1
fi

# Verify Dockerfiles directory exists (should be in /home/ec2-user/dockerfiles from scp)
log "Verifying Dockerfiles..."
if [ -d "/home/ec2-user/dockerfiles" ]; then
    log "Dockerfiles directory found at /home/ec2-user/dockerfiles"
elif [ -d "/home/ec2-user/apps/dockerfiles" ]; then
    log "Dockerfiles directory found at /home/ec2-user/apps/dockerfiles"
    # Move it to parent directory to match docker-compose.yml path
    if [ ! -d "/home/ec2-user/dockerfiles" ]; then
        mv /home/ec2-user/apps/dockerfiles /home/ec2-user/dockerfiles
        log "Moved dockerfiles to /home/ec2-user/dockerfiles"
    fi
else
    error "Dockerfiles directory not found"
    error "Expected location: /home/ec2-user/dockerfiles"
    exit 1
fi

# Verify Backstage Dockerfile exists
if [ ! -f "/home/ec2-user/dockerfiles/Dockerfile.backstage" ]; then
    error "Dockerfile.backstage not found in /home/ec2-user/dockerfiles/"
    exit 1
fi
log "Backstage Dockerfile verified at /home/ec2-user/dockerfiles/Dockerfile.backstage"

# Create symlink in apps directory as fallback for path resolution issues
if [ ! -d "/home/ec2-user/apps/dockerfiles" ] && [ -d "/home/ec2-user/dockerfiles" ]; then
    log "Creating symlink at /home/ec2-user/apps/dockerfiles for compatibility..."
    ln -sf /home/ec2-user/dockerfiles /home/ec2-user/apps/dockerfiles
    log "Symlink created successfully"
fi

# Ensure Backstage has production config
if [ ! -f "backstage-instance/app-config.production.yaml" ]; then
    warn "app-config.production.yaml not found in Backstage repo, creating from template..."
    # The production config should be in the repo, but if not, we'll use the default
    log "Using default production configuration"
fi

# Ensure app-config.production.yaml has correct database configuration
log "Updating app-config.production.yaml with correct database configuration..."
if [ -f "backstage-instance/app-config.production.yaml" ]; then
    # Check if database name is already configured
    if ! grep -q "database:" backstage-instance/app-config.production.yaml || ! grep -q "\${POSTGRES_DB}" backstage-instance/app-config.production.yaml; then
        log "Adding database name to app-config.production.yaml..."
        # Create a temporary file with the database configuration
        # Add database field after password field in the connection section
        awk '
            /password: \$\{POSTGRES_PASSWORD\}/ {
                print
                print "      database: ${POSTGRES_DB}"
                next
            }
            { print }
        ' backstage-instance/app-config.production.yaml > backstage-instance/app-config.production.yaml.tmp
        mv backstage-instance/app-config.production.yaml.tmp backstage-instance/app-config.production.yaml
        log "✓ Updated app-config.production.yaml with database configuration"
    else
        log "✓ app-config.production.yaml already has database configuration"
    fi
fi

# Fix .dockerignore to ensure source files are included in build context
log "Checking and fixing .dockerignore file..."
if [ -f "backstage-instance/.dockerignore" ]; then
    # Check if .dockerignore excludes packages/*/src
    if grep -q "^packages/\*/src$" backstage-instance/.dockerignore || grep -q "^packages/\*/src/" backstage-instance/.dockerignore; then
        log "Found packages/*/src exclusion in .dockerignore, fixing it..."
        # Create a backup
        cp backstage-instance/.dockerignore backstage-instance/.dockerignore.backup
        # Remove the exclusion lines
        grep -v "^packages/\*/src$" backstage-instance/.dockerignore | grep -v "^packages/\*/src/" > backstage-instance/.dockerignore.tmp
        mv backstage-instance/.dockerignore.tmp backstage-instance/.dockerignore
        log "✓ Fixed .dockerignore (removed packages/*/src exclusion)"
        log "Backup saved to backstage-instance/.dockerignore.backup"
    else
        log "✓ .dockerignore does not exclude packages/*/src"
    fi
else
    warn ".dockerignore not found in backstage-instance, creating one..."
    cat > backstage-instance/.dockerignore << 'EOF'
.git
.yarn/cache
.yarn/install-state.gz
node_modules
packages/*/node_modules
plugins
*.local.yaml
# Exclude test files but keep source files
packages/*/src/**/*.test.ts
packages/*/src/**/*.test.tsx
packages/*/src/**/*.spec.ts
packages/*/src/**/*.spec.tsx
packages/*/src/**/__tests__/**
packages/*/src/**/__mocks__/**
EOF
    log "✓ Created .dockerignore file"
fi


# Stop existing containers if running
log "Stopping existing containers..."
docker-compose down --remove-orphans || true

# Clean up unused Docker resources to free space
log "Cleaning up Docker resources..."
docker system prune -f
docker volume prune -f

# Ensure Docker Buildx is set up
log "Setting up Docker Buildx..."

# Docker CLI plugin discovery order (from Docker source code):
# 1. /usr/lib/docker/cli-plugins (system-wide, highest priority)
# 2. /usr/local/lib/docker/cli-plugins
# 3. $HOME/.docker/cli-plugins
# We'll use /usr/lib/docker/cli-plugins as primary location
DOCKER_PLUGIN_DIR="/usr/lib/docker/cli-plugins"

# Ensure the primary plugin directory exists
sudo mkdir -p "$DOCKER_PLUGIN_DIR"

log "Using Docker plugin directory: $DOCKER_PLUGIN_DIR"

# Set DOCKER_CLI_PLUGINS_DIR explicitly to help Docker CLI find plugins
# This is especially important when docker-compose invokes Docker CLI
export DOCKER_CLI_PLUGINS_DIR="$DOCKER_PLUGIN_DIR"

# Check if Buildx is available
BUILDX_AVAILABLE=false
if docker buildx version &>/dev/null; then
    BUILDX_AVAILABLE=true
    log "Buildx is already available"
else
    # Check if plugin exists in primary location
    if [ -f "$DOCKER_PLUGIN_DIR/docker-buildx" ] && [ -x "$DOCKER_PLUGIN_DIR/docker-buildx" ]; then
        log "Found Buildx plugin in $DOCKER_PLUGIN_DIR, verifying..."
        if "$DOCKER_PLUGIN_DIR/docker-buildx" version &>/dev/null; then
            BUILDX_AVAILABLE=true
        fi
    fi
fi

# Install or update Buildx
if [ "$BUILDX_AVAILABLE" = false ]; then
    log "Installing Docker Buildx..."
else
    # Check if existing version is too old
    BUILDX_VERSION_OUTPUT=$(docker buildx version 2>&1 || echo "")
    BUILDX_VERSION=$(echo "$BUILDX_VERSION_OUTPUT" | grep -oE 'v[0-9]+\.[0-9]+' | head -1 | sed 's/v//' || echo "")
    if [ -z "$BUILDX_VERSION" ]; then
        BUILDX_VERSION=$(echo "$BUILDX_VERSION_OUTPUT" | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1 | cut -d. -f1,2 || echo "")
    fi
    
    if [ -n "$BUILDX_VERSION" ]; then
        MAJOR=$(echo "$BUILDX_VERSION" | cut -d. -f1)
        MINOR=$(echo "$BUILDX_VERSION" | cut -d. -f2)
        if [ "$MAJOR" -gt 0 ] || ([ "$MAJOR" -eq 0 ] && [ "$MINOR" -ge 17 ]); then
            log "Buildx version $BUILDX_VERSION is already up to date (>= 0.17)"
        else
            log "Buildx version $BUILDX_VERSION is too old, updating to 0.17.0..."
            BUILDX_AVAILABLE=false
        fi
    else
        log "Could not determine Buildx version, reinstalling..."
        BUILDX_AVAILABLE=false
    fi
fi

if [ "$BUILDX_AVAILABLE" = false ]; then
    # Create all possible plugin directories
    mkdir -p $HOME/.docker/cli-plugins
    sudo mkdir -p /usr/lib/docker/cli-plugins
    sudo mkdir -p /usr/libexec/docker/cli-plugins
    sudo mkdir -p /usr/local/lib/docker/cli-plugins
    sudo mkdir -p "$DOCKER_PLUGIN_DIR"
    
    # Remove any existing old buildx installations first
    log "Removing any existing old Buildx installations..."
    sudo rm -f "$DOCKER_PLUGIN_DIR/docker-buildx"
    sudo rm -f /usr/lib/docker/cli-plugins/docker-buildx
    sudo rm -f /usr/local/lib/docker/cli-plugins/docker-buildx
    sudo rm -f /usr/libexec/docker/cli-plugins/docker-buildx
    rm -f $HOME/.docker/cli-plugins/docker-buildx
    
    # Download buildx binary v0.17.0 (meets requirement: >= 0.17)
    BUILDX_VERSION="v0.17.0"
    BUILDX_URL="https://github.com/docker/buildx/releases/download/${BUILDX_VERSION}/buildx-${BUILDX_VERSION}.linux-amd64"
    BUILDX_TMP=$(mktemp)
    
    log "Downloading Buildx ${BUILDX_VERSION}..."
    curl -SL "$BUILDX_URL" -o "$BUILDX_TMP" || {
        error "Failed to download Buildx"
        exit 1
    }
    chmod +x "$BUILDX_TMP"
    
    # Install in primary location (where Docker CLI will find it first)
    # This is the location Docker CLI checks FIRST for plugins
    sudo cp "$BUILDX_TMP" "$DOCKER_PLUGIN_DIR/docker-buildx"
    sudo chmod +x "$DOCKER_PLUGIN_DIR/docker-buildx"
    sudo chown root:root "$DOCKER_PLUGIN_DIR/docker-buildx"
    
    # Also install in other locations for redundancy
    sudo cp "$BUILDX_TMP" /usr/lib/docker/cli-plugins/docker-buildx
    sudo chmod +x /usr/lib/docker/cli-plugins/docker-buildx
    sudo chown root:root /usr/lib/docker/cli-plugins/docker-buildx
    sudo cp "$BUILDX_TMP" /usr/local/lib/docker/cli-plugins/docker-buildx
    sudo chmod +x /usr/local/lib/docker/cli-plugins/docker-buildx
    cp "$BUILDX_TMP" $HOME/.docker/cli-plugins/docker-buildx
    chmod +x $HOME/.docker/cli-plugins/docker-buildx
    
    # Also try /usr/libexec/docker/cli-plugins (alternative system location)
    sudo mkdir -p /usr/libexec/docker/cli-plugins
    sudo cp "$BUILDX_TMP" /usr/libexec/docker/cli-plugins/docker-buildx
    sudo chmod +x /usr/libexec/docker/cli-plugins/docker-buildx
    sudo chown root:root /usr/libexec/docker/cli-plugins/docker-buildx
    
    rm -f "$BUILDX_TMP"
    
    log "Buildx ${BUILDX_VERSION} installed successfully"
    
    # Verify file permissions and ownership
    log "Verifying buildx installation..."
    for location in "$DOCKER_PLUGIN_DIR/docker-buildx" \
                    "/usr/lib/docker/cli-plugins/docker-buildx" \
                    "/usr/local/lib/docker/cli-plugins/docker-buildx" \
                    "/usr/libexec/docker/cli-plugins/docker-buildx" \
                    "$HOME/.docker/cli-plugins/docker-buildx"; do
        if [ -f "$location" ] && [ -x "$location" ]; then
            log "  ✓ Buildx found and executable: $location"
        fi
    done
    
    # Verify buildx is accessible with explicit plugin directory
    log "Verifying buildx installation with explicit plugin directory..."
    export DOCKER_CLI_PLUGINS_DIR="$DOCKER_PLUGIN_DIR"
    
    # Test buildx directly from the plugin directory first
    if [ -x "$DOCKER_PLUGIN_DIR/docker-buildx" ]; then
        log "Buildx binary is installed and executable at $DOCKER_PLUGIN_DIR/docker-buildx"
    fi
    
    # Restart Docker daemon to recognize the new plugin
    log "Restarting Docker daemon to recognize Buildx..."
    sudo systemctl restart docker
    sleep 5
    
    # Verify installation - try multiple times as Docker might need a moment
    BUILDX_VERIFIED=false
    for i in {1..5}; do
        # Test with explicit plugin directory
        if DOCKER_CLI_PLUGINS_DIR="$DOCKER_PLUGIN_DIR" docker buildx version &>/dev/null; then
            BUILDX_VERSION=$(DOCKER_CLI_PLUGINS_DIR="$DOCKER_PLUGIN_DIR" docker buildx version 2>&1 | head -1)
            log "Buildx installed successfully: $BUILDX_VERSION"
            BUILDX_AVAILABLE=true
            BUILDX_VERIFIED=true
            break
        elif docker buildx version &>/dev/null; then
            # Also try without explicit directory (should work if in standard location)
            BUILDX_VERSION=$(docker buildx version 2>&1 | head -1)
            log "Buildx installed successfully: $BUILDX_VERSION"
            BUILDX_AVAILABLE=true
            BUILDX_VERIFIED=true
            break
        else
            log "Waiting for Docker to recognize buildx (attempt $i/5)..."
            sleep 2
        fi
    done
    
    if [ "$BUILDX_VERIFIED" = false ]; then
        error "Buildx installation failed - Docker CLI cannot find the plugin"
        log "Diagnostic information:"
        log "Docker version: $(docker version --format '{{.Server.Version}}' 2>/dev/null || echo 'unknown')"
        log "Docker info:"
        docker info 2>&1 | grep -i "plugins\|cli" | head -5 || true
        log "Checking plugin locations..."
        for location in "$DOCKER_PLUGIN_DIR" \
                        "/usr/lib/docker/cli-plugins" \
                        "/usr/local/lib/docker/cli-plugins" \
                        "/usr/libexec/docker/cli-plugins" \
                        "$HOME/.docker/cli-plugins"; do
            if [ -d "$location" ]; then
                log "  Location: $location"
                ls -la "$location/" 2>/dev/null | grep buildx || log "    (no buildx found)"
            fi
        done
        exit 1
    fi
fi

# Verify Buildx version is 0.17 or later
log "Verifying Buildx version meets requirement..."
BUILDX_VERSION_OUTPUT=$(docker buildx version 2>&1)
BUILDX_VERSION=$(echo "$BUILDX_VERSION_OUTPUT" | grep -oE 'v[0-9]+\.[0-9]+' | head -1 | sed 's/v//')
if [ -z "$BUILDX_VERSION" ]; then
    # Try alternative version extraction
    BUILDX_VERSION=$(echo "$BUILDX_VERSION_OUTPUT" | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1 | cut -d. -f1,2)
fi

if [ -z "$BUILDX_VERSION" ]; then
    warn "Could not determine Buildx version, but continuing..."
else
    MAJOR=$(echo "$BUILDX_VERSION" | cut -d. -f1)
    MINOR=$(echo "$BUILDX_VERSION" | cut -d. -f2)
    if [ "$MAJOR" -gt 0 ] || ([ "$MAJOR" -eq 0 ] && [ "$MINOR" -ge 17 ]); then
        log "Buildx version $BUILDX_VERSION meets requirement (>= 0.17)"
    else
        error "Buildx version $BUILDX_VERSION is too old. Required: 0.17 or later"
        exit 1
    fi
fi

# Create and use Buildx builder if it doesn't exist
log "Checking for existing Buildx builder..."
if ! docker buildx ls 2>/dev/null | grep -q "builder"; then
    log "Creating Buildx builder instance..."
    docker buildx create --use --name builder || {
        warn "Failed to create builder, attempting to use default..."
        docker buildx use default 2>/dev/null || true
    }
else
    log "Using existing Buildx builder..."
    docker buildx use builder 2>/dev/null || docker buildx use default 2>/dev/null || true
fi

# Bootstrap the builder
log "Bootstrapping Buildx builder..."
BUILDER_NAME=$(docker buildx ls 2>/dev/null | grep -E "^\*|default" | head -1 | awk '{print $1}' | sed 's/*//')
if [ -n "$BUILDER_NAME" ]; then
    docker buildx inspect --bootstrap "$BUILDER_NAME" >/dev/null 2>&1 || {
        warn "Failed to bootstrap builder, continuing anyway..."
    }
else
    warn "No builder found, docker-compose will create one automatically"
fi

# Enable BuildKit for improved build performance and features
# Note: We don't use COMPOSE_DOCKER_CLI_BUILD=1 to avoid buildx plugin discovery issues
# Docker Compose will use its own build system which still benefits from BuildKit
log "Configuring Docker BuildKit..."
export DOCKER_BUILDKIT=1

# Ensure DOCKER_CLI_PLUGINS_DIR is set so Docker CLI can find buildx
# This is critical when docker-compose invokes Docker CLI
if [ -z "$DOCKER_CLI_PLUGINS_DIR" ]; then
    export DOCKER_CLI_PLUGINS_DIR="$DOCKER_PLUGIN_DIR"
fi
log "DOCKER_CLI_PLUGINS_DIR set to: $DOCKER_CLI_PLUGINS_DIR"

# Verify docker-compose is available
if docker-compose version &>/dev/null; then
    COMPOSE_VERSION=$(docker-compose version --short 2>/dev/null || echo "unknown")
    log "Docker Compose version: $COMPOSE_VERSION"
else
    error "docker-compose not found or not working"
    exit 1
fi

# Final check: Ensure buildx builder exists and is ready
log "Ensuring buildx builder is ready..."
if ! docker buildx ls 2>/dev/null | grep -qE "^\*|default|builder"; then
    warn "No active buildx builder found, creating one..."
    docker buildx create --use --name default 2>/dev/null || {
        docker buildx create --use --name builder 2>/dev/null || {
            error "Failed to create buildx builder"
            exit 1
        }
    }
fi

# Bootstrap the active builder
ACTIVE_BUILDER=$(docker buildx ls 2>/dev/null | grep "^\*" | awk '{print $1}' | sed 's/\*//' || echo "default")
if [ -n "$ACTIVE_BUILDER" ] && [ "$ACTIVE_BUILDER" != "" ]; then
    log "Bootstrapping buildx builder: $ACTIVE_BUILDER"
    docker buildx inspect --bootstrap "$ACTIVE_BUILDER" >/dev/null 2>&1 || {
        warn "Failed to bootstrap builder, but continuing..."
    }
fi

log "Buildx verified and ready for docker-compose builds"

# Build and start containers
log "Building and starting containers..."
log "This may take 10-15 minutes on t3.small..."

# Build images one by one to manage memory usage
# We use DOCKER_BUILDKIT=1 but NOT COMPOSE_DOCKER_CLI_BUILD=1 to avoid buildx plugin discovery issues
# However, we ensure DOCKER_CLI_PLUGINS_DIR is set in case docker-compose checks for buildx

# Build images one by one to manage memory usage
log "Building PostgreSQL will start automatically..."
log "Building Backstage image with BuildKit enabled..."
log "This may take 15-20 minutes on t3.small..."
if ! DOCKER_BUILDKIT=1 DOCKER_CLI_PLUGINS_DIR="$DOCKER_PLUGIN_DIR" docker-compose build backstage 2>&1 | tee /tmp/build-backstage.log; then
    error "Failed to build Backstage image"
    log "Build error details:"
    tail -50 /tmp/build-backstage.log
    log ""
    log "Diagnostic: Checking if buildx is accessible..."
    DOCKER_CLI_PLUGINS_DIR="$DOCKER_PLUGIN_DIR" docker buildx version 2>&1 || log "  Buildx not accessible"
    exit 1
fi

log "Building Mintlify image with BuildKit enabled..."
if ! DOCKER_BUILDKIT=1 DOCKER_CLI_PLUGINS_DIR="$DOCKER_PLUGIN_DIR" docker-compose build mintlify 2>&1 | tee /tmp/build-mintlify.log; then
    error "Failed to build Mintlify image"
    log "Build error details:"
    tail -20 /tmp/build-mintlify.log
    log ""
    log "Diagnostic: Checking if buildx is accessible..."
    DOCKER_CLI_PLUGINS_DIR="$DOCKER_PLUGIN_DIR" docker buildx version 2>&1 || log "  Buildx not accessible"
    exit 1
fi

log "Starting services..."
docker-compose up -d || {
    error "Failed to start services"
    docker-compose logs --tail=50
    exit 1
}

# Wait for PostgreSQL to be ready
log "Waiting for PostgreSQL to initialize..."
sleep 15

# Initialize database
log "Initializing database..."
# Ensure postgres-init directory exists for automatic initialization
if [ ! -d "config/postgres-init" ]; then
    mkdir -p config/postgres-init
    log "Created postgres-init directory"
fi

# Run database creation script (preferred - creates new database and updates config)
if [ -f "scripts/create-database.sh" ]; then
    chmod +x scripts/create-database.sh
    if ./scripts/create-database.sh; then
        log "✓ Database created and configured successfully"
    else
        warn "Database creation had issues, trying fallback initialization..."
        # Fallback to init-database.sh
        if [ -f "scripts/init-database.sh" ]; then
            chmod +x scripts/init-database.sh
            if ./scripts/init-database.sh; then
                log "✓ Database initialized successfully (fallback method)"
            else
                warn "Database initialization had issues, but continuing..."
                log "You can manually create the database with: ./scripts/create-database.sh"
                log "Or initialize with: ./scripts/init-database.sh"
            fi
        fi
    fi
# Fallback to init-database.sh if create-database.sh doesn't exist
elif [ -f "scripts/init-database.sh" ]; then
    chmod +x scripts/init-database.sh
    if ./scripts/init-database.sh; then
        log "✓ Database initialized successfully"
    else
        warn "Database initialization had issues, but continuing..."
        log "You can manually initialize the database later with: ./scripts/init-database.sh"
        log "Or create new database with: ./scripts/create-database.sh"
    fi
else
    warn "No database initialization scripts found, skipping database initialization"
    log "You can manually create the database with: ./scripts/create-database.sh"
    log "Or initialize with: ./scripts/init-database.sh"
fi

# Wait for services to start
log "Waiting for services to initialize..."
log "PostgreSQL and Backstage may take longer to start..."
sleep 75

# Check service health
log "Checking service health..."

for i in {1..12}; do
    log "Health check attempt $i/12..."
    
    # Check if containers are running
    if docker-compose ps | grep -q "Up"; then
        log "Containers are running"
        
        # Check if services respond
        if curl -f http://localhost/health >/dev/null 2>&1; then
            log "Nginx is responding"
            break
        else
            warn "Services still starting... waiting 30 seconds"
            sleep 30
        fi
    else
        error "Some containers failed to start"
        docker-compose ps
        docker-compose logs --tail=20
        exit 1
    fi
    
    if [ $i -eq 12 ]; then
        error "Services failed to start after 6 minutes"
        docker-compose logs --tail=50
        exit 1
    fi
done

# Display status
log "Deployment completed successfully!"
echo ""
echo "📊 Container Status:"
docker-compose ps
echo ""
echo "💾 Resource Usage:"
free -h
df -h
echo ""
echo "🌐 Access URLs:"
PUBLIC_IP=$(curl -s http://169.254.169.254/latest/meta-data/public-ipv4)
echo "   Backstage: http://$PUBLIC_IP/backstage"
echo "   Mintlify Docs: http://$PUBLIC_IP"
echo "   Mintlify Docs (alt): http://$PUBLIC_IP/docs"
echo "   Health Check: http://$PUBLIC_IP/health"
echo ""
echo "🔧 Management Commands:"
echo "   View logs: docker-compose logs -f"
echo "   Restart: docker-compose restart"
echo "   Stop: docker-compose down"
echo "   Status: docker-compose ps"
echo ""
log "🎉 Deployment completed successfully!"


