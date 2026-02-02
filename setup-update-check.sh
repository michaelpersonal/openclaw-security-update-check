#!/bin/bash
# setup-update-check.sh - Set up daily OpenClaw update/security check cron job
# https://github.com/michaelpersonal/openclaw-security-update-check

set -e

# Configuration (override via environment or prompts)
TELEGRAM_CHAT_ID="${TELEGRAM_CHAT_ID:-}"
CRON_HOUR="${CRON_HOUR:-10}"
CRON_TIMEZONE="${CRON_TIMEZONE:-America/New_York}"
DELIVERY_CHANNEL="${DELIVERY_CHANNEL:-telegram}"

# Detect Node version manager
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

usage() {
    cat << EOF
Usage: $0 [OPTIONS]

Set up a daily OpenClaw update and security advisory check.

Options:
  --chat-id <id>      Telegram chat ID for notifications (required)
  --hour <0-23>       Hour to run check (default: 10)
  --timezone <tz>     IANA timezone (default: America/New_York)
  --channel <ch>      Delivery channel: telegram, discord, slack (default: telegram)
  --test              Run the check immediately after setup
  --remove            Remove existing update-check cron job
  -h, --help          Show this help

Environment variables:
  TELEGRAM_CHAT_ID    Alternative to --chat-id
  CRON_HOUR           Alternative to --hour
  CRON_TIMEZONE       Alternative to --timezone
  DELIVERY_CHANNEL    Alternative to --channel

Examples:
  $0 --chat-id 123456789
  $0 --chat-id 123456789 --hour 9 --timezone America/Los_Angeles
  TELEGRAM_CHAT_ID=123456789 $0 --test
EOF
    exit 0
}

# Parse arguments
RUN_TEST=false
REMOVE_JOB=false

while [[ $# -gt 0 ]]; do
    case $1 in
        --chat-id)
            TELEGRAM_CHAT_ID="$2"
            shift 2
            ;;
        --hour)
            CRON_HOUR="$2"
            shift 2
            ;;
        --timezone)
            CRON_TIMEZONE="$2"
            shift 2
            ;;
        --channel)
            DELIVERY_CHANNEL="$2"
            shift 2
            ;;
        --test)
            RUN_TEST=true
            shift
            ;;
        --remove)
            REMOVE_JOB=true
            shift
            ;;
        -h|--help)
            usage
            ;;
        *)
            echo "Unknown option: $1"
            usage
            ;;
    esac
done

main() {
    echo "=== OpenClaw Update Check Setup ==="

    # Load Node
    load_node

    # Find binary
    OPENCLAW_BIN=$(find_openclaw)
    if [ -z "$OPENCLAW_BIN" ]; then
        echo "Error: openclaw/clawdbot not found. Install with: npm install -g openclaw"
        exit 1
    fi

    echo "Using: $OPENCLAW_BIN ($(${OPENCLAW_BIN} --version))"

    # Remove existing job if requested
    if [ "$REMOVE_JOB" = true ]; then
        echo "Removing existing openclaw-update-check job..."
        $OPENCLAW_BIN cron delete openclaw-update-check 2>/dev/null || true
        echo "Done."
        exit 0
    fi

    # Validate chat ID
    if [ -z "$TELEGRAM_CHAT_ID" ]; then
        echo "Error: --chat-id is required"
        echo ""
        echo "To find your Telegram chat ID:"
        echo "  1. Message your OpenClaw bot on Telegram"
        echo "  2. Run: $OPENCLAW_BIN channels status --probe"
        echo "  3. Look for the chat ID in the output"
        echo ""
        usage
    fi

    # Check if job already exists
    if $OPENCLAW_BIN cron list 2>/dev/null | grep -q "openclaw-update-check"; then
        echo "Job 'openclaw-update-check' already exists. Removing old job..."
        $OPENCLAW_BIN cron delete openclaw-update-check 2>/dev/null || true
    fi

    # Create the cron job
    echo "Creating cron job..."
    echo "  Schedule: Daily at ${CRON_HOUR}:00 ${CRON_TIMEZONE}"
    echo "  Delivery: ${DELIVERY_CHANNEL} -> ${TELEGRAM_CHAT_ID}"

    JOB_MESSAGE="Check for OpenClaw updates and security advisories:

1. Run 'npm view openclaw version' to get the latest version
2. Run 'openclaw --version' or 'clawdbot --version' to get current version
3. If a newer version is available, alert me with both version numbers
4. Check https://github.com/openclaw/openclaw/security/advisories for new security issues
5. If there are HIGH or CRITICAL advisories, emphasize urgency
6. Recommend running the update script if updates are available"

    $OPENCLAW_BIN cron add \
        --name "openclaw-update-check" \
        --cron "0 ${CRON_HOUR} * * *" \
        --tz "${CRON_TIMEZONE}" \
        --session isolated \
        --message "$JOB_MESSAGE" \
        --deliver \
        --channel "${DELIVERY_CHANNEL}" \
        --to "${TELEGRAM_CHAT_ID}"

    echo ""
    echo "Cron job created successfully!"
    $OPENCLAW_BIN cron list | grep "openclaw-update-check"

    # Run test if requested
    if [ "$RUN_TEST" = true ]; then
        echo ""
        echo "Running test..."
        JOB_ID=$($OPENCLAW_BIN cron list --json | jq -r '.jobs[] | select(.name == "openclaw-update-check") | .id')
        if [ -n "$JOB_ID" ]; then
            $OPENCLAW_BIN cron run --force "$JOB_ID"
            echo "Test triggered! Check your ${DELIVERY_CHANNEL} for the notification."
        else
            echo "Warning: Could not find job ID for test"
        fi
    fi

    echo ""
    echo "=== Setup complete ==="
    echo ""
    echo "Commands:"
    echo "  Test now:  $OPENCLAW_BIN cron run --force \$(${OPENCLAW_BIN} cron list --json | jq -r '.jobs[] | select(.name == \"openclaw-update-check\") | .id')"
    echo "  Disable:   $OPENCLAW_BIN cron disable openclaw-update-check"
    echo "  Remove:    $0 --remove"
}

main
