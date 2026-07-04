# Warp Account Monitor → Telegram Alert

## Цель

Раз в день проверять статус Cloudflare WARP через:

```bash
warp-cli registration show
```

Нужно найти поле:

```text
Account type:
```

Логика:

- если `Account type: Unlimited` — ничего не делать;
- если `Account type: Free` — отправить сообщение в Telegram-бота:

```text
Warp changed to Free
```

## Короткий вывод по архитектуре

Рекомендуемый путь: **host-level systemd timer + bash-скрипт + Telegram Bot API**.

Не надо встраиваться в контейнер Marzban и не надо патчить его бота. Telegram-уведомление можно отправлять напрямую через Bot API тем же токеном, который уже использует Marzban.

Итоговая схема:

```text
systemd timer / cron
        ↓
/opt/warp-monitor/check-warp-account.sh
        ↓
warp-cli registration show
        ↓
parse "Account type:"
        ↓
state file: /var/lib/warp-monitor/last_account_type
        ↓
Telegram Bot API sendMessage
```

---

## Варианты реализации

### Вариант A — systemd timer

**Рекомендуется.**

Плюсы:

- нормально для Linux-сервера;
- видно логи через `journalctl`;
- можно задать ежедневный запуск;
- можно добавить `RandomizedDelaySec`, чтобы не долбить всё ровно в одну секунду;
- проще контролировать права и окружение.

Минусы:

- чуть больше файлов, чем cron.

Использовать этот вариант по умолчанию.

---

### Вариант B — cron

Подходит, если хочется совсем просто.

Плюсы:

- быстро;
- минимум сущностей.

Минусы:

- хуже диагностика;
- нужно отдельно думать о логах;
- хуже управляемость, чем systemd.

Пример:

```cron
15 9 * * * /opt/warp-monitor/check-warp-account.sh >> /var/log/warp-monitor.log 2>&1
```

---

### Вариант C — отдельный Docker sidecar

Не рекомендуется как первый вариант.

Причина: `warp-cli` обычно общается с host-level WARP service. В контейнере это может потребовать проброса сокетов, D-Bus, host network или других хрупких завязок.

Использовать только если есть жёсткое требование держать весь monitoring в Docker.

---

### Вариант D — патчить Marzban-контейнер

Не рекомендуется.

Причины:

- изменения потеряются при обновлении образа;
- Marzban-бот не нужен для этой задачи;
- Telegram Bot API уже решает доставку сообщений;
- смешивание мониторинга WARP и Marzban усложнит сопровождение.

---

## Требования

### Функциональные

1. Скрипт должен запускать:

   ```bash
   warp-cli registration show
   ```

2. Скрипт должен извлекать значение из строки:

   ```text
   Account type: Unlimited
   ```

   или:

   ```text
   Account type: Free
   ```

3. Если значение `Unlimited`, скрипт завершает работу без Telegram-уведомления.

4. Если значение `Free`, скрипт отправляет Telegram-сообщение:

   ```text
   Warp changed to Free
   ```

5. Нужно избежать Telegram-спама.

   По умолчанию лучше отправлять уведомление **только при переходе**:

   ```text
   Unlimited → Free
   ```

   Но оставить режим `always`, если нужно отправлять сообщение каждый день, пока аккаунт `Free`.

6. При ошибке выполнения `warp-cli` можно отправлять отдельное alert-сообщение, если включён флаг `ALERT_ON_ERROR=true`.

---

### Нефункциональные

1. Токен Telegram-бота нельзя хранить внутри скрипта.
2. Конфиг должен лежать отдельно, например:

   ```text
   /etc/warp-monitor.env
   ```

3. Файл с токеном должен иметь права:

   ```bash
   chmod 600 /etc/warp-monitor.env
   ```

4. Скрипт должен логировать результат в stdout/stderr, чтобы systemd мог забрать логи в journald.
5. Скрипт должен иметь dry-run режим для тестов.
6. Скрипт должен корректно обрабатывать неизвестный `Account type`.

---

## Предлагаемая структура файлов

```text
warp-monitor/
├── README.md
├── install.sh
├── uninstall.sh
├── scripts/
│   └── check-warp-account.sh
├── systemd/
│   ├── warp-monitor.service
│   └── warp-monitor.timer
├── env/
│   └── warp-monitor.env.example
└── tests/
    ├── sample-unlimited.txt
    ├── sample-free.txt
    └── test-parse.sh
```

