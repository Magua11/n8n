#!/bin/bash
# =============================================================================
# generate-env.sh - Generate .env with secure random secrets
# =============================================================================
# Creates .env at the stack root (parent of this repo) with cryptographically
# secure random passwords and encryption keys.
#
# Usage: ./scripts/generate-env.sh
#
# This script is meant to be run by a HUMAN, not by AI agents.
# Agents must NEVER read, generate, or handle secrets directly.
# =============================================================================

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(dirname "$SCRIPT_DIR")"
STACK_DIR="$(dirname "$REPO_DIR")"
ENV_FILE="$STACK_DIR/.env"

if [ -f "$ENV_FILE" ]; then
    echo "WARNING: $ENV_FILE already exists!"
    echo ""
    read -p "Overwrite? This will destroy the current encryption key. [y/N] " -n 1 -r
    echo ""
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        echo "Aborted."
        exit 1
    fi
    # Back up the old .env
    cp "$ENV_FILE" "$ENV_FILE.bak.$(date +%Y%m%d-%H%M%S)"
    echo "Old .env backed up."
fi

# Generate secrets
POSTGRES_PASSWORD="$(openssl rand -base64 24 | tr -dc 'a-zA-Z0-9' | head -c 24)"
N8N_ENCRYPTION_KEY="$(openssl rand -hex 32)"

echo ""
echo "Enter your configuration (press Enter for defaults):"
echo ""

read -p "Timezone [UTC]: " TIMEZONE
TIMEZONE="${TIMEZONE:-UTC}"

read -p "n8n protocol (http/https) [https]: " PROTOCOL
PROTOCOL="${PROTOCOL:-https}"

read -p "Public webhook URL (e.g. https://n8n.yourdomain.com/): " WEBHOOK_URL
if [ -z "$WEBHOOK_URL" ]; then
    echo "  WARNING: No webhook URL set. Webhooks won't work until configured."
    WEBHOOK_URL=""
fi

cat > "$ENV_FILE" << EOF
# =============================================================================
# n8n Environment — generated $(date +%Y-%m-%d)
# =============================================================================
# NEVER commit this file. NEVER let AI agents read it.
# Back up N8N_ENCRYPTION_KEY — if lost, all stored credentials are unrecoverable.
# =============================================================================

# Database
POSTGRES_DB=n8n
POSTGRES_USER=n8n_user
POSTGRES_PASSWORD=$POSTGRES_PASSWORD

# n8n encryption key — CRITICAL, back this up!
N8N_ENCRYPTION_KEY=$N8N_ENCRYPTION_KEY

# Timezone
GENERIC_TIMEZONE=$TIMEZONE

# Reverse proxy
N8N_PROTOCOL=$PROTOCOL
WEBHOOK_URL=$WEBHOOK_URL
N8N_HOST=0.0.0.0
EOF

chmod 600 "$ENV_FILE"

echo ""
echo "=========================================="
echo "  .env generated at: $ENV_FILE"
echo "=========================================="
echo ""
echo "CRITICAL — Back up your encryption key NOW:"
echo "  $N8N_ENCRYPTION_KEY"
echo ""
echo "Store it in a password manager. If lost, all n8n credentials are unrecoverable."
echo ""
echo "Next steps:"
echo "  cd $STACK_DIR && docker compose up -d"
echo ""
