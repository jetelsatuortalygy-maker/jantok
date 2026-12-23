#!/usr/bin/env bash
# Installs or updates the Jantok demo on a fresh Ubuntu 24.04 server.
#   jantok.kz        landing page with "install app" + web app at /app/ + API
#   admin.jantok.kz  staff admin
#   jso.kz           the former domain, redirects to the names above
# Run as root:  curl -fsSL https://raw.githubusercontent.com/<owner>/jantok/<branch>/deploy/jso/install.sh | bash
# Safe to run again: it pulls new code, keeps .env, data and certificates.
set -euo pipefail

REPO="${REPO:-https://github.com/jetelsatuortalygy-maker/jantok.git}"
BRANCH="${BRANCH:-product-family-ux}"
WEB_BRANCH="${WEB_BRANCH:-web-build}"
DOMAIN="${DOMAIN:-jantok.kz}"
ADMIN_DOMAIN="${ADMIN_DOMAIN:-admin.$DOMAIN}"
OLD_DOMAIN="${OLD_DOMAIN:-jso.kz}"
APP_DIR=/opt/jantok
WEB_DIR=/var/www/jso
COMPOSE=(docker compose -f compose.yaml -f deploy/jso/compose.jso.yaml)

log() { printf '\n\033[1;32m==> %s\033[0m\n' "$*"; }
[[ $EUID -eq 0 ]] || { echo "Run as root"; exit 1; }
export DEBIAN_FRONTEND=noninteractive

log "System packages"
apt-get update -y
apt-get install -y ca-certificates curl git nginx certbot python3-certbot-nginx ufw rsync openssl dnsutils
if ! command -v docker >/dev/null; then
  apt-get install -y docker.io docker-compose-v2 || {
    curl -fsSL https://get.docker.com | sh
  }
fi
systemctl enable --now docker nginx

# Docker builds of the backend and admin need memory; add swap on small servers.
if ! swapon --show | grep -q . && [[ ! -f /swapfile ]]; then
  log "Adding 4G swap"
  fallocate -l 4G /swapfile && chmod 600 /swapfile && mkswap /swapfile && swapon /swapfile
  echo '/swapfile none swap sw 0 0' >> /etc/fstab
fi

log "Firewall: only SSH, HTTP, HTTPS"
ufw allow OpenSSH >/dev/null
ufw allow 'Nginx Full' >/dev/null
ufw --force enable >/dev/null