---

## Конфигурация

Файл:

```text
/etc/warp-monitor.env
```

Пример:

```bash
# Telegram
TELEGRAM_BOT_TOKEN="123456:ABCDEF..."
TELEGRAM_CHAT_ID="123456789"

# Alert mode:
# - on_change: send only when previous state was not Free and current state is Free
# - always: send every run while Account type is Free
ALERT_MODE="on_change"

# Send alert if warp-cli fails or Account type cannot be parsed
ALERT_ON_ERROR="true"

# Dry-run mode:
# - false: really send Telegram messages
# - true: only print what would be sent
DRY_RUN="false"

# State
STATE_DIR="/var/lib/warp-monitor"
STATE_FILE="/var/lib/warp-monitor/last_account_type"

# Optional custom command for tests
WARP_CLI_CMD="warp-cli registration show"
```

---

## Bash-скрипт

Файл:

```text
scripts/check-warp-account.sh
```

Содержимое:

```bash
#!/usr/bin/env bash
set -euo pipefail

CONFIG_FILE="${CONFIG_FILE:-/etc/warp-monitor.env}"

if [[ -f "$CONFIG_FILE" ]]; then
  # shellcheck disable=SC1090
  source "$CONFIG_FILE"
fi

TELEGRAM_BOT_TOKEN="${TELEGRAM_BOT_TOKEN:-}"
TELEGRAM_CHAT_ID="${TELEGRAM_CHAT_ID:-}"
ALERT_MODE="${ALERT_MODE:-on_change}"
ALERT_ON_ERROR="${ALERT_ON_ERROR:-true}"
DRY_RUN="${DRY_RUN:-false}"
STATE_DIR="${STATE_DIR:-/var/lib/warp-monitor}"
STATE_FILE="${STATE_FILE:-$STATE_DIR/last_account_type}"
WARP_CLI_CMD="${WARP_CLI_CMD:-warp-cli registration show}"

log() {
  printf '[%s] %s\n' "$(date -Is)" "$*" >&2
}

send_telegram() {
  local text="$1"

  if [[ "$DRY_RUN" == "true" ]]; then
    log "DRY_RUN=true, would send Telegram message: $text"
    return 0
  fi

  if [[ -z "$TELEGRAM_BOT_TOKEN" || -z "$TELEGRAM_CHAT_ID" ]]; then
    log "Telegram config is missing: TELEGRAM_BOT_TOKEN or TELEGRAM_CHAT_ID"
    return 1
  fi

  curl -fsS \
    -X POST "https://api.telegram.org/bot${TELEGRAM_BOT_TOKEN}/sendMessage" \
    -d chat_id="${TELEGRAM_CHAT_ID}" \
    --data-urlencode text="${text}" \
    >/dev/null
}

parse_account_type() {
  awk -F ':' '
    /^Account type:/ {
      value=$2
      gsub(/^[ \t\r\n]+|[ \t\r\n]+$/, "", value)
      print value
      exit
    }
  '
}

main() {
  mkdir -p "$STATE_DIR"

  local output
  local account_type
  local previous_type=""

  log "Running WARP account check"

  if ! output="$(eval "$WARP_CLI_CMD" 2>&1)"; then
    log "warp-cli failed: $output"

    if [[ "$ALERT_ON_ERROR" == "true" ]]; then
      send_telegram "WARP account check failed: warp-cli command error"
    fi

    exit 2
  fi

  account_type="$(printf '%s\n' "$output" | parse_account_type || true)"

  if [[ -z "$account_type" ]]; then
    log "Could not parse Account type from warp-cli output"

    if [[ "$ALERT_ON_ERROR" == "true" ]]; then
      send_telegram "WARP account check failed: Account type not found"
    fi

    exit 3
  fi

  if [[ -f "$STATE_FILE" ]]; then
    previous_type="$(cat "$STATE_FILE" || true)"
  fi

  log "Current Account type: $account_type"
  log "Previous Account type: ${previous_type:-unknown}"

  case "$account_type" in
    Unlimited)
      log "Account type is Unlimited, no alert needed"
      printf '%s\n' "$account_type" > "$STATE_FILE"
      exit 0
      ;;

    Free)
      if [[ "$ALERT_MODE" == "always" ]]; then
        send_telegram "Warp changed to Free"
      elif [[ "$ALERT_MODE" == "on_change" ]]; then
        if [[ "$previous_type" != "Free" ]]; then
          send_telegram "Warp changed to Free"
        else
          log "Account is still Free, alert already sent before"
        fi
      else
        log "Unknown ALERT_MODE: $ALERT_MODE"
        exit 4
      fi

      printf '%s\n' "$account_type" > "$STATE_FILE"
      exit 1
      ;;

    *)
      log "Unknown Account type: $account_type"

      if [[ "$ALERT_ON_ERROR" == "true" ]]; then
        send_telegram "WARP account check warning: unknown Account type: $account_type"
      fi

      printf '%s\n' "$account_type" > "$STATE_FILE"
      exit 5
      ;;
  esac
}

main "$@"
```

