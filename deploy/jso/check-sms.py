#!/usr/bin/env python3
"""Shows why SMS codes do not arrive. Run on the server as root:

  python3 /opt/jantok/deploy/jso/check-sms.py

Asks for a phone, requests a real code through the API (one paid SMS) and
follows it in Mobizon (for AutoCall only the send is checked). Never prints the API key, SMS texts or full numbers.
"""
import json
import os
import re
import subprocess
import time
import urllib.error
import urllib.parse
import urllib.request

APP_DIR = os.environ.get("APP_DIR", "/opt/jantok")
COMPOSE = ["docker", "compose", "-f", "compose.yaml", "-f", "deploy/jso/compose.jso.yaml"]
API = os.environ.get("JANTOK_API", "http://127.0.0.1:8080/api/v1")
WAIT_SECONDS = int(os.environ.get("SMS_WAIT_SECONDS", "60"))

STATUSES = {
    "NEW": "ещё не отправлено, обычно ждёт модерации Mobizon",
    "ENQUEUD": "в очереди на отправку",
    "ACCEPTD": "передано оператору, ждём доставку",
    "UNDELIV": "не доставлено",
    "REJECTD": "отклонено оператором",
    "PDLIVRD": "доставлено частично",
    "DELIVRD": "доставлено",
    "EXPIRED": "не доставлено, вышло время ожидания",
    "DELETED": "удалено из-за ограничений оператора",
}
CODES = {
    8: "Ключ не принят. Скопируйте его заново: Mobizon → Настройки API. Если он верный, проверьте там же список разрешённых IP.",
    9: "Доступ запрещён. В Mobizon → Настройки API включите доступ к API и проверьте список разрешённых IP.",
    13: "Ключ от аккаунта другой страны Mobizon, а нужен аккаунт mobizon.kz.",
    14: "Аккаунт Mobizon заблокирован или удалён. Напишите в поддержку Mobizon.",
    30: "Слишком много запросов к Mobizon. Подождите несколько минут.",
}
API_ERRORS = {
    "OTP_PROVIDER_NOT_CONFIGURED": "На сервере не включена отправка СМС. Запустите: bash /opt/jantok/deploy/jso/set-keys.sh sms",
    "LOCAL_PHONE_NOT_ALLOWED": "Сервер работает в тестовом режиме СМС. Обновите его через install.sh, затем запустите set-keys.sh sms",
    "OTP_RATE_LIMITED": "С этого номера уже запросили много кодов. Подождите час или укажите другой номер.",
    "OTP_RESEND_DELAY": "Код уже запрошен. Подождите минуту.",
    "INVALID_PHONE": "Mobizon не принял этот номер телефона.",
}
secret = ""


def say(text=""):
    text = str(text)
    if secret:
        text = text.replace(secret, "***").replace(urllib.parse.quote(secret), "***")
    print(text, flush=True)


def finish(reason):
    say()
    say(f"ПРИЧИНА: {reason}")
    raise SystemExit(1)


def run(*args):
    try:
        result = subprocess.run(args, cwd=APP_DIR, capture_output=True, text=True, timeout=60)
        return result.stdout.strip() if result.returncode == 0 else ""
    except (OSError, subprocess.TimeoutExpired):
        return ""


def saved_settings():
    values = {}
    with open(f"{APP_DIR}/.env", encoding="utf-8") as file:
        for line in file:
            name, separator, value = line.rstrip("\n").partition("=")
            if separator:
                values[name] = value[1:-1] if re.fullmatch(r"'.*'|\".*\"", value) else value
    return values


def mask(phone):
    digits = re.sub(r"\D", "", str(phone))
    return f"***{digits[-4:]}"


