#!/usr/bin/env bash
# Sets the phone and password of the two admin panel administrators.
# Run on the server as root. Safe to run again: it replaces the password.
set -euo pipefail

APP_DIR="${APP_DIR:-/opt/jantok}"
cd "$APP_DIR"
COMPOSE=(docker compose -f compose.yaml -f deploy/jso/compose.jso.yaml)
[[ -f .env ]] || { echo "Сначала запустите deploy/jso/install.sh"; exit 1; }

# Passwords go through stdin only, never through arguments or files.
staff() { "${COMPOSE[@]}" exec -T backend node dist/staff-password.js "$@"; }

staff admins </dev/null >/dev/null || {
  echo "Сервер не запущен или не обновлён. Сначала запустите deploy/jso/install.sh"
  exit 1
}

yes_no() {
  local answer
  read -rp "$1 [y/n]: " answer </dev/tty
  [[ $answer =~ ^([yY]|[дД]) ]]
}

PHONES=()
set_admin() {
  local name phone input password repeat
  read -rp "Имя: " name </dev/tty
  while true; do
    read -rp "Номер телефона, вида +77011234567: " input </dev/tty
    phone="$(staff phone "$input" </dev/null)" || continue
    [[ " ${PHONES[*]:-} " != *" $phone "* ]] && break
    echo "Этот номер уже введён."
  done
  echo "Пароль: от 10 символов, буквы и цифры. При вводе он не виден."
  while true; do
    IFS= read -rsp "Пароль: " password </dev/tty; echo
    printf '%s' "$password" | staff check "$phone" || continue
    IFS= read -rsp "Пароль ещё раз: " repeat </dev/tty; echo
    [[ $password == "$repeat" ]] && break
    echo "Пароли не совпали."
  done
  printf '%s' "$password" | staff admin "$phone" "$name"
  PHONES+=("$phone")
}

echo "Администратор 1"
set_admin
if yes_no "Задать второго администратора?"; then
  echo "Администратор 2"
  set_admin
fi

for phone in $(staff admins </dev/null); do
  [[ " ${PHONES[*]} " == *" $phone "* ]] && continue
  if yes_no "Доступ в админку есть ещё у $phone. Закрыть его?"; then
    staff revoke "$phone" </dev/null
  fi
done

echo "Готово. Вход: номер и пароль, без СМС."
