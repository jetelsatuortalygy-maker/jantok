"""Apply preview-only configuration on the existing JANTOK test host.

Run after backup. Existing credentials and real provider settings are preserved.
This script deliberately refuses any host/project other than the preview path.
"""
from pathlib import Path
import os

project = Path('/opt/jantok')
env_file = project / '.env'
if not env_file.is_file():
    raise SystemExit('Preview environment not found')
lines = env_file.read_text().splitlines()
values = dict(line.split('=', 1) for line in lines if '=' in line and not line.lstrip().startswith('#'))
if values.get('APP_ENV', 'local') not in ('local', 'test'):
    raise SystemExit('Refusing to enable demonstration features outside local/test')
phones = [p for p in values.get('OTP_LOCAL_ALLOWED_PHONES', '').split(',') if p]
phones = list(dict.fromkeys(phones + [f'+7700000{n:04d}' for n in range(300, 500)]))
updates = {
    'DEMO_REGISTRATION_ENABLED': 'true',
    'DEMO_SEED_ENABLED': 'true',
    'PAYMENT_PROVIDER_MODE': 'local',
    'FISCALIZATION_PROVIDER_MODE': 'local',
    'DELIVERY_PROVIDER_MODE': 'local',
    'PUSH_PROVIDER_MODE': 'local',
    'OTP_LOCAL_ALLOWED_PHONES': ','.join(phones),
    'TRUSTED_PROXY_CIDRS': '172.18.0.1/32,127.0.0.1/32,::1/128',
}
remaining = dict(updates)
for i, line in enumerate(lines):
    key = line.split('=', 1)[0]
    if key in remaining:
        lines[i] = f'{key}={remaining.pop(key)}'
lines.extend(f'{key}={value}' for key, value in remaining.items())
env_file.write_text('\n'.join(lines) + '\n')
os.chmod(env_file, 0o600)

nginx = Path('/etc/nginx/sites-available/jantok-preview')
config = nginx.read_text()
config = config.replace('proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;', 'proxy_set_header X-Forwarded-For $remote_addr;')
if 'location ^~ /media/' not in config:
    marker = '    location = /mobile {'
    if marker not in config:
        raise SystemExit('Unexpected nginx configuration; inspect before editing')
    config = config.replace(marker, '''    location ^~ /media/ {
        alias /var/www/jantok-media/;
        expires 7d;
        add_header X-Content-Type-Options nosniff always;
        add_header Cache-Control "public";
        autoindex off;
    }
    location ^~ /downloads/ {
        alias /var/www/jantok-downloads/;
        add_header X-Content-Type-Options nosniff always;
        autoindex off;
    }
''' + marker)
nginx.write_text(config)
print('Preview configuration updated; no credentials printed.')