def mobizon(settings, method, fields=None):
    base = (settings.get("MOBIZON_API_URL") or "https://api.mobizon.kz").rstrip("/")
    query = urllib.parse.urlencode({"output": "json", "api": "v1", "apiKey": secret})
    request = urllib.request.Request(
        f"{base}/service/{method}?{query}", data=urllib.parse.urlencode(fields or {}).encode()
    )
    try:
        try:
            with urllib.request.urlopen(request, timeout=20) as response:
                body = json.load(response)
        except urllib.error.HTTPError as error:
            body = json.load(error)
    except Exception as error:  # the error text may hold the URL with the key
        finish(f"Сервер не смог связаться с Mobizon ({type(error).__name__}).")
    return body.get("code"), body.get("data"), body.get("message") or ""


def explain(code, message):
    known = CODES.get(code, "Mobizon отклонил запрос.")
    return f"{known} Ответ Mobizon: код {code}, «{message or 'без пояснения'}»"


def recent_messages(settings):
    code, data, message = mobizon(
        settings, "message/list", {"pagination[pageSize]": "25", "sort[campaignId]": "DESC"}
    )
    if code != 0:
        say(f"Список СМС получить не удалось: код {code}, «{message}»")
        return []
    items = data.get("items") if isinstance(data, dict) else None
    return list(items.values()) if isinstance(items, dict) else items or []


def describe(message):
    status = message.get("status")
    return (
        f"{message.get('startSendTs') or 'время не указано'}  {mask(message.get('to'))}  "
        f"отправитель {message.get('from') or '-'}  {status}: {STATUSES.get(status, 'неизвестный статус')}"
    )


def request_code(phone):
    request = urllib.request.Request(
        f"{API}/auth/otp/request",
        data=json.dumps({"phone": phone, "deviceId": f"check-sms-{int(time.time())}"}).encode(),
        headers={"Content-Type": "application/json"},
    )
    try:
        with urllib.request.urlopen(request, timeout=30):
            return ""
    except urllib.error.HTTPError as error:
        found = re.search(r'"code"\s*:\s*"([A-Z_]+)"', error.read().decode(errors="replace"))
        return found.group(1) if found else f"HTTP_{error.code}"
    except Exception as error:
        return type(error).__name__


def server_log():
    log = run(*COMPOSE, "logs", "--no-color", "--since", "24h", "backend")
    return [line for line in log.splitlines() if "SMS for challenge" in line][-3:]


def explain_autocall(details):
    if "HTTP 401" in details or "HTTP 403" in details:
        hint = "Ключ не принят. Скопируйте его заново в кабинете autocall.kz, раздел API, и проверьте список разрешённых IP."
    elif "HTTP 402" in details or "insufficient" in details:
        hint = "На балансе AutoCall нет денег."
    else:
        hint = "AutoCall не отправил СМС."
    return f"{hint} Ответ AutoCall: {details}"


def ask_phone():
    with open("/dev/tty", "r+b", buffering=0) as terminal:
        terminal.write("\nНа какой номер отправить код, вида +77011234567? (платная СМС, Enter: не отправлять) ".encode())
        phone = terminal.readline().decode(errors="replace").strip()
    if phone and not re.fullmatch(r"\+7\d{10}", phone):
        finish("Номер нужен в виде +77011234567.")
    return phone


def send_code(phone, sender):
    error = request_code(phone)
    if error:
        log = server_log()
        for line in log:
            say(f"  {line[line.index('SMS for challenge'):]}")
        refusal = re.search(r"was not sent: code (\d+), (.*)$", log[-1]) if log else None
        if error == "SMS_SEND_FAILED" and refusal:
            number, details = int(refusal.group(1)), refusal.group(2)
            if number == 1 and re.search(r"\bfrom\b", details):
                finish(
                    f"Mobizon не принял имя отправителя «{sender}». Запустите set-keys.sh sms и на вопрос об одобренном "
                    "отправителе ответьте n: коды пойдут с общего имени Mobizon."
                )
            finish(explain(number, details.strip()))
        if error == "SMS_SEND_FAILED" and log and "AutoCall" in log[-1]:
            finish(explain_autocall(log[-1].partition("AutoCall")[2].strip()))
        finish(API_ERRORS.get(error, f"Сервер не отправил код ({error})."))


