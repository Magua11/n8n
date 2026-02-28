#!/bin/bash
# =============================================================================
# deploy.sh - n8n Deployment Script
# =============================================================================
# Usage:
#   ./scripts/deploy.sh              # Full deploy (pull + restart)
#   ./scripts/deploy.sh --no-pull    # Restart only (skip git pull)
#
# Called by GitHub Actions after push to main, or manually.
# Operates from the stack root (parent of this repo) where .env and the
# docker-compose.yml symlink live.
# =============================================================================

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(dirname "$SCRIPT_DIR")"
STACK_DIR="$(dirname "$REPO_DIR")"
BACKUP_DIR="$STACK_DIR/backups"

echo "=========================================="
echo "  n8n Deployment — $(date)"
echo "=========================================="
echo ""

# Check .env at stack root
if [ ! -f "$STACK_DIR/.env" ]; then
    echo "ERROR: .env not found at $STACK_DIR/.env"
    echo "  Run: ./scripts/generate-env.sh"
    exit 1
fi

# Git operations happen in the repo directory
cd "$REPO_DIR"
echo "Branch: $(git branch --show-current)"
echo "Commit: $(git log --oneline -1)"
echo ""

if [ "$1" != "--no-pull" ] && [ "$(git branch --show-current)" = "main" ]; then
    echo "Pulling latest changes..."
    git pull origin main
    echo ""
fi

# Docker operations happen from stack root (where symlink + .env live)
cd "$STACK_DIR"

# Backup database (if running)
mkdir -p "$BACKUP_DIR"
if docker ps --format '{{.Names}}' | grep -q '^n8n-db$'; then
    echo "Creating database backup..."
    docker exec n8n-db pg_dump -U n8n_user -d n8n > "$BACKUP_DIR/n8n-backup-$(date +%Y%m%d-%H%M%S).sql" 2>/dev/null \
        || echo "  Could not backup (container may not be running)"
    # Keep only last 10 backups
    ls -t "$BACKUP_DIR"/n8n-backup-*.sql 2>/dev/null | tail -n +11 | xargs rm -f 2>/dev/null || true
    echo ""
fi

echo "Stopping existing containers..."
docker compose down 2>/dev/null || true
echo ""

echo "Pulling images and starting..."
docker compose pull
docker compose up -d
echo ""

sleep 10

echo "Container status:"
docker compose ps
echo ""
echo "=========================================="
echo "  Deployment complete"
echo "=========================================="
