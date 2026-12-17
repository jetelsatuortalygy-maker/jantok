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
