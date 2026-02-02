#!/bin/bash
# update-openclaw.sh - Update OpenClaw and restart gateway
# https://github.com/michaelpersonal/openclaw-security-update-check

set -e

# Configuration (override via environment variables)
OPENCLAW_GATEWAY_BIND="${OPENCLAW_GATEWAY_BIND:-loopback}"
OPENCLAW_GATEWAY_PORT="${OPENCLAW_GATEWAY_PORT:-18789}"
OPENCLAW_LOG_FILE="${OPENCLAW_LOG_FILE:-/tmp/openclaw-gateway.log}"

# Detect Node version manager and ensure Node 22+
load_node() {
    if command -v nvm &>/dev/null; then
        nvm use 22 2>/dev/null || nvm use node
    elif [ -f "$HOME/.nvm/nvm.sh" ]; then
        source "$HOME/.nvm/nvm.sh"
        nvm use 22 2>/dev/null || nvm use node
    elif command -v fnm &>/dev/null; then
        eval "$(fnm env)"
        fnm use 22 2>/dev/null || fnm use default
    fi

    # Verify Node version
    NODE_VERSION=$(node -v | cut -d'v' -f2 | cut -d'.' -f1)
    if [ "$NODE_VERSION" -lt 22 ]; then
        echo "Error: OpenClaw requires Node 22+. Current: $(node -v)"
        exit 1
    fi
}

# Find openclaw/clawdbot binary
find_openclaw() {
    if command -v openclaw &>/dev/null; then
        echo "openclaw"
    elif command -v clawdbot &>/dev/null; then
        echo "clawdbot"
    elif [ -x "$HOME/.npm-global/bin/openclaw" ]; then
        echo "$HOME/.npm-global/bin/openclaw"
    elif [ -x "$HOME/.npm-global/bin/clawdbot" ]; then
        echo "$HOME/.npm-global/bin/clawdbot"
    else
        echo ""
    fi
}

main() {
    echo "=== OpenClaw Update Script ==="

    # Load correct Node version
    load_node

    # Find binary
    OPENCLAW_BIN=$(find_openclaw)
    if [ -z "$OPENCLAW_BIN" ]; then
        echo "Error: openclaw/clawdbot not found. Install with: npm install -g openclaw"
        exit 1
    fi

    # Show current version
    CURRENT_VERSION=$($OPENCLAW_BIN --version 2>/dev/null || echo "unknown")
    echo "Current version: $CURRENT_VERSION"

    # Check for updates
    LATEST_VERSION=$(npm view openclaw version 2>/dev/null || echo "unknown")
    echo "Latest version:  $LATEST_VERSION"

    if [ "$CURRENT_VERSION" = "$LATEST_VERSION" ]; then
        echo "Already up to date!"
        exit 0
    fi

    # Update
    echo "Updating..."
    npm install -g openclaw@latest

    # Verify new version
    NEW_VERSION=$($OPENCLAW_BIN --version 2>/dev/null || echo "unknown")
    echo "New version: $NEW_VERSION"

    # Restart gateway
    echo "Restarting gateway..."
    pkill -9 -f "openclaw-gateway\|clawdbot-gateway" 2>/dev/null || true
    sleep 1

    nohup $OPENCLAW_BIN gateway run \
        --bind "$OPENCLAW_GATEWAY_BIND" \
        --port "$OPENCLAW_GATEWAY_PORT" \
        --force > "$OPENCLAW_LOG_FILE" 2>&1 &

    sleep 2

    # Verify gateway
    if $OPENCLAW_BIN channels status --probe 2>/dev/null | grep -q "Gateway reachable"; then
        echo "Gateway restarted successfully!"
    else
        echo "Warning: Gateway may not have started. Check: $OPENCLAW_LOG_FILE"
    fi

    echo "=== Update complete ==="
}

main "$@"
