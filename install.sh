#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ "${EUID}" -ne 0 ]]; then
  echo "Run as root: sudo ./install.sh" >&2
  exit 1
fi

if ! command -v systemctl >/dev/null 2>&1; then
  echo "systemctl is required for the systemd timer install" >&2
  exit 1
fi

install -d -m 0755 /opt/warp-monitor
install -d -m 0755 /var/lib/warp-monitor

install -m 0755 "${SCRIPT_DIR}/scripts/check-warp-account.sh" /opt/warp-monitor/check-warp-account.sh
install -m 0644 "${SCRIPT_DIR}/systemd/warp-monitor.service" /etc/systemd/system/warp-monitor.service
install -m 0644 "${SCRIPT_DIR}/systemd/warp-monitor.timer" /etc/systemd/system/warp-monitor.timer

if [[ ! -f /etc/warp-monitor.env ]]; then
  install -m 0600 "${SCRIPT_DIR}/env/warp-monitor.env.example" /etc/warp-monitor.env
  echo "Created /etc/warp-monitor.env"
  echo "Edit it and set TELEGRAM_BOT_TOKEN and TELEGRAM_CHAT_ID"
else
  chmod 0600 /etc/warp-monitor.env
  echo "Kept existing /etc/warp-monitor.env"
fi

systemctl daemon-reload
systemctl enable warp-monitor.timer
systemctl start warp-monitor.timer

echo "Installed warp-monitor"
echo "Check timer: systemctl status warp-monitor.timer"
echo "Run manually: systemctl start warp-monitor.service"
echo "Logs: journalctl -u warp-monitor.service -n 100 --no-pager"
