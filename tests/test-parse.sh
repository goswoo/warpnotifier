#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="${ROOT_DIR}/scripts/check-warp-account.sh"
TMP_DIR="$(mktemp -d)"
FREE_ALERT_TEXT=$'🚨 WARP ALERT 🚨\n\nAccount type changed to FREE'

trap 'rm -rf "$TMP_DIR"' EXIT

make_cmd() {
  local sample="$1"
  printf 'cat %q' "${ROOT_DIR}/tests/${sample}"
}

run_check() {
  local sample="$1"
  local alert_mode="${2:-on_change}"
  local cmd

  cmd="$(make_cmd "$sample")"

  CONFIG_FILE=/dev/null \
    STATE_DIR="${TMP_DIR}/state" \
    STATE_FILE="${TMP_DIR}/state/last_account_type" \
    WARP_CLI_CMD="$cmd" \
    ALERT_MODE="$alert_mode" \
    DRY_RUN=true \
    "$SCRIPT" 2>&1
}

assert_contains() {
  local haystack="$1"
  local needle="$2"

  if [[ "$haystack" != *"$needle"* ]]; then
    printf 'Expected output to contain: %s\n\nOutput:\n%s\n' "$needle" "$haystack" >&2
    exit 1
  fi
}

assert_not_contains() {
  local haystack="$1"
  local needle="$2"

  if [[ "$haystack" == *"$needle"* ]]; then
    printf 'Expected output not to contain: %s\n\nOutput:\n%s\n' "$needle" "$haystack" >&2
    exit 1
  fi
}

rm -rf "${TMP_DIR}/state"
output="$(run_check sample-unlimited.txt)"
assert_contains "$output" "Current Account type: Unlimited"
assert_not_contains "$output" "would send Telegram message"

rm -rf "${TMP_DIR}/state"
output="$(run_check sample-free.txt)"
assert_contains "$output" "Current Account type: Free"
assert_contains "$output" "DRY_RUN=true, would send Telegram message: ${FREE_ALERT_TEXT}"

rm -rf "${TMP_DIR}/state"
first_output="$(run_check sample-free.txt)"
second_output="$(run_check sample-free.txt)"
assert_contains "$first_output" "would send Telegram message: ${FREE_ALERT_TEXT}"
assert_contains "$second_output" "Account is still Free, alert already sent before"
assert_not_contains "$second_output" "would send Telegram message: ${FREE_ALERT_TEXT}"

rm -rf "${TMP_DIR}/state"
always_first="$(run_check sample-free.txt always)"
always_second="$(run_check sample-free.txt always)"
assert_contains "$always_first" "would send Telegram message: ${FREE_ALERT_TEXT}"
assert_contains "$always_second" "would send Telegram message: ${FREE_ALERT_TEXT}"

echo "OK"
