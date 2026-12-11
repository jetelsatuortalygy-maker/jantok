#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
target="${1:-$repo_root/.env.production}"
python3 - "$repo_root/.env.production.example" "$target" <<'PY'
import os
import pathlib
import secrets
import sys

template = pathlib.Path(sys.argv[1])
target = pathlib.Path(sys.argv[2])
if target.exists():
    raise SystemExit(f"Refusing to overwrite existing file: {target}")
keys = {
    "JWT_ACCESS_SECRET",
    "JWT_REFRESH_SECRET",
    "SESSION_SECRET",
    "OTP_HASH_SECRET",
    "PII_ENCRYPTION_KEY",
}
found = set()
result = []
for line in template.read_text().splitlines(keepends=True):
    name = line.partition("=")[0]
    if name in keys:
        found.add(name)
        line = f"{name}={secrets.token_hex(32)}\n"
    result.append(line)
if found != keys:
    raise SystemExit(f"Production template is missing internal secret fields: {sorted(keys - found)}")
flags = os.O_WRONLY | os.O_CREAT | os.O_EXCL
fd = os.open(target, flags, 0o600)
try:
    with os.fdopen(fd, "w") as output:
        output.writelines(result)
except BaseException:
    target.unlink(missing_ok=True)
    raise
print(f"Created {target} with independent internal secrets (mode 0600).")
print("Fill external provider, infrastructure, domain and legal fields before deployment.")
PY
