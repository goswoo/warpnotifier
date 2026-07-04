#!/usr/bin/env bash
set -euo pipefail

CONFIG_FILE="${CONFIG_FILE:-/etc/warp-monitor.env}"

if [[ -f "$CONFIG_FILE" ]]; then
  # shellcheck disable=SC1090
  source "$CONFIG_FILE"
fi

TELEGRAM_BOT_TOKEN="${TELEGRAM_BOT_TOKEN:-}"
TELEGRAM_CHAT_ID="${TELEGRAM_CHAT_ID:-}"
TELEGRAM_API_BASE="${TELEGRAM_API_BASE:-https://api.telegram.org}"
TELEGRAM_TIMEOUT_SECONDS="${TELEGRAM_TIMEOUT_SECONDS:-15}"

ALERT_MODE="${ALERT_MODE:-on_change}"
ALERT_ON_ERROR="${ALERT_ON_ERROR:-true}"
DRY_RUN="${DRY_RUN:-false}"
FREE_ALERT_TEXT="${FREE_ALERT_TEXT:-}"

if [[ -z "$FREE_ALERT_TEXT" ]]; then
  FREE_ALERT_TEXT=$'🚨 WARP ALERT 🚨\n\nAccount type changed to FREE'
fi

STATE_DIR="${STATE_DIR:-/var/lib/warp-monitor}"
STATE_FILE="${STATE_FILE:-$STATE_DIR/last_account_type}"
WARP_CLI_CMD="${WARP_CLI_CMD:-warp-cli --accept-tos registration show}"

log() {
  printf '[%s] %s\n' "$(date -Is)" "$*" >&2
}

is_true() {
  case "${1,,}" in
    true|1|yes|y|on) return 0 ;;
    *) return 1 ;;
  esac
}

parse_account_type() {
  awk -F ':' '
    /^[[:space:]]*Account type[[:space:]]*:/ {
      value=$2
      gsub(/^[ \t\r\n]+|[ \t\r\n]+$/, "", value)
      print value
      exit
    }
  '
}

send_telegram() {
  local text="$1"

  if is_true "$DRY_RUN"; then
    log "DRY_RUN=true, would send Telegram message: $text"
    return 0
  fi

  if [[ -z "$TELEGRAM_BOT_TOKEN" || -z "$TELEGRAM_CHAT_ID" ]]; then
    log "Telegram config is missing: TELEGRAM_BOT_TOKEN or TELEGRAM_CHAT_ID"
    return 1
  fi

  curl -fsS --max-time "$TELEGRAM_TIMEOUT_SECONDS" \
    -X POST "${TELEGRAM_API_BASE}/bot${TELEGRAM_BOT_TOKEN}/sendMessage" \
    -d chat_id="${TELEGRAM_CHAT_ID}" \
    --data-urlencode text="${text}" \
    >/dev/null
}

run_warp_cli() {
  if [[ -z "$WARP_CLI_CMD" ]]; then
    log "WARP_CLI_CMD is empty"
    return 1
  fi

  bash -c "$WARP_CLI_CMD"
}

read_previous_type() {
  if [[ -f "$STATE_FILE" ]]; then
    tr -d '\r\n' < "$STATE_FILE" || true
  fi
}

write_state() {
  local account_type="$1"
  local state_parent
  local tmp_file

  state_parent="$(dirname "$STATE_FILE")"
  mkdir -p "$state_parent"
  tmp_file="$(mktemp "${state_parent}/.last_account_type.XXXXXX")"
  printf '%s\n' "$account_type" > "$tmp_file"
  mv "$tmp_file" "$STATE_FILE"
}

alert_on_error() {
  local text="$1"

  if is_true "$ALERT_ON_ERROR"; then
    if ! send_telegram "$text"; then
      log "Failed to send error alert"
    fi
  fi
}

handle_free() {
  local previous_type="$1"

  case "$ALERT_MODE" in
    always)
      send_telegram "$FREE_ALERT_TEXT"
      ;;
    on_change)
      if [[ "$previous_type" != "Free" ]]; then
        send_telegram "$FREE_ALERT_TEXT"
      else
        log "Account is still Free, alert already sent before"
      fi
      ;;
    *)
      log "Unknown ALERT_MODE: $ALERT_MODE"
      exit 4
      ;;
  esac
}

main() {
  local output
  local account_type
  local previous_type

  log "Running WARP account check"

  if ! output="$(run_warp_cli 2>&1)"; then
    log "warp-cli failed: $output"
    alert_on_error "WARP account check failed: warp-cli command error"
    exit 2
  fi

  account_type="$(printf '%s\n' "$output" | parse_account_type || true)"

  if [[ -z "$account_type" ]]; then
    log "Could not parse Account type from warp-cli output"
    alert_on_error "WARP account check failed: Account type not found"
    exit 3
  fi

  previous_type="$(read_previous_type)"

  log "Current Account type: $account_type"
  log "Previous Account type: ${previous_type:-unknown}"

  case "$account_type" in
    Unlimited)
      log "Account type is Unlimited, no alert needed"
      write_state "$account_type"
      ;;
    Free)
      if ! handle_free "$previous_type"; then
        log "Failed to send Free account alert"
        exit 6
      fi
      write_state "$account_type"
      ;;
    *)
      log "Unknown Account type: $account_type"
      alert_on_error "WARP account check warning: unknown Account type: $account_type"
      write_state "$account_type"
      exit 5
      ;;
  esac
}

main "$@"
