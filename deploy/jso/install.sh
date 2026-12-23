#!/usr/bin/env bash
# Installs or updates the Jantok demo on a fresh Ubuntu 24.04 server.
#   jso.kz        landing page with "install app" + web app at /app/ + API
#   admin.jso.kz  staff admin
# Run as root:  curl -fsSL https://raw.githubusercontent.com/<owner>/jantok/<branch>/deploy/jso/install.sh | bash
# Safe to run again: it pulls new code, keeps .env, data and certificates.
set -euo pipefail

REPO="${REPO:-https://github.com/jetelsatuortalygy-maker/jantok.git}"
BRANCH="${BRANCH:-product-family-ux}"
WEB_BRANCH="${WEB_BRANCH:-web-build}"
DOMAIN="${DOMAIN:-jso.kz}"
ADMIN_DOMAIN="${ADMIN_DOMAIN:-admin.$DOMAIN}"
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
rsync -a --delete --exclude .git /opt/jantok-web/ "$WEB_DIR/"
# Landing and legal pages come from the code branch, so text and seller details
# are updated without rebuilding the Flutter app.
cp -r "$APP_DIR/deploy/jso/site/." "$WEB_DIR/"
python3 "$APP_DIR/deploy/jso/render-legal.py" "$WEB_DIR"

cd "$APP_DIR"
if [[ ! -f .env ]]; then
  log "Generating .env with new secrets"
  rnd() { openssl rand -hex "${1:-32}"; }
  PG_PASSWORD=$(rnd 24)
  cp .env.example .env
  export DOMAIN ADMIN_DOMAIN PG_PASSWORD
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
  'CORS_ORIGINS': f"https://{e['DOMAIN']},https://{e['ADMIN_DOMAIN']}",
  'NEXT_PUBLIC_API_BASE_URL': f"https://{e['DOMAIN']}/api/v1",
  'PUBLIC_BASE_URL': f"https://{e['DOMAIN']}",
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
SERVER_IP=$(curl -fsS https://api.ipify.org 2>/dev/null || hostname -I | awk '{print $1}')
SITE_NAMES="$DOMAIN"
if [[ "$(dig +short "www.$DOMAIN" A | tail -1)" == "$SERVER_IP" ]]; then SITE_NAMES="$DOMAIN www.$DOMAIN"; fi
sed -e "s/__SITE_NAMES__/$SITE_NAMES/" -e "s/__ADMIN_NAME__/$ADMIN_DOMAIN/" \
  deploy/jso/nginx.conf.template > /etc/nginx/sites-available/jantok
# certbot below re-adds HTTPS to the regenerated file.
ln -sf /etc/nginx/sites-available/jantok /etc/nginx/sites-enabled/jantok
rm -f /etc/nginx/sites-enabled/default
nginx -t && systemctl reload nginx

log "HTTPS certificates"
DOMAINS=()
for name in $SITE_NAMES $ADMIN_DOMAIN; do
  if [[ "$(dig +short "$name" A | tail -1)" == "$SERVER_IP" ]]; then
    DOMAINS+=(-d "$name")
  else
    echo "!! DNS for $name does not point to $SERVER_IP yet; skipping it"
  fi
done
if ((${#DOMAINS[@]})); then
  certbot --nginx "${DOMAINS[@]}" --non-interactive --agree-tos \
    --register-unsafely-without-email --redirect --expand --reinstall
fi

log "Status"
"${COMPOSE[@]}" ps --format 'table {{.Service}}\t{{.Status}}'
echo
echo "Сайт и приложение: https://$DOMAIN  (приложение: https://$DOMAIN/app/)"
echo "Админка:           https://$ADMIN_DOMAIN"
if ! grep -Eq "^OTP_PROVIDER_MODE='?mobizon" .env; then
  echo
  echo "Вход клиентов по СМС ещё не подключён. Чтобы ввести ключи Mobizon и Яндекс Доставки, запустите:"
  echo "  bash $APP_DIR/deploy/jso/set-keys.sh"
fi
if [[ -z $("${COMPOSE[@]}" exec -T backend node dist/staff-password.js admins </dev/null 2>/dev/null || true) ]]; then
  echo
  echo "Администраторы ещё не заданы. Чтобы ввести их номера и пароли, запустите:"
  echo "  bash $APP_DIR/deploy/jso/set-admins.sh"
fi
