# Warp Account Monitor

## What This Is

Warp Account Monitor is a small host-level Linux monitoring package. It checks
Cloudflare WARP account status with `warp-cli --accept-tos registration show`
and sends a Telegram alert if the account type changes to `Free`.

The monitor is for a server where WARP already runs on the host. It deliberately
does not patch Marzban, does not add a second Telegram polling bot, and does not
try to run `warp-cli` from a Docker sidecar.

## Core Value

Detect `Unlimited -> Free` WARP account degradation and notify the operator
without Telegram spam.

## Requirements

### Validated

(None yet - ship to validate)

### Active

- [ ] Provide a host-level bash check for `warp-cli --accept-tos registration show`.
- [ ] Parse `Account type:` values for `Unlimited`, `Free`, missing, and unknown.
- [ ] Send a prominent WARP alert through Telegram Bot API when required.
- [ ] Suppress duplicate `Free` alerts in `ALERT_MODE=on_change`.
- [ ] Keep Telegram token outside the script in `/etc/warp-monitor.env`.
- [ ] Install and schedule the check through systemd service and timer files.
- [ ] Provide local tests for parsing, dry-run behavior, and duplicate suppression.

### Out of Scope

- Docker sidecar monitoring - `warp-cli` usually depends on host-level WARP state.
- Patching Marzban or its bot - direct Telegram Bot API `sendMessage` is enough.
- Storing Telegram credentials in git - token and chat id belong in local config.

## Context

The canonical task description is `tasks/warp_monitor_codex_plan.md`. It chooses
a systemd timer plus bash script as the default architecture and defines the file
layout, configuration, alert modes, install flow, and verification criteria.

## Constraints

- **Runtime**: Linux host with `warp-cli`, `bash`, `curl`, and systemd available.
- **Security**: Telegram credentials must live in `/etc/warp-monitor.env` with
  mode `0600`.
- **Operational**: Logs go to stdout/stderr so journald captures them.
- **Noise control**: Default alert behavior must avoid repeating the same `Free`
  alert every day.

## Key Decisions

| Decision | Rationale | Outcome |
|----------|-----------|---------|
| Use host-level systemd timer | Best fit for host WARP state and journald logs | - Pending |
| Use Telegram Bot API directly | Avoids Marzban/container coupling | - Pending |
| Default to `ALERT_MODE=on_change` | Prevents notification spam | - Pending |
| Treat `Free` as alert state, not process failure | Keeps systemd service healthy for valid parsed states | - Pending |
| Include `--accept-tos` in the default WARP command | systemd runs without a TTY and `warp-cli` can otherwise fail on Terms of Service acceptance | - Pending |
| Use prominent Free alert text | The production notification should stand out in Telegram | - Pending |

## Evolution

This document evolves at phase transitions and milestone boundaries.

**After each phase transition**
1. Requirements invalidated? Move to Out of Scope with reason.
2. Requirements validated? Move to Validated with phase reference.
3. New requirements emerged? Add to Active.
4. Decisions to log? Add to Key Decisions.
5. "What This Is" still accurate? Update if drifted.

**After each milestone**
1. Full review of all sections.
2. Core Value check - still the right priority?
3. Audit Out of Scope - reasons still valid?
4. Update Context with current state.

---
*Last updated: 2026-07-04 after initialization from tasks/warp_monitor_codex_plan.md*
