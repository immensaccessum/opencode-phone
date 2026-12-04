#!/data/data/com.termux/files/usr/bin/bash
# OpenCode на этом же телефоне.
# Termux запускает агента, приложение OpenCode только показывает сессию.
# Сервер слушает 127.0.0.1. Приложение не принимает localhost, поэтому пара идёт через туннель OpenTunnel.
#
# Первый запуск ставит OpenCode и создаёт пару. Если туннель уже сохранён, повторный запуск только поднимает сервер.
#
#   pkg update -y && pkg install -y curl ca-certificates && curl -fsSL https://raw.githubusercontent.com/immensaccessum/opencode-phone/main/termux-opencode.sh | bash

set -euo pipefail

SELF_URL="https://raw.githubusercontent.com/immensaccessum/opencode-phone/main/termux-opencode.sh"

OPENCODE_APT_KEY_URL="https://bd-loser.github.io/opencode-bionic/opencode-bionic.gpg"
OPENCODE_APT_SOURCE="deb [arch=aarch64] https://bd-loser.github.io/opencode-bionic stable main"
APP_PACKAGE="ai.opencode.mobilecode"
APP_ACTIVITY="ai.opencode.app.MainActivity"

say() { printf '%s\n' "$*" >&2; }
die() { printf 'Ошибка: %s\n' "$*" >&2; exit 1; }

