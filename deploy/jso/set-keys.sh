#!/usr/bin/env bash
# Puts the SMS (AutoCall or Mobizon) and Yandex Delivery keys and the Robokassa shop passwords into /opt/jantok/.env, restarts the
# API and checks both keys. Run on the server as root. Safe to run again:
# Enter keeps the current value. "set-keys.sh sms" asks about SMS only.
set -euo pipefail

ONLY="${1:-}"
[[ -z $ONLY || $ONLY == sms ]] || { echo "Запуск: set-keys.sh или set-keys.sh sms"; exit 1; }
APP_DIR="${APP_DIR:-/opt/jantok}"
cd "$APP_DIR"
COMPOSE=(docker compose -f compose.yaml -f deploy/jso/compose.jso.yaml)
[[ -f .env ]] || { echo "Сначала запустите deploy/jso/install.sh"; exit 1; }

current() { sed -n "s/^$1=//p" .env | tail -1 | sed "s/^'\(.*\)'$/\1/"; }
declare -A NEW

# ask NAME "question" [secret]
ask() {
  local name="$1" question="$2" secret="${3:-}" old value shown
  old="$(current "$name")"
  shown="$old"
  [[ -n $secret && -n $old ]] && shown="уже введён"
  while true; do
    if [[ -n $secret ]]; then
      read -rsp "$question${shown:+ [$shown]}: " value </dev/tty; echo
    else
      read -rp "$question${shown:+ [$shown]}: " value </dev/tty
    fi
    # Keys are pasted, often with a stray space or line break.
    [[ -n $secret ]] && value="${value//[[:space:]]/}"
    [[ -n $secret && -n $value ]] && echo "Принято, символов: ${#value}"
    value="${value:-$old}"
    if [[ -n $secret && -z $value ]]; then
      echo "Пустое значение. Вставьте ключ и нажмите Enter, на экране он не появится."
      continue
    fi
    [[ $value != *"'"* ]] && break
    echo "Апостроф использовать нельзя."
  done
  NEW[$name]="$value"
}

yes_no() {
  local answer
  read -rp "$1 [y/n]: " answer </dev/tty
  [[ $answer =~ ^([yY]|[дД]) ]]
}

phone_ok() { [[ $1 =~ ^\+7[0-9]{10}$ ]]; }

sms_service=""
if [[ $ONLY == sms ]] || yes_no "Настроить СМС?"; then
  while [[ $sms_service != [12] ]]; do
    read -rp "Через какой сервис слать коды? 1: AutoCall, 2: Mobizon: " sms_service </dev/tty
  done
fi
if [[ $sms_service == 1 ]]; then
  echo "Ключ лежит в кабинете autocall.kz, раздел API. Перед этим пополните там баланс."
  ask AUTOCALL_API_KEY "Ключ API AutoCall (ввод не виден)" secret
  NEW[OTP_PROVIDER_MODE]=autocall
elif [[ $sms_service == 2 ]]; then
  echo "Ключ лежит в кабинете mobizon.kz: Настройки API, включите доступ к API и скопируйте ключ."
  ask MOBIZON_API_KEY "Ключ API Mobizon (ввод не виден)" secret
  if yes_no "Отправитель JanTok уже одобрен модерацией Mobizon?"; then
    NEW[MOBIZON_SENDER]=JanTok
  else
    NEW[MOBIZON_SENDER]=""
  fi
  NEW[OTP_PROVIDER_MODE]=mobizon
fi

