# Warp Account Monitor

Host-level monitor that checks the Cloudflare WARP account type once a day and
sends a Telegram alert if the account changes to `Free`.

The monitor is intentionally outside Marzban and outside Docker. It runs on the
host through a systemd timer, calls `warp-cli registration show`, parses
`Account type:`, and sends a direct Telegram Bot API `sendMessage` request.

## Files

```text
install.sh
uninstall.sh
scripts/check-warp-account.sh
systemd/warp-monitor.service
systemd/warp-monitor.timer
env/warp-monitor.env.example
tests/sample-unlimited.txt
tests/sample-free.txt
tests/test-parse.sh
```

## Install

```bash
sudo ./install.sh
sudo nano /etc/warp-monitor.env
sudo systemctl start warp-monitor.service
sudo journalctl -u warp-monitor.service -n 100 --no-pager
systemctl list-timers | grep warp-monitor
```

`install.sh` creates `/etc/warp-monitor.env` from the example if it does not
already exist. Put the Telegram bot token and chat id there. Do not commit real
tokens.

## Configuration

```bash
TELEGRAM_BOT_TOKEN="123456:ABCDEF..."
TELEGRAM_CHAT_ID="123456789"

ALERT_MODE="on_change"
ALERT_ON_ERROR="true"
DRY_RUN="false"

STATE_DIR="/var/lib/warp-monitor"
STATE_FILE="/var/lib/warp-monitor/last_account_type"
WARP_CLI_CMD="warp-cli registration show"
```

`ALERT_MODE` values:

- `on_change`: send `Warp changed to Free` only when the previous state was not
  `Free`.
- `always`: send the alert on every run while the account type is `Free`.

`DRY_RUN=true` logs the Telegram message that would be sent and does not require
a Telegram token.

## Manual Run

```bash
CONFIG_FILE=/etc/warp-monitor.env /opt/warp-monitor/check-warp-account.sh
```

For local testing without sending Telegram messages:

```bash
DRY_RUN=true ./scripts/check-warp-account.sh
```

## Tests

```bash
bash tests/test-parse.sh
```

The tests cover parsing `Unlimited`, parsing `Free`, dry-run alert behavior, and
`ALERT_MODE=on_change` duplicate suppression.

## Uninstall

```bash
sudo ./uninstall.sh
```

Uninstall removes the systemd service and timer. It leaves `/etc/warp-monitor.env`,
`/var/lib/warp-monitor`, and `/opt/warp-monitor` untouched by default.
