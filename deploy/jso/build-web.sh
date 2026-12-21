#!/usr/bin/env bash
# Builds the static part of jso.kz: landing page (/), Flutter web app (/app/)
# and demo food photos (/media/). Needs Flutter on PATH. Output: deploy/jso/dist
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
DOMAIN="${DOMAIN:-jso.kz}"
OUT="$ROOT/deploy/jso/dist"

cd "$ROOT/jantok-mobile"
flutter build web --release --base-href /app/ --no-web-resources-cdn --pwa-strategy=none \
  --dart-define=APP_ENV=staging \
  --dart-define=API_BASE_URL="https://$DOMAIN/api/v1" \
  --dart-define=DEMO_REGISTRATION_ENABLED="${DEMO_REGISTRATION_ENABLED:-true}"

rm -rf "$OUT" && mkdir -p "$OUT"
cp -r "$ROOT/deploy/jso/site/." "$OUT/"
cp -r build/web "$OUT/app"
find "$OUT/app" -name '*.symbols' -delete
rm -f "$OUT/app/manifest.json"
cp -r "$ROOT/deploy/jso/media" "$OUT/media"
python3 "$ROOT/deploy/jso/render-legal.py" "$OUT"

# One app identity for the landing page and the app itself.
python3 - "$OUT/app/index.html" <<'PY'
import sys, re
path = sys.argv[1]
html = open(path, encoding='utf-8').read()
html = html.replace('<link rel="manifest" href="manifest.json">', '<link rel="manifest" href="/manifest.webmanifest">')
html = html.replace('<link rel="apple-touch-icon" href="jantok-mark.png">', '<link rel="apple-touch-icon" href="/icons/apple-touch-icon.png">')
html = html.replace('<link rel="icon" type="image/png" href="jantok-mark.png"/>', '<link rel="icon" type="image/png" href="/icons/icon-192.png"/>')
html = re.sub(r'<title>.*?</title>', '<title>Jantok</title>', html)
html = html.replace('</head>', '  <meta name="theme-color" content="#1E7B55">\n  <script>if ("serviceWorker" in navigator) navigator.serviceWorker.register("/sw.js").catch(function(){});</script>\n</head>', 1)
open(path, 'w', encoding='utf-8').write(html)
PY
echo "Built $OUT ($(du -sh "$OUT" | cut -f1))"
