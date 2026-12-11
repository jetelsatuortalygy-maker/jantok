#!/usr/bin/env bash

# Source from local E2E scripts. Never point the OTP fixture at a live host.
test_staff_login() {
  local phone="$1" device="$2" first="${3:-Staff}"
  local password="${STAGE_TEST_STAFF_PASSWORD:-StageTestPassword-2026!}"
  [[ "${API_BASE_URL:-}" =~ ^http://(localhost|127\.0\.0\.1):[0-9]+/api/v1$ ]] || {
    echo 'Test staff login requires a localhost API URL' >&2
    return 2
  }
  [[ -n "${INBOX_TOKEN:-}" ]] || {
    echo 'Test staff login requires the local OTP inbox token' >&2
    return 2
  }

  local code body status access
  curl -fsS -X POST "$API_BASE_URL/auth/otp/request" \
    -H 'content-type: application/json' \
    --data "$(jq -nc --arg phone "$phone" --arg deviceId "$device" '{phone:$phone,deviceId:$deviceId}')" >/dev/null
  code="$(curl -fsS "$API_BASE_URL/auth/otp/dev-inbox/%2B${phone#+}" \
    -H "x-dev-inbox-token: $INBOX_TOKEN" | jq -er '.code')"
  body="$(jq -nc --arg phone "$phone" --arg deviceId "$device" --arg code "$code" \
    --arg password "$password" --arg firstName "$first" \
    '{phone:$phone,deviceId:$deviceId,code:$code,staffPassword:$password,firstName:$firstName,lastName:"E2E",deviceName:"Local staff E2E"}')"
  local response_file
  response_file="$(mktemp)"
  status="$(curl -sS -o "$response_file" -w '%{http_code}' -X POST "$API_BASE_URL/auth/otp/verify" \
    -H 'content-type: application/json' --data "$body")"
  if [[ "$status" == '200' || "$status" == '201' ]]; then
    access="$(jq -er '.accessToken' "$response_file")"
    rm -f "$response_file"
    printf '%s\n' "$access"
    return 0
  fi
  if [[ "$(jq -r '.error.code // .code // empty' "$response_file")" != 'STAFF_PASSWORD_ENROLLMENT_REQUIRED' ]]; then
    cat "$response_file" >&2
    rm -f "$response_file"
    return 1
  fi
  body="$(jq -nc --arg phone "$phone" --arg deviceId "$device" --arg code "$code" \
    --arg password "$password" --arg firstName "$first" \
    '{phone:$phone,deviceId:$deviceId,code:$code,password:$password,firstName:$firstName,lastName:"E2E",deviceName:"Local staff enrollment"}')"
  curl -fsS -X POST "$API_BASE_URL/auth/otp/verify" \
    -H 'content-type: application/json' --data "$body" >/dev/null
  rm -f "$response_file"

  local mfa_device="${device}-mfa"
  curl -fsS -X POST "$API_BASE_URL/auth/otp/request" \
    -H 'content-type: application/json' \
    --data "$(jq -nc --arg phone "$phone" --arg deviceId "$mfa_device" '{phone:$phone,deviceId:$deviceId}')" >/dev/null
  code="$(curl -fsS "$API_BASE_URL/auth/otp/dev-inbox/%2B${phone#+}" \
    -H "x-dev-inbox-token: $INBOX_TOKEN" | jq -er '.code')"
  body="$(jq -nc --arg phone "$phone" --arg deviceId "$mfa_device" --arg code "$code" \
    --arg staffPassword "$password" \
    '{phone:$phone,deviceId:$deviceId,code:$code,staffPassword:$staffPassword,deviceName:"Local staff MFA"}')"
  curl -fsS -X POST "$API_BASE_URL/auth/otp/verify" \
    -H 'content-type: application/json' --data "$body" | jq -er '.accessToken'
}