# Certificates come first: if DNS or Let's Encrypt fails, the running site is untouched.
log "Domain and HTTPS certificate: $DOMAIN"
SERVER_IP=$(curl -4 -fsS https://api.ipify.org 2>/dev/null || hostname -I | awk '{print $1}')
points_here() {
  local resolver
  # Public resolvers first: the server's own one may remember that a new record was missing.
  for resolver in @8.8.8.8 @1.1.1.1 ""; do
    # shellcheck disable=SC2086
    [[ "$(dig +short +time=3 +tries=1 $resolver "$1" A 2>/dev/null | tail -1)" == "$SERVER_IP" ]] && return 0
  done
  return 1
}
for name in "$DOMAIN" "$ADMIN_DOMAIN"; do
  points_here "$name" || {
    echo "Адрес $name не указывает на этот сервер. Добавьте A-запись $name со значением $SERVER_IP и запустите ещё раз."
    echo "На сайте ничего не изменено."
    exit 1
  }
done
SITE_NAMES="$DOMAIN"
if points_here "www.$DOMAIN"; then SITE_NAMES="$DOMAIN www.$DOMAIN"; fi
CERTBOT=(--non-interactive --agree-tos --register-unsafely-without-email)
NEW_NAMES=()
for name in $SITE_NAMES "$ADMIN_DOMAIN"; do NEW_NAMES+=(-d "$name"); done
certbot certonly --nginx --cert-name "$DOMAIN" "${NEW_NAMES[@]}" "${CERTBOT[@]}" \
  --keep-until-expiring --renew-with-new-domains </dev/null || {
  echo "Не удалось получить сертификат HTTPS для $DOMAIN. На сайте ничего не изменено."
  exit 1
}

log "Code: $BRANCH"
if [[ -d $APP_DIR/.git ]]; then
  git -C "$APP_DIR" fetch --depth 1 origin "$BRANCH"
  git -C "$APP_DIR" checkout -B "$BRANCH" FETCH_HEAD
else
  git clone --depth 1 -b "$BRANCH" "$REPO" "$APP_DIR"
fi

log "Web app and landing page: $WEB_BRANCH"
rm -rf /opt/jantok-web
git clone --depth 1 -b "$WEB_BRANCH" "$REPO" /opt/jantok-web
mkdir -p "$WEB_DIR"
# The app is compiled with a fixed address; point it at this server's domain.
grep -rlZ "https://$OLD_DOMAIN" /opt/jantok-web/app --include='*.js' |
  xargs -0 -r sed -i "s#https://${OLD_DOMAIN//./\\.}#https://$DOMAIN#g"
rsync -a --delete --exclude .git /opt/jantok-web/ "$WEB_DIR/"
# Landing and legal pages come from the code branch, so text and seller details
# are updated without rebuilding the Flutter app.
cp -r "$APP_DIR/deploy/jso/site/." "$WEB_DIR/"
SITE_DOMAIN="$DOMAIN" python3 "$APP_DIR/deploy/jso/render-legal.py" "$WEB_DIR"

cd "$APP_DIR"
if [[ ! -f .env ]]; then
  log "Generating .env with new secrets"
  rnd() { openssl rand -hex "${1:-32}"; }
  PG_PASSWORD=$(rnd 24)
  cp .env.example .env
  export PG_PASSWORD
  export JWT_A="$(rnd)" JWT_R="$(rnd)" SESS="$(rnd)" OTPH="$(rnd)" INBOX="$(rnd)" PII="$(rnd 32)" PAYW="$(rnd)" DELW="$(rnd)"
  python3 - <<'PY'
import os, re
e = os.environ
values = {
  'APP_ENV': 'local',
  'POSTGRES_PASSWORD': e['PG_PASSWORD'],
  'DATABASE_URL': f"postgresql://jantok:{e['PG_PASSWORD']}@postgres:5432/jantok?schema=public",
  'POSTGRES_HOST_PORT': '127.0.0.1:55432',
  'REDIS_HOST_PORT': '127.0.0.1:56380',
  'MINIO_API_HOST_PORT': '127.0.0.1:9000',
  'BACKEND_HOST_PORT': '127.0.0.1:8080',
  'ADMIN_HOST_PORT': '127.0.0.1:3000',
  'JWT_ACCESS_SECRET': e['JWT_A'],
  'JWT_REFRESH_SECRET': e['JWT_R'],
  'SESSION_SECRET': e['SESS'],
  'OTP_HASH_SECRET': e['OTPH'],
  'OTP_DEV_INBOX_TOKEN': e['INBOX'],
  'PII_ENCRYPTION_KEY': e['PII'],
  'PAYMENT_SIMULATOR_WEBHOOK_SECRET': e['PAYW'],
  'DELIVERY_SIMULATOR_WEBHOOK_SECRET': e['DELW'],
  'DEMO_SEED_ENABLED': 'true',
  'OTP_PROVIDER_MODE': 'unconfigured',
  'DELIVERY_PROVIDER_MODE': 'unconfigured',
  'SWAGGER_ENABLED': 'false',
}
text = open('.env').read()
for key, value in values.items():
    text, n = re.subn(rf'^{key}=.*$', lambda _: f'{key}={value}', text, flags=re.M)
    if not n:
        text += f'\n{key}={value}'
open('.env', 'w').write(text + '\n')
PY
  chmod 600 .env
fi

# The addresses follow DOMAIN on every run, so a server can move to another domain.
sed -i -e '/^CORS_ORIGINS=/d' -e '/^NEXT_PUBLIC_API_BASE_URL=/d' -e '/^PUBLIC_BASE_URL=/d' .env
cat >> .env <<ENV
CORS_ORIGINS=https://$DOMAIN,https://$ADMIN_DOMAIN
NEXT_PUBLIC_API_BASE_URL=https://$DOMAIN/api/v1
PUBLIC_BASE_URL=https://$DOMAIN
ENV

# Payments are real or absent: the simulator never runs on the public server.
sed -i 's/^PAYMENT_PROVIDER_MODE=local$/PAYMENT_PROVIDER_MODE=unconfigured/' .env
grep -q '^PAYMENT_PROVIDER_MODE=' .env || echo 'PAYMENT_PROVIDER_MODE=unconfigured' >> .env
# Test receipts are not fiscal documents; staff register the real ones.
sed -i '/^FISCALIZATION_PROVIDER_MODE=/d' .env
echo 'FISCALIZATION_PROVIDER_MODE=unconfigured' >> .env
grep -q '^PAYMENT_LINK_URL=' .env || echo 'PAYMENT_LINK_URL=' >> .env
# The WhatsApp button in the app uses the seller's number unless .env sets another one.
if ! grep -Eq '^SUPPORT_WHATSAPP_PHONE=.*[0-9]' .env; then
  WHATSAPP=$(python3 -c "import json; print(''.join(c for c in json.load(open('deploy/jso/legal/seller.json')).get('whatsapp', '') if c.isdigit()))")
  sed -i '/^SUPPORT_WHATSAPP_PHONE=/d' .env
  echo "SUPPORT_WHATSAPP_PHONE=$WHATSAPP" >> .env
fi
# Demo sign-in and the courier simulator are gone: real providers or nothing.
sed -i -e '/^DEMO_REGISTRATION_ENABLED=/d' -e '/^DEMO_STATIC_OTP_CODES=/d' \
  -e '/^DEMO_STAFF_PASSWORD=/d' -e '/^OTP_LOCAL_ALLOWED_PHONES=/d' \
  -e 's/^OTP_PROVIDER_MODE=local$/OTP_PROVIDER_MODE=unconfigured/' \
  -e 's/^DELIVERY_PROVIDER_MODE=local$/DELIVERY_PROVIDER_MODE=unconfigured/' .env
# Codes live 20 minutes: some SMS take ten minutes or more to arrive.
sed -i 's/^OTP_TTL_SECONDS=300$/OTP_TTL_SECONDS=1200/' .env
# The brand is JanTok; the old sender name would make Mobizon refuse the SMS.
sed -i -E "s/^MOBIZON_SENDER='?Zhantok'?\$/MOBIZON_SENDER=/" .env
rm -f /root/jantok-admin-login.txt

log "Building and starting containers (first run takes 5-15 minutes)"
"${COMPOSE[@]}" up -d --build

log "Waiting for the API"
for _ in $(seq 1 90); do
  curl -fsS http://127.0.0.1:8080/api/v1/health/live >/dev/null 2>&1 && break
  sleep 5
done

# The backend sees nginx through the Docker bridge gateway; trust only that hop.
GATEWAY=$(docker network inspect jantok_default -f '{{(index .IPAM.Config 0).Gateway}}' 2>/dev/null || true)
if [[ -n $GATEWAY ]] && ! grep -q "^TRUSTED_PROXY_CIDRS=$GATEWAY/32" .env; then
  sed -i '/^TRUSTED_PROXY_CIDRS=/d' .env
  echo "TRUSTED_PROXY_CIDRS=$GATEWAY/32,127.0.0.1/32,::1/128" >> .env
  "${COMPOSE[@]}" up -d backend worker
fi

log "Nginx"
# The former names redirect only while they still point here.
OLD_NAMES=()
if [[ -n $OLD_DOMAIN && $OLD_DOMAIN != "$DOMAIN" ]]; then
  for name in "$OLD_DOMAIN" "www.$OLD_DOMAIN" "admin.$OLD_DOMAIN"; do
    if points_here "$name"; then OLD_NAMES+=(-d "$name"); fi
  done
fi
CONF=/etc/nginx/sites-available/jantok
render() {
  sed -e "s/__SITE_NAMES__/$SITE_NAMES/" -e "s/__ADMIN_NAME__/$ADMIN_DOMAIN/" \
    -e "s/__DOMAIN__/$DOMAIN/g" -e "s/__OLD_DOMAIN__/$OLD_DOMAIN/g" "$1"
}
render deploy/jso/nginx.conf.template > "$CONF"
if ((${#OLD_NAMES[@]})); then render deploy/jso/nginx-old-domain.conf.template >> "$CONF"; fi
ln -sf "$CONF" /etc/nginx/sites-enabled/jantok
rm -f /etc/nginx/sites-enabled/default
nginx -t && systemctl reload nginx

log "HTTPS"
# certbot adds HTTPS to the regenerated file.
certbot install --nginx --cert-name "$DOMAIN" "${NEW_NAMES[@]}" --redirect --non-interactive </dev/null
if ((${#OLD_NAMES[@]})); then
  certbot --nginx "${OLD_NAMES[@]}" "${CERTBOT[@]}" --redirect --expand --reinstall </dev/null ||
    echo "!! Не удалось включить HTTPS для переадресации с $OLD_DOMAIN. Новый сайт работает."
else
  echo "$OLD_DOMAIN не указывает на этот сервер, переадресация с него не включена."
fi

log "Status"
"${COMPOSE[@]}" ps --format 'table {{.Service}}\t{{.Status}}'
echo
echo "Сайт и приложение: https://$DOMAIN  (приложение: https://$DOMAIN/app/)"
echo "Админка:           https://$ADMIN_DOMAIN"
if ! grep -Eq "^OTP_PROVIDER_MODE='?(mobizon|autocall)" .env; then
  echo
  echo "Вход клиентов по СМС ещё не подключён. Чтобы ввести ключи СМС и Яндекс Доставки, запустите:"
  echo "  bash $APP_DIR/deploy/jso/set-keys.sh"
fi
if [[ -z $("${COMPOSE[@]}" exec -T backend node dist/staff-password.js admins </dev/null 2>/dev/null || true) ]]; then
  echo
  echo "Администраторы ещё не заданы. Чтобы ввести их номера и пароли, запустите:"
  echo "  bash $APP_DIR/deploy/jso/set-admins.sh"
fi
