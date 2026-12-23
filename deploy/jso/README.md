# Сервер jantok.kz

- `https://jantok.kz` — страница установки приложения (Android: кнопка установки PWA, iPhone: инструкция).
- `https://jantok.kz/app/` — веб-версия мобильного приложения.
- `https://admin.jantok.kz` — админка.

Демо-входа и имитации курьера нет: СМС идут через Mobizon, курьеры через Яндекс Доставку. Пока ключи не введены, регистрация и вход клиентов по коду недоступны.

## Установка и обновление

На сервере (Ubuntu 24.04) от root:

```bash
curl -fsSL https://raw.githubusercontent.com/jetelsatuortalygy-maker/jantok/product-family-ux/deploy/jso/install.sh | bash
```

Повторный запуск обновляет код и веб-сборку, сохраняя `.env`, базу и сертификаты.

DNS: A-записи `jantok.kz` и `admin.jantok.kz` (по желанию `www.jantok.kz`) на IP сервера. Без первых двух скрипт остановится до изменений.

Домен задаёт `DOMAIN` (по умолчанию `jantok.kz`): адреса в `.env`, документах, админке и веб-сборке обновляются при каждом запуске. С прежнего домена `OLD_DOMAIN` (по умолчанию `jso.kz`) страницы переадресуются на новый, если его A-записи `jso.kz` и `admin.jso.kz` указывают на этот сервер. API и фото на нём продолжают отвечать для уже установленных приложений.

## Главная страница

Русская `/` и казахская `/kk/` собираются `render-legal.py` из `landing/template.html`: в `[[...||...]]` слева русский текст, справа казахский. Блюда лежат в `landing/menu.json` (снимок `GET /api/v1/public/catalog`), после смены меню его нужно обновить. Стили и скрипт в `site/landing.css` и `site/landing.js`. Цены должны совпадать с офертой.

## Веб-сборка

Статика (лендинг, Flutter web, фото блюд) собирается `deploy/jso/build-web.sh` и хранится в ветке `web-build`; `install.sh` разворачивает её в `/var/www/jso`.

## Ключи СМС и Яндекс Доставки

Ключи хранятся только на сервере, в `/opt/jantok/.env` (права `0600`). Их не нужно присылать в чат и нельзя класть в репозиторий. На сервере от root:

```bash
bash /opt/jantok/deploy/jso/set-keys.sh
```

Только СМС: `bash /opt/jantok/deploy/jso/set-keys.sh sms`. Нужен один ключ API, отдельного id нет. Сервис выбирается там же: AutoCall шлёт коды всем операторам без модерации от имени AUTOCALL; Mobizon с общего имени не шлёт на Beeline и проверяет каждую СМС до 15 минут, пока поддержка не отключит модерацию.

Скрипт спрашивает значения (ввод ключей не виден), перезапускает сервер, отправляет тестовую СМС и считает цену доставки. Enter оставляет текущее значение, поэтому его можно запускать повторно, например после одобрения отправителя.

| Переменная | Что это |
| --- | --- |
| `OTP_PROVIDER_MODE` | `autocall` или `mobizon`, когда ключ введён |
| `AUTOCALL_API_KEY` | ключ API из кабинета autocall.kz |
| `OTP_TTL_SECONDS` | срок кода, 1200 секунд; прежние коды действуют до конца срока |
| `MOBIZON_API_KEY` | ключ API из кабинета Mobizon |
| `PAYMENT_PROVIDER_MODE` | `robokassa`, когда введены пароли магазина; `unconfigured`: «Оплатить» оставляет заявку, подписку включает сотрудник |
| `ROBOKASSA_MERCHANT_LOGIN` | идентификатор магазина |
| `ROBOKASSA_PASSWORD_1`, `ROBOKASSA_PASSWORD_2` | пароли из технических настроек; в тестовом режиме тестовая пара |
| `ROBOKASSA_TEST_MODE` | `true`: оплата без денег, подписка при этом включается; перед запуском вернуть `false` |
| `MOBIZON_SENDER` | `JanTok` после модерации, до неё пусто |
| `DELIVERY_PROVIDER_MODE` | `yandex`, когда токен введён |
| `YANDEX_DELIVERY_API_TOKEN` | токен из кабинета, вкладка «Интеграция» |
| `YANDEX_DELIVERY_SOURCE_NAME`, `_PHONE`, `_EMAIL` | контакт на кухне для курьера |
| `DELIVERY_PICKUP_ADDRESS`, `_LATITUDE`, `_LONGITUDE` | адрес и точка кухни |
| `YANDEX_DELIVERY_TAXI_CLASS` | `courier`, `express` или `cargo` |
| `DELIVERY_AUTO_DISPATCH` | `false`: курьера вызывают из админки; `true`: сам перед интервалом |