---

## systemd service

Файл:

```text
systemd/warp-monitor.service
```

Содержимое:

```ini
[Unit]
Description=Check Cloudflare WARP account type and alert to Telegram
Wants=network-online.target
After=network-online.target

[Service]
Type=oneshot
EnvironmentFile=/etc/warp-monitor.env
ExecStart=/opt/warp-monitor/check-warp-account.sh

# Hardening
NoNewPrivileges=true
PrivateTmp=true
ProtectSystem=full
ProtectHome=true
ReadWritePaths=/var/lib/warp-monitor
```

---

## systemd timer

Файл:

```text
systemd/warp-monitor.timer
```

Содержимое:

```ini
[Unit]
Description=Daily Cloudflare WARP account type check

[Timer]
OnCalendar=*-*-* 09:15:00
RandomizedDelaySec=15m
Persistent=true
Unit=warp-monitor.service

[Install]
WantedBy=timers.target
```

---

## install.sh

Файл:

```text
install.sh
```

Содержимое:

```bash
#!/usr/bin/env bash
set -euo pipefail

install -d /opt/warp-monitor
install -d /var/lib/warp-monitor

install -m 0755 scripts/check-warp-account.sh /opt/warp-monitor/check-warp-account.sh
install -m 0644 systemd/warp-monitor.service /etc/systemd/system/warp-monitor.service
install -m 0644 systemd/warp-monitor.timer /etc/systemd/system/warp-monitor.timer

if [[ ! -f /etc/warp-monitor.env ]]; then
  install -m 0600 env/warp-monitor.env.example /etc/warp-monitor.env
  echo "Created /etc/warp-monitor.env"
  echo "Edit it and set TELEGRAM_BOT_TOKEN and TELEGRAM_CHAT_ID"
fi

systemctl daemon-reload
systemctl enable warp-monitor.timer
systemctl start warp-monitor.timer

echo "Installed warp-monitor"
echo "Check timer: systemctl status warp-monitor.timer"
echo "Run manually: systemctl start warp-monitor.service"
echo "Logs: journalctl -u warp-monitor.service -n 100 --no-pager"
```

---

## uninstall.sh

Файл:

```text
uninstall.sh
```

Содержимое:

```bash
#!/usr/bin/env bash
set -euo pipefail

systemctl disable --now warp-monitor.timer || true
rm -f /etc/systemd/system/warp-monitor.service
rm -f /etc/systemd/system/warp-monitor.timer
systemctl daemon-reload

echo "Removed systemd unit and timer"
echo "Left these files untouched:"
echo "  /etc/warp-monitor.env"
echo "  /var/lib/warp-monitor"
echo "  /opt/warp-monitor"
```

---

## Проверка вручную

### 1. Проверить реальный вывод WARP

```bash
warp-cli registration show
```

Ожидается строка вида:

```text
Account type: Unlimited
```

или:

```text
Account type: Free
```

---

### 2. Проверить парсинг

```bash
warp-cli registration show \
  | awk -F ':' '/^Account type:/ {gsub(/^[ \t]+|[ \t]+$/, "", $2); print $2}'
```

---

### 3. Проверить dry-run

```bash
sudo DRY_RUN=true /opt/warp-monitor/check-warp-account.sh
```

---

### 4. Проверить systemd unit

```bash
sudo systemctl start warp-monitor.service
sudo journalctl -u warp-monitor.service -n 100 --no-pager
```

---

### 5. Проверить timer

```bash
systemctl list-timers | grep warp-monitor
systemctl status warp-monitor.timer
```

---

## Тестовые sample-файлы

Файл:

