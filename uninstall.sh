#!/usr/bin/env bash
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "Run as root: sudo ./uninstall.sh" >&2
  exit 1
fi

systemctl disable --now warp-monitor.timer || true
rm -f /etc/systemd/system/warp-monitor.service
rm -f /etc/systemd/system/warp-monitor.timer
systemctl daemon-reload

echo "Removed systemd unit and timer"
echo "Left these files untouched:"
echo "  /etc/warp-monitor.env"
echo "  /var/lib/warp-monitor"
echo "  /opt/warp-monitor"