if [[ -z $ONLY ]] && yes_no "Настроить Яндекс Доставку?"; then
  ask YANDEX_DELIVERY_API_TOKEN "Токен Яндекс Доставки (ввод не виден)" secret
  ask DELIVERY_PICKUP_ADDRESS "Адрес кухни, например Астана, улица Кенесары, 40"
  echo "Точка кухни: в Яндекс Картах нажмите на дом, первая цифра широта (около 51), вторая долгота (около 71)."
  ask DELIVERY_PICKUP_LATITUDE "Широта"
  ask DELIVERY_PICKUP_LONGITUDE "Долгота"
  ask YANDEX_DELIVERY_SOURCE_NAME "Имя сотрудника кухни для курьера"
  while true; do
    ask YANDEX_DELIVERY_SOURCE_PHONE "Телефон кухни, вида +77011234567"
    phone_ok "${NEW[YANDEX_DELIVERY_SOURCE_PHONE]}" && break
    echo "Нужен номер вида +77011234567."
  done
  ask YANDEX_DELIVERY_SOURCE_EMAIL "Email кухни"
  NEW[DELIVERY_PROVIDER_MODE]=yandex
fi

if [[ -z $ONLY ]] && yes_no "Настроить оплату через Робокассу?"; then
  SITE_URL="$(current PUBLIC_BASE_URL)"
  SITE_URL="${SITE_URL:-https://jantok.kz}"
  echo "В кабинете Робокассы: Технические настройки магазина. Укажите там:"
  echo "  Result URL:  $SITE_URL/api/v1/payments/webhooks/robokassa   метод POST"
  echo "  Success URL: $SITE_URL/app/   метод GET"
  echo "  Fail URL:    $SITE_URL/app/   метод GET"
  echo "  Алгоритм расчёта хеша: MD5"
  ask ROBOKASSA_MERCHANT_LOGIN "Идентификатор магазина"
  if yes_no "Это тестовые пароли (проверка без денег)?"; then
    NEW[ROBOKASSA_TEST_MODE]=true
    echo "Внимание: в тестовом режиме подписка включается без настоящей оплаты."
  else
    NEW[ROBOKASSA_TEST_MODE]=false
  fi
  ask ROBOKASSA_PASSWORD_1 "Пароль №1 (ввод не виден)" secret
  ask ROBOKASSA_PASSWORD_2 "Пароль №2 (ввод не виден)" secret
  NEW[ROBOKASSA_HASH_ALGORITHM]=md5
  NEW[PAYMENT_PROVIDER_MODE]=robokassa
fi

((${#NEW[@]})) || { echo "Ничего не изменено."; exit 0; }

umask 077
cp .env .env.before-keys
for name in "${!NEW[@]}"; do
  grep -v "^$name=" .env > .env.new || true
  # Single quotes: Docker Compose must not expand "$" or cut at "#".
  printf "%s='%s'\n" "$name" "${NEW[$name]}" >> .env.new
  mv .env.new .env
done

echo "Перезапускаю сервер..."
"${COMPOSE[@]}" up -d backend worker || true
started=""
for _ in $(seq 1 40); do
  if curl -fsS http://127.0.0.1:8080/api/v1/health/live >/dev/null 2>&1; then started=1; break; fi
  sleep 3
done
if [[ -z $started ]]; then
  echo "Сервер не запустился с новыми значениями. Причина:"
  "${COMPOSE[@]}" logs --tail 200 backend 2>&1 | grep -E 'Error:' | tail -3 || true
  mv .env.before-keys .env
  "${COMPOSE[@]}" up -d backend worker
  echo "Прежние настройки возвращены. Запустите скрипт ещё раз."
  exit 1
fi
rm -f .env.before-keys

check() { "${COMPOSE[@]}" exec -T backend node dist/check-integrations.js "$@" </dev/null || true; }
if [[ -n ${NEW[OTP_PROVIDER_MODE]:-} ]] && yes_no "Отправить тестовую СМС?"; then
  while true; do
    read -rp "На какой номер, вида +77011234567: " TEST_PHONE </dev/tty
    phone_ok "$TEST_PHONE" && break
    echo "Нужен номер вида +77011234567."
  done
  check sms "$TEST_PHONE"
  echo "Если СМС не пришла за минуту, причину покажет: python3 $APP_DIR/deploy/jso/check-sms.py"
fi
if [[ -n ${NEW[DELIVERY_PROVIDER_MODE]:-} ]]; then
  echo "Считаю цену от кухни до Байтерека (бесплатно, курьер не вызывается):"
  check price
fi
echo "Готово."