```text
tests/sample-unlimited.txt
```

```text
Registration missing: false
Account type: Unlimited
Device name: server
```

Файл:

```text
tests/sample-free.txt
```

```text
Registration missing: false
Account type: Free
Device name: server
```

---

## Мини-тест парсинга

Файл:

```text
tests/test-parse.sh
```

```bash
#!/usr/bin/env bash
set -euo pipefail

parse_account_type() {
  awk -F ':' '
    /^Account type:/ {
      value=$2
      gsub(/^[ \t\r\n]+|[ \t\r\n]+$/, "", value)
      print value
      exit
    }
  '
}

actual_unlimited="$(parse_account_type < tests/sample-unlimited.txt)"
actual_free="$(parse_account_type < tests/sample-free.txt)"

[[ "$actual_unlimited" == "Unlimited" ]]
[[ "$actual_free" == "Free" ]]

echo "OK"
```

---

## Что попросить Codex сделать

### Задача 1. Создать структуру проекта

Создать файлы:

```text
README.md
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

---

### Задача 2. Реализовать bash-скрипт проверки

Скрипт должен:

1. Загружать конфиг из `/etc/warp-monitor.env`.
2. Запускать `warp-cli registration show`.
3. Парсить `Account type`.
4. Поддерживать значения:
   - `Unlimited`
   - `Free`
   - unknown value
   - missing value
5. Отправлять Telegram-сообщение через Bot API.
6. Поддерживать `DRY_RUN=true`.
7. Поддерживать `ALERT_MODE=on_change|always`.
8. Хранить последний статус в `/var/lib/warp-monitor/last_account_type`.
9. Писать диагностические сообщения в stderr.

---

### Задача 3. Реализовать systemd timer

Сделать unit и timer:

- service запускает `/opt/warp-monitor/check-warp-account.sh`;
- timer запускает service раз в день;
- добавить `RandomizedDelaySec=15m`;
- добавить `Persistent=true`.

---

### Задача 4. Реализовать install/uninstall

`install.sh` должен:

1. Копировать скрипт в `/opt/warp-monitor/`.
2. Создавать `/var/lib/warp-monitor/`.
3. Копировать systemd-файлы.
4. Создавать `/etc/warp-monitor.env` из example, если файла ещё нет.
5. Делать `systemctl daemon-reload`.
6. Включать и запускать timer.

`uninstall.sh` должен:

1. Останавливать timer.
2. Отключать timer.
3. Удалять unit/timer.
4. Делать `systemctl daemon-reload`.
5. Не удалять конфиг и state по умолчанию.

---

### Задача 5. Добавить тесты

Минимум:

1. Тест парсинга `Unlimited`.
2. Тест парсинга `Free`.
3. Тест поведения `DRY_RUN=true`.
4. Тест `ALERT_MODE=on_change`, чтобы повторный `Free` не отправлял сообщение второй раз.

---

## Критерии готовности

Готово, если:

1. `sudo ./install.sh` устанавливает мониторинг.
2. `/etc/warp-monitor.env` содержит Telegram token/chat id.
3. `sudo systemctl start warp-monitor.service` выполняет проверку.
4. `journalctl -u warp-monitor.service` показывает текущий `Account type`.
5. При `Unlimited` Telegram-сообщение не отправляется.
6. При `Free` Telegram-сообщение отправляется.
7. При повторном `Free` в режиме `ALERT_MODE=on_change` сообщение не дублируется.
8. Timer виден в:

   ```bash
   systemctl list-timers | grep warp-monitor
   ```

---

## Команды после установки

```bash
sudo ./install.sh
sudo nano /etc/warp-monitor.env
sudo systemctl start warp-monitor.service
sudo journalctl -u warp-monitor.service -n 100 --no-pager
systemctl list-timers | grep warp-monitor
```

---

## Важные замечания

1. Скрипт должен запускаться на той машине, где реально работает `warp-cli`.
2. Если `warp-cli` требует root или конкретного пользователя, это нужно учесть в `systemd/warp-monitor.service`.
3. Если Telegram недоступен из-за сетевых правил, `curl` упадёт. Это должно быть видно в journald.
4. Не надо класть Telegram token в git.
5. Не надо модифицировать контейнер Marzban.
6. Не надо запускать второй polling-бот с тем же Telegram token. Для отправки сообщений достаточно `sendMessage`.
