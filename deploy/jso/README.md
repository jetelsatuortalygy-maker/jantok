# Демо-сервер jso.kz

- `https://jso.kz` — страница установки приложения (Android: кнопка установки PWA, iPhone: инструкция).
- `https://jso.kz/app/` — веб-версия мобильного приложения.
- `https://admin.jso.kz` — админка.

Режим демо: `APP_ENV=local`, SMS/оплата/доставка/push работают на симуляторах, регистрация с автоподстановкой кода.

## Установка и обновление

На сервере (Ubuntu 24.04) от root:

```bash
curl -fsSL https://raw.githubusercontent.com/jetelsatuortalygy-maker/jantok/product-family-ux/deploy/jso/install.sh | bash
```

Повторный запуск обновляет код и веб-сборку, сохраняя `.env`, базу и сертификаты. Данные для входа в админку: `/root/jantok-admin-login.txt`.

DNS: A-записи `jso.kz` и `admin.jso.kz` (по желанию `www.jso.kz`) на IP сервера.

## Веб-сборка

Статика (лендинг, Flutter web, фото блюд) собирается `deploy/jso/build-web.sh` и хранится в ветке `web-build`; `install.sh` разворачивает её в `/var/www/jso`.

## Документы и реквизиты продавца

Оферта, политика конфиденциальности, согласие, контакты и удаление аккаунта лежат в `legal/ru` и `legal/kk`. Менять нужно обе версии: закон требует информацию на казахском и русском.

Реквизиты заполняются в одном месте, `legal/seller.json`. Продавец (поля без префикса) владеет сервисом и отвечает за услугу, поля `payee_*` описывают того, кто принимает оплату по его поручению. Пока есть пустые поля, на страницах видны заполнители и пометка «Черновик», а поисковикам запрещена индексация. `install.sh` собирает страницы скриптом `render-legal.py`, пересобирать Flutter не нужно.

| Страница | Русский | Казахский |
|---|---|---|
| Оферта | https://jso.kz/offer/ | https://jso.kz/kk/offer/ |
| Политика конфиденциальности (ссылка для сторов) | https://jso.kz/privacy/ | https://jso.kz/kk/privacy/ |
| Согласие на обработку данных | https://jso.kz/consent/ | https://jso.kz/kk/consent/ |
| Контакты и реквизиты | https://jso.kz/contacts/ | https://jso.kz/kk/contacts/ |
| Удаление аккаунта (ссылка для Google Play) | https://jso.kz/delete-account/ | https://jso.kz/kk/delete-account/ |