Проверить ключи отдельно (расчёт цены бесплатный и ничего не заказывает):

```bash
cd /opt/jantok
docker compose exec backend node dist/check-integrations.js sms +77011234567
docker compose exec backend node dist/check-integrations.js price
docker compose exec backend node dist/check-integrations.js price 51.09 71.41 "Астана, проспект Мангилик Ел, 55"
```

Проверить AutoCall, не меняя настройки сервера: `python3 /opt/jantok/deploy/jso/try-autocall.py`.

Если коды по СМС не приходят, скрипт покажет причину (ключ и тексты СМС не выводятся):

```bash
python3 /opt/jantok/deploy/jso/check-sms.py
```

## Вход в админку

Администраторы входят на `https://admin.jantok.kz` по номеру и паролю, СМС не нужны. Задать или сменить их, на сервере от root:

```bash
bash /opt/jantok/deploy/jso/set-admins.sh
```

Скрипт спрашивает имя, номер и пароль (ввод не виден) для двух администраторов. Пароль: от 10 символов, буквы и цифры. В базе хранится только его хеш, в `.env` и репозиторий он не попадает. После смены пароля человек выходит из админки на всех устройствах. Если номер сменился, скрипт предложит закрыть доступ прежнему.

Остальных сотрудников владелец добавляет в админке, раздел «Сотрудники»: номер, имя, роль и пароль. Там же меняют роль и пароль и закрывают доступ.

Пароль от приложения админку не открывает, и вход в приложение по СМС прав сотрудника не даёт. За час с одного адреса принимается 20 попыток входа, на один номер 60 (`STAFF_LOGIN_RATE_LIMIT_PER_IP`, `STAFF_LOGIN_RATE_LIMIT_PER_PHONE`).

## Документы и реквизиты продавца

Оферта, политика конфиденциальности, согласие, контакты и удаление аккаунта лежат в `legal/ru` и `legal/kk`. Менять нужно обе версии: закон требует информацию на казахском и русском.

Реквизиты заполняются в одном месте, `legal/seller.json`. Поля `email` и `hours_*` необязательны: пустые просто не показываются. Пока пусто любое другое поле, на страницах видны заполнители и пометка «Черновик», а поисковикам запрещена индексация. `install.sh` собирает страницы скриптом `render-legal.py`, пересобирать Flutter не нужно.

| Страница | Русский | Казахский |
|---|---|---|
| Оферта | https://jantok.kz/offer/ | https://jantok.kz/kk/offer/ |
| Политика конфиденциальности (ссылка для сторов) | https://jantok.kz/privacy/ | https://jantok.kz/kk/privacy/ |
| Согласие на обработку данных | https://jantok.kz/consent/ | https://jantok.kz/kk/consent/ |
| Контакты и реквизиты | https://jantok.kz/contacts/ | https://jantok.kz/kk/contacts/ |
| Удаление аккаунта (ссылка для Google Play) | https://jantok.kz/delete-account/ | https://jantok.kz/kk/delete-account/ |