def main():
    global secret
    try:
        settings = saved_settings()
    except OSError:
        finish(f"Нет файла {APP_DIR}/.env. Сначала запустите install.sh от root.")
    mode = settings.get("OTP_PROVIDER_MODE", "")
    autocall = mode == "autocall"
    secret = settings.get("AUTOCALL_API_KEY" if autocall else "MOBIZON_API_KEY", "")
    sender = settings.get("MOBIZON_SENDER", "")
    say(f"Версия кода: {run('git', 'log', '-1', '--format=%h от %cd', '--date=short') or 'неизвестна'}")
    say(f"Режим СМС: {mode or 'не задан'}")
    say(f"Ключ: {'введён' if secret else 'НЕ введён'}")
    if not autocall:
        say(f"Имя отправителя: {sender or 'общее имя Mobizon'}")
    if mode not in ("mobizon", "autocall") or not secret:
        finish("Ключ СМС-сервиса не введён на сервере. Запустите: bash /opt/jantok/deploy/jso/set-keys.sh sms")

    running = run(*COMPOSE, "exec", "-T", "backend", "printenv", "OTP_PROVIDER_MODE")
    if not running:
        finish(f"Сервер приложения не запущен. Пришлите вывод: cd {APP_DIR} && docker compose ps")
    if running != mode:
        finish("Сервер работает со старыми настройками. Запустите set-keys.sh sms ещё раз, Enter оставит введённый ключ.")

    if autocall:
        phone = ask_phone()
        if phone:
            send_code(phone, sender)
            say("\nAutoCall принял код. Обычно СМС приходит в течение минуты.")
            say("Если её нет, посмотрите статус в кабинете autocall.kz.")
        return

    code, data, message = mobizon(settings, "user/getownbalance")
    if code != 0:
        address = run("curl", "-4fsS", "-m", "10", "https://api.ipify.org")
        if address:
            say(f"IP этого сервера: {address}")
        finish(explain(code, message))
    balance = float((data or {}).get("balance") or 0)
    say(f"Ключ принят, баланс: {balance:g} {(data or {}).get('currency', '')}")

    before = recent_messages(settings)
    say("Последние СМС в Mobizon:")
    for item in before[:5]:
        say(f"  {describe(item)}")
    if not before:
        say("  ни одной")
    if balance <= 0:
        finish("На балансе Mobizon нет денег. Пополните его, коды начнут уходить сразу.")

    phone = ask_phone()
    if not phone:
        return
    send_code(phone, sender)
    say("Сервер отправил код в Mobizon, жду доставку...")
    known = {str(item.get("id")) for item in before}
    current = None
    deadline = time.time() + WAIT_SECONDS
    while time.time() < deadline:
        current = next(
            (
                item
                for item in recent_messages(settings)
                if str(item.get("id")) not in known
                and re.sub(r"\D", "", str(item.get("to"))) == phone[1:]
            ),
            None,
        )
        if current and current.get("status") not in ("NEW", "ENQUEUD", "ACCEPTD"):
            break
        time.sleep(5)
    if not current:
        finish("Mobizon принял запрос, но СМС нет в списке. Проверьте раздел рассылок в кабинете Mobizon.")
    say(f"  {describe(current)}")
    status = current.get("status")
    if status == "DELIVRD":
        say("\nВСЁ РАБОТАЕТ: СМС доставлена на телефон.")
    elif status == "NEW":
        finish("СМС ждёт модерации Mobizon. Попросите их поддержку одобрить шаблон кода: «JanTok: код 123456. Никому его не сообщайте.»")
    elif status in ("ENQUEUD", "ACCEPTD"):
        finish(f"СМС ещё в пути, за {WAIT_SECONDS} секунд оператор не подтвердил доставку. Запустите проверку снова через пару минут.")
    elif status == "REJECTD":
        finish("Оператор отклонил СМС. Обычно это неодобренное имя отправителя или текст. Уточните у поддержки Mobizon.")
    else:
        finish(f"СМС не дошла: {STATUSES.get(status, status)}. Уточните у поддержки Mobizon.")


if __name__ == "__main__":
    main()
