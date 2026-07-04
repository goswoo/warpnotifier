# Requirements: Warp Account Monitor

**Defined:** 2026-07-04
**Core Value:** Detect `Unlimited -> Free` WARP account degradation and notify the operator without Telegram spam.

## v1 Requirements

### WARP Check

- [x] **WARP-01**: The script runs `warp-cli --accept-tos registration show` by default.
- [x] **WARP-02**: The script extracts the first `Account type:` value.
- [x] **WARP-03**: The script treats `Unlimited` as a no-alert successful state.
- [x] **WARP-04**: The script treats `Free` as an alertable successful state.
- [x] **WARP-05**: The script returns clear nonzero exit codes for command, parsing, unknown value, and alert send failures.

### Telegram Alerting

- [x] **ALRT-01**: Telegram token and chat id are read from external config, not embedded in the script.
- [x] **ALRT-02**: `DRY_RUN=true` logs the message that would be sent without using Telegram.
- [x] **ALRT-03**: `ALERT_MODE=on_change` sends the configured Free alert text only when the previous state was not `Free`.
- [x] **ALRT-04**: `ALERT_MODE=always` sends the configured Free alert text on every `Free` run.
- [x] **ALRT-05**: `ALERT_ON_ERROR=true` can send alerts for command or parse failures.

### Operations

- [x] **OPS-01**: `install.sh` installs the script into `/opt/warp-monitor/`.
- [x] **OPS-02**: `install.sh` installs systemd service and timer units.
- [x] **OPS-03**: `install.sh` creates `/etc/warp-monitor.env` from an example with mode `0600` when missing.
- [x] **OPS-04**: `uninstall.sh` removes the systemd unit and timer without deleting config or state.
- [x] **OPS-05**: The systemd timer runs daily with `RandomizedDelaySec=15m` and `Persistent=true`.

### Tests

- [x] **TEST-01**: Tests verify parsing `Unlimited`.
- [x] **TEST-02**: Tests verify parsing `Free`.
- [x] **TEST-03**: Tests verify `DRY_RUN=true` behavior.
- [x] **TEST-04**: Tests verify duplicate suppression for repeated `Free` in `ALERT_MODE=on_change`.

## v2 Requirements

(None yet)

## Out of Scope

| Feature | Reason |
|---------|--------|
| Docker sidecar | Host WARP state makes container access fragile. |
| Marzban bot patching | Direct Telegram Bot API sendMessage is enough. |
| Real Telegram integration tests | Would require real credentials and network access. |

## Traceability

| Requirement | Phase | Status |
|-------------|-------|--------|
| WARP-01 | Quick Task 260704-kjg | Complete |
| WARP-02 | Quick Task 260704-kjg | Complete |
| WARP-03 | Quick Task 260704-kjg | Complete |
| WARP-04 | Quick Task 260704-kjg | Complete |
| WARP-05 | Quick Task 260704-kjg | Complete |
| ALRT-01 | Quick Task 260704-kjg | Complete |
| ALRT-02 | Quick Task 260704-kjg | Complete |
| ALRT-03 | Quick Task 260704-kjg | Complete |
| ALRT-04 | Quick Task 260704-kjg | Complete |
| ALRT-05 | Quick Task 260704-kjg | Complete |
| OPS-01 | Quick Task 260704-kjg | Complete |
| OPS-02 | Quick Task 260704-kjg | Complete |
| OPS-03 | Quick Task 260704-kjg | Complete |
| OPS-04 | Quick Task 260704-kjg | Complete |
| OPS-05 | Quick Task 260704-kjg | Complete |
| TEST-01 | Quick Task 260704-kjg | Complete |
| TEST-02 | Quick Task 260704-kjg | Complete |
| TEST-03 | Quick Task 260704-kjg | Complete |
| TEST-04 | Quick Task 260704-kjg | Complete |

**Coverage:**
- v1 requirements: 19 total
- Mapped to phases: 19
- Unmapped: 0

---
*Requirements defined: 2026-07-04*
*Last updated: 2026-07-04 after initialization*
