#!/usr/bin/env bash

# Source from local E2E scripts. Sets a password for the employee inside the
# local backend container and signs in. Never point it at a live host.
test_staff_login() {
  local phone="$1" device="$2"
  local password="${STAGE_TEST_STAFF_PASSWORD:-StageTest-Staff-2026!}"
  [[ "${API_BASE_URL:-}" =~ ^http://(localhost|127\.0\.0\.1):[0-9]+/api/v1$ ]] || {
    echo 'Test staff login requires a localhost API URL' >&2
    return 2
  }
  local root
  root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

  printf '%s' "$password" | docker compose --project-directory "$root" exec -T backend \
    node dist/staff-password.js set "$phone" >/dev/null
  curl -fsS -X POST "$API_BASE_URL/auth/staff/login" \
    -H 'content-type: application/json' \
    --data "$(jq -nc --arg phone "$phone" --arg deviceId "$device" --arg password "$password" \
      '{phone:$phone,deviceId:$deviceId,password:$password,deviceName:"Local staff E2E"}')" |
    jq -er '.accessToken'
}
