#!/usr/bin/env python3
"""Renders the legal pages and the seller block of the landing page.

Usage: render-legal.py OUTPUT_DIR
OUTPUT_DIR must already hold the landing page (index.html). Seller details come
from legal/seller.json. While any required one is empty the pages show a visible
placeholder and a draft notice, and search engines are asked not to index them.
"""
import html
import json
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
SITE = "jso.kz"
MARKER = re.compile(r"<!-- legal:start -->.*?<!-- legal:end -->", re.S)

PAGES = {
    "offer": {"ru": "Публичная оферта", "kk": "Жария оферта"},
    "privacy": {"ru": "Политика конфиденциальности", "kk": "Құпиялық саясаты"},
    "consent": {"ru": "Согласие на обработку данных", "kk": "Деректерді өңдеуге келісім"},
    "contacts": {"ru": "Контакты и реквизиты", "kk": "Байланыс және деректемелер"},
    "delete-account": {"ru": "Удаление аккаунта", "kk": "Аккаунтты жою"},
}

# Field: (label ru, label kk). Labels double as placeholder text.
FIELDS = {
    "name": ("Наименование", "Атауы"),
    "bin": ("БИН/ИИН", "БСН/ЖСН"),
    "registration": ("Государственная регистрация", "Мемлекеттік тіркеу"),
    "director": ("Руководитель", "Басшысы"),
    "legal_address": ("Юридический адрес", "Заңды мекенжайы"),
    "actual_address": ("Фактический адрес", "Нақты мекенжайы"),
    "phone": ("Телефон", "Телефон"),
    "email": ("Эл. почта", "Эл. пошта"),
    "hours": ("Режим работы", "Жұмыс режимі"),
}
# The company that takes payments on the seller's behalf (acquiring contract).
PAYEE_FIELDS = {
    "payee_name": ("Получатель платежа", "Төлем алушы"),
    "payee_bin": ("БИН/ИИН", "БСН/ЖСН"),
    "payee_registration": ("Государственная регистрация", "Мемлекеттік тіркеу"),
    "payee_address": ("Юридический адрес", "Заңды мекенжайы"),
    "payee_bank": ("Банк", "Банк"),
    "payee_iban": ("ИИК", "ЖСК"),
    "payee_bik": ("БИК", "БСК"),
    "payee_kbe": ("Кбе", "Кбе"),
}
EXTRA_PLACEHOLDERS = {
    "whatsapp": ("номер WhatsApp", "WhatsApp нөмірі"),
    "vat": ("НДС: включён или не облагается", "ҚҚС: қосылған немесе салынбайды"),
    "payment_provider": ("платёжная организация", "төлем ұйымы"),
    "published_on": ("дата", "күні"),
}
TEXT = {
    "ru": {
        "home": "На главную",
        "other": "Қазақша",
        "draft": "Черновик. Реквизиты продавца ещё не заполнены, документ не вступил в силу.",
    },
    "kk": {
        "home": "Басты бетке",
        "other": "Русский",
        "draft": "Жоба. Сатушының деректемелері әлі толтырылмаған, құжат күшіне енген жоқ.",
    },
}


def values(seller, lang):
    """HTML-safe value of every token, or a highlighted placeholder."""
    index = 0 if lang == "ru" else 1
    result = {"site": SITE}
    for field, labels in {**FIELDS, **PAYEE_FIELDS, **EXTRA_PLACEHOLDERS}.items():
        value = str(seller.get(f"{field}_{lang}") or seller.get(field) or "").strip()
        result[field] = (
            html.escape(value) if value else f"<mark>[{labels[index]}]</mark>"
        )
    return result


def fill(template, tokens):
    return re.sub(r"\{\{(\w+)\}\}", lambda match: tokens[match.group(1)], template)


def requisites(tokens, lang, fields):
    index = 0 if lang == "ru" else 1
    rows = "".join(
        f"<tr><th>{labels[index]}</th><td>{tokens[field]}</td></tr>\n"
        for field, labels in fields.items()
    )
    return f'<table class="requisites">\n{rows}</table>'


def path(slug, lang):
    return f"/{slug}/" if lang == "ru" else f"/kk/{slug}/"


def page(slug, lang, body, draft):
    text = TEXT[lang]
    other = "kk" if lang == "ru" else "ru"
    links = "".join(
        f'<a href="{path(item, lang)}">{titles[lang]}</a>'
        for item, titles in PAGES.items()
        if item != slug
    )
    robots = '\n  <meta name="robots" content="noindex">' if draft else ""
    notice = f'\n  <p class="draft">{text["draft"]}</p>' if draft else ""
    return f"""<!DOCTYPE html>
<html lang="{lang}">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
  <title>{PAGES[slug][lang]} — Jantok</title>{robots}
  <meta name="theme-color" content="#1E7B55">
  <link rel="alternate" hreflang="{other}" href="{path(slug, other)}">
  <link rel="icon" type="image/png" href="/icons/icon-192.png">
  <link rel="stylesheet" href="/legal.css">
</head>
<body>
<header>
  <a class="brand" href="/" aria-label="{text['home']}"><img src="/icons/icon-192.png" alt=""> Jantok</a>
  <a class="lang" href="{path(slug, other)}" lang="{other}">{text['other']}</a>
</header>
<main>{notice}
{body}
</main>
<footer>{links}</footer>
</body>
</html>
"""


def landing_block(tokens):
    links = "\n    ".join(
        f'<a href="{path(slug, "ru")}">{titles["ru"]}</a>'
        for slug, titles in PAGES.items()
    )
    return f"""<!-- legal:start -->
  <footer>
    <p><b>{tokens['name']}</b><br>БИН/ИИН {tokens['bin']}<br>{tokens['actual_address']}<br>{tokens['phone']} · {tokens['email']}</p>
    <p>Оплату по поручению продавца принимает {tokens['payee_name']}, БИН/ИИН {tokens['payee_bin']}</p>
    <nav>
    {links}
    <a href="/kk/contacts/" lang="kk">Қазақша</a>
    </nav>
    <p>© Jantok</p>
  </footer>
  <!-- legal:end -->"""


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    out = Path(sys.argv[1])
    seller = json.loads((HERE / "legal/seller.json").read_text(encoding="utf-8"))

    landing = out / "index.html"
    source = landing.read_text(encoding="utf-8")
    if not MARKER.search(source):
        sys.exit(f"{landing}: no legal:start / legal:end block")

    for lang in TEXT:
        tokens = values(seller, lang)
        tokens["requisites"] = requisites(tokens, lang, FIELDS)
        tokens["payee_requisites"] = requisites(tokens, lang, PAYEE_FIELDS)
        draft = any("<mark>" in value for value in tokens.values())
        for slug in PAGES:
            template = (HERE / f"legal/{lang}/{slug}.html").read_text(encoding="utf-8")
            target = out / path(slug, lang).strip("/") / "index.html"
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_text(
                page(slug, lang, fill(template, tokens), draft), encoding="utf-8"
            )

    block = landing_block(values(seller, "ru"))
    landing.write_text(MARKER.sub(lambda _: block, source), encoding="utf-8")
    missing = [
        key
        for key in {**FIELDS, **PAYEE_FIELDS, **EXTRA_PLACEHOLDERS}
        if "<mark>" in values(seller, "ru")[key] or "<mark>" in values(seller, "kk")[key]
    ]
    print("Legal pages rendered" + (f"; still empty: {', '.join(missing)}" if missing else ""))


if __name__ == "__main__":
    main()
