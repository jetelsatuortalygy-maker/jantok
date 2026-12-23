#!/usr/bin/env python3
"""Sends test codes through AutoCall without changing the server settings.

  python3 /opt/jantok/deploy/jso/try-autocall.py

Asks for the API key (hidden, not saved) and phones. Every SMS is paid.
"""
import getpass
import json
import os
import re
import secrets
import time
import urllib.error
import urllib.request

API = os.environ.get("AUTOCALL_API_URL", "https://autocall.kz/api/v1").rstrip("/")
HINTS = {
    401: "Ключ не принят. Скопируйте его заново в разделе API.",
    402: "На балансе AutoCall нет денег.",
    403: "Доступ запрещён. Проверьте права ключа и список разрешённых IP.",
    422: "AutoCall не принял этот номер.",
    429: "Слишком много кодов на этот номер. Подождите десять минут.",
}


def send(key, phone, code):
    request = urllib.request.Request(
        f"{API}/otp/sms",
        data=json.dumps(
            {"number": phone, "code": code, "brand": "JanTok", "language": "ru", "ttl": 300}
        ).encode(),
        headers={
            "Authorization": f"Bearer {key}",
            "Content-Type": "application/json",
            "Accept": "application/json",
            "User-Agent": "sms-check",
        },
    )
    try:
        with urllib.request.urlopen(request, timeout=20):
            return ""
    except urllib.error.HTTPError as error:
        answer = error.read().decode(errors="replace").replace(key, "***")[:300]
        return f"{HINTS.get(error.code, 'AutoCall не отправил СМС.')} Ответ: HTTP {error.code} {answer}"
    except Exception as error:
        return f"Нет связи с AutoCall ({type(error).__name__})."


def main():
    key = re.sub(r"\s", "", getpass.getpass("Ключ API AutoCall (ввод не виден): "))
    if not key:
        raise SystemExit("Ключ пустой. Запустите проверку ещё раз.")
    print(f"Принято, символов: {len(key)}")
    while True:
        phone = input("Номер вида +77011234567 (Enter: закончить): ").strip()
        if not phone:
            return
        if not re.fullmatch(r"\+7\d{10}", phone):
            print("Нужен номер вида +77011234567.")
            continue
        code = f"{secrets.randbelow(10**6):06d}"
        problem = send(key, phone, code)
        print(
            problem
            or f"{time.strftime('%H:%M:%S')} AutoCall принял СМС. На телефон должен прийти код {code}. Засеките время."
        )


if __name__ == "__main__":
    main()