urlencode() {
  local text="$1" i char hex
  for ((i = 0; i < ${#text}; i++)); do
    char=${text:i:1}
    case "$char" in
      [a-zA-Z0-9.~_-]) printf '%s' "$char" ;;
      *) printf -v hex '%%%02X' "'$char"; printf '%s' "$hex" ;;
    esac
  done
}

install_command() {
  local dest="$PREFIX/bin/opencode-phone" src=""
  mkdir -p "$PREFIX/bin"
  if [ -n "${BASH_SOURCE[0]:-}" ] && [ -f "${BASH_SOURCE[0]}" ]; then
    src="$(realpath "${BASH_SOURCE[0]}")"
    if [ "$src" = "$(realpath "$dest" 2>/dev/null || printf '%s' "$dest")" ]; then
      return
    fi
    cp "$src" "$dest"
  else
    curl -fsSL "$SELF_URL" -o "$dest"
  fi
  chmod +x "$dest"
}

require_termux() {
  case "${PREFIX:-}" in
    */com.termux/*) ;;
    *) die "запускай это внутри Termux, не в обычном Linux" ;;
  esac
  case "$(uname -m)" in
    aarch64|arm64) ;;
    *) die "нужен arm64. Сейчас: $(uname -m)" ;;
  esac
  local context=""
  context="$(tr -d '\0' < /proc/self/attr/current 2>/dev/null || true)"
  case "$context" in
    *runas_app*)
      die "это отладочный run-as. Запусти скрипт в окне Termux, иначе Android закроет общую память."
      ;;
  esac
  export TMPDIR="${TMPDIR:-$PREFIX/tmp}"
  mkdir -p "$TMPDIR"
}

install_opencode() {
  if command -v opencode >/dev/null 2>&1 && opencode --version >/dev/null 2>&1; then
    say "OpenCode уже стоит: $(opencode --version 2>/dev/null | head -n 1)"
    return
  fi
  say "Ставлю OpenCode для Termux (сборка bd-loser/opencode-bionic, официального Android-бинарника нет)."
  export DEBIAN_FRONTEND=noninteractive
  pkg update -y
  pkg install -y curl ca-certificates
  mkdir -p "$PREFIX/etc/apt/trusted.gpg.d" "$PREFIX/etc/apt/sources.list.d"
  curl -fsSL "$OPENCODE_APT_KEY_URL" -o "$PREFIX/etc/apt/trusted.gpg.d/opencode-bionic.gpg"
  printf '%s\n' "$OPENCODE_APT_SOURCE" > "$PREFIX/etc/apt/sources.list.d/opencode-bionic.list"
  pkg update -y
  pkg install -y opencode
  command -v opencode >/dev/null 2>&1 || die "пакет opencode не поставился"
  opencode --version >/dev/null 2>&1 || die "opencode поставился, но не запускается"
}

storage_ready() {
  [ -d "$HOME/storage/shared" ] && [ -r "$HOME/storage/shared" ]
}

allow_shared_storage() {
  local shared="$HOME/storage/shared" i
  if storage_ready; then
    mkdir -p "$shared/OpenCode"
    say "Общая память уже доступна: $shared/OpenCode"
    return
  fi
  command -v termux-setup-storage >/dev/null 2>&1 || pkg install -y termux-tools
  # Старые симлинки без живого разрешения. Каталог содержит только ссылки, не сами файлы.
  if [ -d "$HOME/storage" ]; then
    rm -rf "$HOME/storage"
  fi
  say "Сейчас Android спросит доступ к файлам. Нажми «Разрешить» и не уходи из этого окна."
  termux-setup-storage || true
  for i in $(seq 1 45); do
    storage_ready && break
    sleep 1
  done
  if storage_ready; then
    mkdir -p "$shared/OpenCode"
    say "Папка для работы: $shared/OpenCode (это общая память телефона)."
  else
    say "Доступ к общей памяти не выдан. Агент сможет работать только в домашней папке Termux: $HOME"
  fi
}

hold_wake_lock() {
  if command -v termux-wake-lock >/dev/null 2>&1; then
    termux-wake-lock || true
    say "Wake lock включён, чтобы Android не заморозил Termux, пока открыто приложение."
  fi
}

app_installed() {
  command -v pm >/dev/null 2>&1 && pm path "$APP_PACKAGE" >/dev/null 2>&1
}

open_play_store() {
  say "Приложения OpenCode на телефоне нет. Открываю страницу установки."
  say "Поставь его из Play, вернись в Termux и запусти эту команду ещё раз."
  if command -v am >/dev/null 2>&1; then
    am start -a android.intent.action.VIEW -d "market://details?id=${APP_PACKAGE}" >/dev/null 2>&1 \
      || am start -a android.intent.action.VIEW -d "https://play.google.com/store/apps/details?id=${APP_PACKAGE}" >/dev/null 2>&1 \
      || true
  fi
}

ensure_loopback_service() {
  local current
  current="$(opencode service get 2>/dev/null || true)"
  if printf '%s' "$current" | grep -q '0.0.0.0'; then
    say "Сервер слушал все интерфейсы. Переключаю на 127.0.0.1, чтобы он был виден только этому телефону."
    opencode service set hostname 127.0.0.1 >&2
  fi
  opencode service start >&2
  local i url
  url=""
  for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do
    url="$(opencode service status 2>/dev/null | grep -oE 'https?://[^[:space:]]+' | head -n 1 || true)"
    [ -n "$url" ] && break
    sleep 1
  done
  [ -n "$url" ] || die "сервер не поднялся. Посмотри: opencode service status"
  printf '%s\n' "$url"
}

pair_and_open() {
  local pair_out link code origin deeplink
  say "Приложение не подключается к localhost: для него это всегда «чужой компьютер»."
  say "Открываю туннель OpenTunnel на этот же Termux. Адрес случайный, без пароля сервера в него не войти, порт в локальной сети не открывается."
  say "Жду адрес. Иногда это занимает около минуты."
  if ! pair_out="$(opencode pair --remote --yes 2>&1)"; then
    die "не удалось открыть туннель. Вывод: ${pair_out}"
  fi
  link="$(printf '%s\n' "$pair_out" | grep -oE 'https://[^[:space:]]+/auth/connect/[^[:space:]]+' | head -n 1 || true)"
  [ -n "$link" ] || die "opencode pair не напечатал туннельную ссылку. Вывод был: ${pair_out}"
  code="${link##*/auth/connect/}"
  code="${code%%[$'\r\n']*}"
  origin="${link%%/auth/connect/*}"
  deeplink="opencode-ios://pair?code=${code}&url=$(urlencode "$origin")"

  say "Открываю приложение OpenCode."
  # SINGLE_TOP, иначе уже открытое приложение выходит на экран и выбрасывает новую ссылку.
  if am start -f 0x20000000 -a android.intent.action.VIEW -d "$deeplink" -n "${APP_PACKAGE}/${APP_ACTIVITY}" >/dev/null 2>&1 \
    || am start -f 0x20000000 -a android.intent.action.VIEW -d "$deeplink" "$APP_PACKAGE" >/dev/null 2>&1; then
    say "Нажми «Создать пару» один раз. Повтор сожжёт код, и вторая попытка покажет, что он просрочен."
    say "Если этого окна нет, вставь ссылку ниже один раз. Она живёт 5 минут:"
  else
    say "Само открыть приложение не получилось. Вставь ссылку в нём один раз:"
  fi
  say "$link"
  if command -v termux-clipboard-set >/dev/null 2>&1; then
    printf '%s' "$link" | termux-clipboard-set && say "Ссылка ещё и в буфере обмена."
  fi
}

main() {
  require_termux
  install_command
  install_opencode
  allow_shared_storage
  hold_wake_lock
  if ! app_installed; then
    open_play_store
    exit 0
  fi
  local current=""
  current="$(opencode service get 2>/dev/null || true)"
  if printf '%s' "$current" | grep -q '"route"'; then
    ensure_loopback_service >/dev/null
    am start -n "${APP_PACKAGE}/${APP_ACTIVITY}" >/dev/null 2>&1 || true
    say "Сервер снова запущен, пара в приложении уже есть. Новую создавать не нужно."
    return
  fi
  ensure_loopback_service >/dev/null
  pair_and_open
  say "Дальше пиши в приложении. Команды выполняются в Termux, то есть в сети этого телефона."
  say "После перезагрузки телефона открой Termux и снова запусти opencode-phone."
}

main "$@"
