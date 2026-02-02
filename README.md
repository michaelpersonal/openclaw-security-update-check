# OpenClaw Security Update Check

Automated daily checks for OpenClaw updates and security advisories, with notifications via Telegram (or other channels).

## Why?

On 2026-01-31, a [critical 1-click RCE vulnerability](https://github.com/openclaw/openclaw/security/advisories/GHSA-g8p2-7wf7-98mq) was disclosed for OpenClaw. An attacker could execute arbitrary code on your system just by having you visit a malicious webpage.

This repo provides scripts to:
1. **Get notified daily** about new OpenClaw versions and security advisories
2. **Update quickly** when patches are available

## Quick Start

```bash
# Clone the repo
git clone https://github.com/michaelpersonal/openclaw-security-update-check.git
cd openclaw-security-update-check

# Make scripts executable
chmod +x *.sh

# Set up daily update check (requires your Telegram chat ID)
./setup-update-check.sh --chat-id YOUR_TELEGRAM_CHAT_ID --test

# Or just copy the update script to your PATH
cp update-openclaw.sh ~/bin/
```

## Scripts

### `update-openclaw.sh`

Updates OpenClaw to the latest version and restarts the gateway.

```bash
# Basic usage
./update-openclaw.sh

# With custom gateway settings
OPENCLAW_GATEWAY_PORT=8080 ./update-openclaw.sh
```

**Environment variables:**
| Variable | Default | Description |
|----------|---------|-------------|
| `OPENCLAW_GATEWAY_BIND` | `loopback` | Gateway bind address |
| `OPENCLAW_GATEWAY_PORT` | `18789` | Gateway port |
| `OPENCLAW_LOG_FILE` | `/tmp/openclaw-gateway.log` | Gateway log location |

### `setup-update-check.sh`

Creates a daily cron job that checks for updates and security advisories.

```bash
# Basic setup (daily at 10am Eastern, notify via Telegram)
./setup-update-check.sh --chat-id 123456789

# Custom schedule (9am Pacific)
./setup-update-check.sh --chat-id 123456789 --hour 9 --timezone America/Los_Angeles

# Set up and test immediately
./setup-update-check.sh --chat-id 123456789 --test

# Remove the cron job
./setup-update-check.sh --remove
```

**Options:**
| Option | Default | Description |
|--------|---------|-------------|
| `--chat-id <id>` | (required) | Telegram chat ID for notifications |
| `--hour <0-23>` | `10` | Hour to run daily check |
| `--timezone <tz>` | `America/New_York` | IANA timezone |
| `--channel <ch>` | `telegram` | Delivery channel (telegram, discord, slack) |
| `--test` | - | Run check immediately after setup |
| `--remove` | - | Remove existing cron job |

## Finding Your Telegram Chat ID

1. Message your OpenClaw bot on Telegram
2. Run: `openclaw channels status --probe` (or `clawdbot channels status --probe`)
3. Look for the chat ID in the output

## What the Daily Check Does

The agent will:
1. Compare `npm view openclaw version` with your installed version
2. Check [GitHub Security Advisories](https://github.com/openclaw/openclaw/security/advisories)
3. Alert you if updates are available
4. Emphasize urgency for HIGH/CRITICAL security issues
5. Recommend running `update-openclaw.sh`

## Manual Commands

```bash
# Check current version
openclaw --version

# Check latest available version
npm view openclaw version

# View security advisories via GitHub CLI
gh api repos/openclaw/openclaw/security-advisories --jq '.[] | "\(.severity): \(.summary)"'

# Manually trigger the update check
openclaw cron run --force $(openclaw cron list --json | jq -r '.jobs[] | select(.name == "openclaw-update-check") | .id')

# List all cron jobs
openclaw cron list
```

## Requirements

- Node.js 22+
- OpenClaw/Clawdbot installed globally (`npm install -g openclaw`)
- OpenClaw gateway running with Telegram (or other channel) configured
- `jq` (for JSON parsing in scripts)

## Security Best Practices

1. **Keep OpenClaw updated** - Run `update-openclaw.sh` regularly
2. **Watch the repo** - [Enable security alerts](https://github.com/openclaw/openclaw) on GitHub
3. **Use loopback binding** - Don't expose the gateway to the network unless necessary
4. **Review gateway tokens** - Rotate tokens if you suspect compromise

## License

MIT

## Credits

Inspired by [GHSA-g8p2-7wf7-98mq](https://github.com/openclaw/openclaw/security/advisories/GHSA-g8p2-7wf7-98mq) disclosure.
