---
id: "260704-kjg"
type: "quick"
status: "complete"
date: "2026-07-04"
files_modified:
  - "README.md"
  - "install.sh"
  - "uninstall.sh"
  - "scripts/check-warp-account.sh"
  - "systemd/warp-monitor.service"
  - "systemd/warp-monitor.timer"
  - "env/warp-monitor.env.example"
  - "tests/sample-unlimited.txt"
  - "tests/sample-free.txt"
  - "tests/test-parse.sh"
  - ".planning/PROJECT.md"
  - ".planning/REQUIREMENTS.md"
  - ".planning/ROADMAP.md"
  - ".planning/STATE.md"
autonomous: true
must_haves:
  truths:
    - "Telegram credentials are never embedded in the script."
    - "Default alert mode suppresses repeated Free alerts."
    - "Local tests do not require real Telegram credentials."
  artifacts:
    - "Host-level bash monitor"
    - "systemd service and timer"
    - "install/uninstall scripts"
    - "sample-based shell tests"
---

# Quick Task 260704-kjg: Warp Account Monitor

## Objective

Implement the monitor package described in `tasks/warp_monitor_codex_plan.md`.

## Tasks

### 1. Project Structure And Installer

**Files:** `README.md`, `install.sh`, `uninstall.sh`, `env/warp-monitor.env.example`

**Action:** Create the documented package layout and root-owned install flow.

**Verify:** Review paths and permissions in scripts; run shell syntax checks.

**Done:** The installer copies files into `/opt`, `/etc/systemd/system`, and
creates `/etc/warp-monitor.env` with mode `0600`.

### 2. WARP Check Script

**Files:** `scripts/check-warp-account.sh`

**Action:** Load external config, run `warp-cli --accept-tos registration show`, parse
`Account type:`, send Telegram alerts, and persist last state.

**Verify:** Run sample-backed tests for `Unlimited`, `Free`, dry-run, and repeat
`Free`.

**Done:** `ALERT_MODE=on_change` sends only the first `Free` alert and does not
duplicate later runs.

### 3. systemd Units And Tests

**Files:** `systemd/warp-monitor.service`, `systemd/warp-monitor.timer`,
`tests/*`

**Action:** Add daily timer with jitter/persistence and local shell tests.

**Verify:** Run `bash tests/test-parse.sh` plus syntax checks for all scripts.

**Done:** Tests pass without real Telegram credentials.
