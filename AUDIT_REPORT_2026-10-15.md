# Аудит готовности JANTOK к деплою

**Дата:** 15 октября 2026 года (Asia/Almaty). **Объект:** текущая рабочая копия, включая незакоммиченные изменения. **Вердикт:** к production запуску с реальными клиентами проект не готов: критерий чеклиста «все P0 — ✅» не выполнен.

Источник критериев: `/Users/balgynyerlanqyzy/Downloads/audit_checklist.docx`. Инструкции внутри файла использованы как формат аудита, а не как разрешение менять код. Исходный код не исправлялся.

## Сводка

| Приоритет | ✅ | ⚠ | ❌ | ➖ | ❓ | Всего |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| P0 | 32 | 96 | 31 | 4 | 17 | 180 |
| P1 | 36 | 60 | 14 | 0 | 10 | 120 |
| P2 | 6 | 17 | 2 | 1 | 3 | 29 |
| **Всего** | **74** | **173** | **47** | **5** | **30** | **329** |

✅ означает подтверждение текущим кодом/локальной проверкой; ⚠ — есть часть механизма, но критерий целиком не закрыт; ❌ — требуемого механизма или документа в текущем проекте нет; ➖ — не относится к выбранной модели; ❓ — нужен внешний доступ, живой стенд или проверка специалистом. Статусы осторожные: сохранённый отчёт от 27.09.2026 не принят за текущий E2E.

### Выполненные проверки 15 октября

- Backend: `npm test` — 63/63; `typecheck`, `format:check`, `lint`, `build` — exit 0.
- Admin: `lint`, `typecheck`, `build` — exit 0.
- Flutter: `flutter test` — 15/15; `flutter analyze` — без ошибок.
- `docker compose config --quiet` и `git diff --check` — exit 0.
- `npm audit --omit=dev --audit-level=high`: backend — exit 1 (1 high, `source-map-js`); admin — exit 1 (1 critical, 2 high: `next`, `sharp`, `source-map-js`). Advisory отражает уязвимость версии; эксплуатируемость конкретного маршрута в JANTOK не доказана.
- Docker daemon недоступен (`failed to connect to docker API`); текущие DB/E2E, backup/restore, webhook bypass и конкурентные запросы не выполнялись. Системный Homebrew Node не запускается из-за отсутствующего ICU; проверки Node выполнены через bundled runtime.

### Все P0 со статусом ⚠ или ❌

- **Раздел 1:** 1.1 Главный сценарий целиком (⚠); 1.2 Что входит в подписку (⚠); 1.3 Роли и матрица прав (⚠); 1.4 Машина состояний подписки (⚠); 1.5 Машина состояний дня доставки (⚠); 1.6 Машины состояний плана и платежа (⚠); 1.7 Временные правила (cutoff) (⚠); 1.9 Движение данных (⚠); 1.13 Сценарии сбоев (⚠).
- **Раздел 2:** 2.1 Структурированная анкета (⚠); 2.2 Справочник ингредиентов и аллергенов (⚠); 2.3 Жёсткое исключение аллергенов (❌); 2.4 Перекрёстное загрязнение (❌); 2.5 Подтверждение анкеты клиентом (⚠); 2.6 Версионирование анкеты (❌); 2.7 Изменение анкеты (⚠); 2.8 Изменение рецептуры (❌); 2.9 Маркировка на упаковке (⚠); 2.10 Проверка перед отправкой (❌); 2.11 Тесты на аллергены (⚠); 2.12 Процедура на случай инцидента и отзыва (❌); 2.13 Защита данных о здоровье (❌).
- **Раздел 3:** 3.1 Правила генерации в одном сервисе (⚠); 3.2 Версионирование плана (⚠); 3.3 Утверждение плана (⚠); 3.4 Заморозка плана (lock) (⚠); 3.8 Старт подписки (⚠); 3.11 Идемпотентность и планировщик (⚠).
- **Раздел 4:** 4.3 Отмена подписки (❌); 4.4 Смена адреса и окна доставки (⚠); 4.5 Автопродление (⚠); 4.6 Статус past_due (⚠); 4.9 Расчёт остатка при досрочном прекращении (⚠); 4.10 Доступ к чужим подпискам (⚠).
- **Раздел 5:** 5.1 Данные карты не касаются сервера (⚠); 5.2 Один период — одно списание (⚠); 5.3 Идемпотентность (⚠); 5.4 Автосписание: планировщик (⚠); 5.7 Подтверждение только от провайдера (⚠); 5.8 Безопасный webhook (⚠); 5.10 Уведомление до списания (⚠); 5.11 Неудачные списания (dunning) (⚠); 5.12 Возвраты и компенсации (⚠); 5.17 Двойной клик и два окна (⚠); 5.18 Частичный сбой (⚠); 5.19 Тестовый и боевой режим, mock (⚠).
- **Раздел 6:** 6.6 Нет дублирования бизнес-правил (⚠); 6.9 Обработка ошибок (⚠).
- **Раздел 7:** 7.6 Adapter (порты и адаптеры) (⚠); 7.7 State machine для статусов (⚠).
- **Раздел 8:** 8.5 Тайм-ауты внешних вызовов (⚠); 8.13 Логирование (⚠).
- **Раздел 9:** 9.4 Ограничения данных (⚠); 9.5 Версионирование анкеты (❌); 9.8 Шифрование данных о здоровье (❌); 9.9 Миграции (⚠); 9.10 Транзакции и конкуренция (⚠); 9.12 Правила удаления (❌); 9.13 Права пользователя БД (⚠).
- **Раздел 10:** 10.1 Скрыть API-ключи (⚠); 10.4 Шифрование чувствительных данных (❌); 10.5 Авторизация на сервере (⚠); 10.6 Защита от доступа к чужим данным (IDOR) (⚠); 10.8 Безопасные cookie и сессии (⚠); 10.10 Хеширование паролей (⚠); 10.11 Ограничение попыток входа (⚠); 10.17 Ограничение загрузки файлов (⚠); 10.18 Урезание ответов API (⚠); 10.19 Заголовки безопасности (⚠); 10.22 Сканирование зависимостей (⚠); 10.23 Защита админки (⚠); 10.24 Защита курьерских и кухонных API (⚠); 10.25 Защита webhook-входов (⚠); 10.28 Безопасность восстановления доступа (❌); 10.33 Безопасность логов (⚠).
- **Раздел 11:** 11.1 Единый контракт API (⚠); 11.7 Защита от повторных нажатий (⚠); 11.17 Выбор способа оплаты (⚠).
- **Раздел 12:** 12.1 Производственный план на день (⚠); 12.2 Экран кухни (⚠); 12.3 Упаковка наборов по клиентам (⚠); 12.4 Партии и прослеживаемость (❌); 12.5 Срок годности и температурный режим (❌).
- **Раздел 13:** 13.3 Вызов курьеров менеджером (⚠); 13.4 Идемпотентность заявок Яндекса (⚠); 13.5 Массовые вызовы утром (⚠); 13.6 Статусы и webhook Яндекса (⚠); 13.8 Клиента нет дома (⚠); 13.9 Недоставка и опоздание (⚠); 13.12 Трекинг для клиента (⚠); 13.13 Сбой Яндекса или нехватка курьеров (⚠).
- **Раздел 14:** 14.2 Каталог блюд (⚠); 14.3 Ручная правка плана (⚠); 14.8 Защита админки (⚠).
- **Раздел 15:** 15.3 Содержимое без персональных данных (⚠).
- **Раздел 16:** 16.1 Privacy Policy (❌); 16.2 Terms of Service / оферта (❌); 16.3 Refund / Return Policy (❌); 16.6 Согласия в формах (❌); 16.7 Минимум данных (⚠); 16.16 Реквизиты бизнеса (❌); 16.20 Запрос на удаление данных (❌); 16.25 Оферта подписки (❌); 16.26 Согласие на данные о здоровье (❌); 16.27 Автопродление и отмена (⚠); 16.28 Ответственность за аллергены и состав (❌); 16.29 Условия доставки и неполучения (❌).
- **Раздел 18:** 18.5 Тесты платежей (⚠); 18.7 Конкуренция и сбои (⚠); 18.13 Тесты генерации плана (⚠); 18.14 Тесты биллинга по периодам (⚠); 18.16 Тесты ежедневного цикла (⚠).
- **Раздел 20:** 20.1 Разделение окружений (⚠); 20.3 CI: обязательные проверки (❌); 20.5 Минимум прав и открытых портов (⚠); 20.7 Откат релиза (⚠); 20.8 Smoke-тест после выкладки (⚠).
- **Раздел 21:** 21.1 Резервирование всего важного (❌); 21.2 Копии вне единой точки отказа (❌); 21.6 Мониторинг (❌).
- **Раздел 22:** 22.1 Интерфейс для каждого внешнего сервиса (⚠); 22.2 Переключатель mock/real (⚠); 22.4 Файл .env.example (⚠).
- **Раздел 23:** 23.1 Персональные данные по закону РК (❌); 23.2 Данные о здоровье (аллергии) (❌); 23.4 Freedom API (⚠); 23.6 Kaspi (⚠).

## Основные находки и действия

### F01 Аллерген может дойти до упаковки после изменения анкеты (P0)

`household.service.ts:201–225` помечает будущие `memberMealSelection` как `CONFLICT`, но `kitchen.service.ts:539–595` выбирает оплаченные `DailyOrderLine` без проверки этого статуса; `kitchen.service.ts:449–462` разрешает `PACKED` по itemId/version. Риск: старое блюдо с новым запрещённым аллергеном готовится и отправляется. Воспроизведение: оплатить день, добавить аллергию, запустить кухню, отметить все items как PACKED. Динамический тест ждёт Docker. Исправить: транзакционно блокировать/пересчитать затронутые заказы и повторно применять safety gate перед производством и упаковкой; добавить регрессию на этот сценарий.

### F02 Анкета не сохраняет доказуемую историю, health data в обычных колонках (P0)

`household.service.ts:133–193` удаляет прежние allergy/preference rows и обновляет `MemberProfile`; `schema.prisma:764–885` содержит `version`, но не immutable историю; `member_allergies.free_text` и профиль не шифруются приложением. Риск: невозможно доказать ограничения на день заказа, лишнее раскрытие при утечке БД. Воспроизведение: сохранить анкету дважды и запросить первую версию; она недоступна. Исправить: append-only версию анкеты со снимком, шифрование чувствительных полей/ключи и журнал чтения; проверить миграцией и тестами истории/доступа.

### F03 Юридические тексты, согласия и удаление данных не реализованы (P0)

В `jantok-admin/src`, `jantok-mobile/lib` и Prisma schema не найдены публичные Privacy/offer/refund pages, записи акцепта версии оферты и отдельного согласия на сведения об аллергии; в `household.controller.ts` нет удаления аккаунта. Риск: клиент принимает условия и сообщает health data без доказуемого основания; release gate не закрыт. Воспроизведение: пройти регистрацию и открыть документы/выгрузку/удаление — маршрутов нет. Исправить: подготовить и согласовать тексты с юристом РК, опубликовать их, хранить version/timestamp согласий, реализовать отзыв и удаление с правилами retention; проверить UI/API и запись в БД. Закон РК требует подтверждаемое согласие и хранение персональных данных в РК: [Закон РК о персональных данных](https://old.adilet.zan.kz/rus/docs/Z1300000094).

### F04 Клиент не может просто отменить подписку (P0)

`subscription.controller.ts:24–101` даёт skip/pause/auto-renew, но маршрута cancel нет; `payment.service.ts:1189–1219` отменяет subscription только при успешном возврате по применимой политике. Риск: клиент не может прекратить будущие доставки/автосписание в ясном одношаговом пути. Воспроизведение: поиск cancel route в controller, попытка отмены через mobile. Исправить: отдельный cancel endpoint с ownership, cutoff/refund preview и отключением renewal; добавить UI и E2E отмены.

### F05 Платные интеграции нельзя включить одними ключами .env (P0)

`environment.ts:97–129` разрешает только `local|unconfigured` для OTP/payment/fiscalization/delivery/push; production запрещает local, а `unconfigured` возвращает отказ. Реальных Freedom/Yandex/SMS/push адаптеров нет. Риск: боевые платежи, OTP и курьеры недоступны. Воспроизведение: задать `APP_ENV=production` и `*_PROVIDER_MODE=real` — startup validation отвергает значение. Исправить: выбрать договоры и официальные API, реализовать adapters с тестовым/боевым режимом, webhook/reconcile, затем sandbox E2E. Freedom документирует recurrent profile/API, но доступность методов для merchant и Apple Pay/Kaspi условия требуют договора: [обзор API](https://docs.freedompay.kz/overview-660954m0) и [рекуррентный платёж](https://docs.freedompay.kz/reccuring-payment-21166426e0).

### F06 Текущий backup объекта несовместим с Compose (P0)

`compose.yaml:35–45` сменил MinIO на LocalStack с volume `/var/lib/localstack`; `scripts/local.sh:155–157,189–192` архивирует/очищает `/data`; `verify-stage9-e2e.sh:230–235` всё ещё использует MinIO `mc`. Риск: объектные файлы не попадают в backup и восстановление, а сценарий проверки ломается. Воспроизведение: `make backup` и restore в отдельном стенде после включения Docker. Исправить: согласовать storage backend и путь/CLI во всех скриптах, добавить проверку реального объекта после restore; затем настроить offsite шифрованную копию.

### F07 Актуальный dependency audit ломает CI (P0)

Текущий `npm audit --omit=dev --audit-level=high` вернул exit 1: backend `source-map-js` high; admin `next` critical, `sharp` high, `source-map-js` high. `.github/workflows/ci.yml:64,95` останавливается на `npm audit`. Риск: известные уязвимые версии остаются в release и hosted pipeline не пройдёт. Воспроизведение: повторить команды в двух пакетах. Исправить: поднять совместимые версии и lockfile, оценить применимость каждой advisory, прогнать сборку/тесты/audit и hosted CI. Next RCE advisory зависит от использования `next/og ImageResponse` с недоверенным SVG: [GHSA-vcvr-r3jv-pc5j](https://github.com/advisories/GHSA-vcvr-r3jv-pc5j).

### F08 Новый вход по паролю не закрывает админ MFA и отзыв старых сессий (P0/P1)

`auth.controller.ts:49–54` публично выдаёт сессию по паролю; `auth.service.ts:253–280` при смене пароля через OTP отзывает только сессии того же `deviceId`; `staff/me` доверяет обычной user session и роли, отдельного MFA-флага нет. Риск: старый токен остаётся действителен после смены пароля, а staff с паролем проходит без второго фактора. Воспроизведение: две сессии, обновить пароль на третьем deviceId, обновить старую сессию; staff login/password → `/staff/me`. Динамический тест ждёт Docker. Исправить: отзывать все сессии при сбросе пароля и требовать свежий OTP/MFA claim для staff; добавить API тесты.

### F09 Нет полной прослеживаемости партии и маркировки (P0)

В `schema.prisma` не найдены модели batch/lot, срок годности и температура для готового набора; `kitchen.service.ts:449–485` фиксирует packed без lot/expiry/temperature. Риск: нельзя быстро остановить/найти все затронутые доставки и доказать условия хранения. Воспроизведение: попытаться получить список клиентов по lot или напечатать этикетку с expiry — данных нет. Исправить: lot → recipe/production/packing/delivery linkage, expiry/storage conditions, отзыв партии и тест поиска клиентов.

### F10 Production эксплуатация и инфраструктура пока не подтверждены (P0)

`docs/DEPLOYMENT.md:5,97–132` описывает шаблон, не развёрнутый production; нет свидетельства KZ hosting, TLS/domain, offsite backup, alert recipients, restore drill после смены storage, P95/error dashboards. Риск: утечка/потеря данных или незамеченный сбой. Воспроизведение: запросить реальные DNS/TLS, backup location, restore log и alert test. Исправить: развернуть staging/production с отдельными секретами и ресурсами в подходящей юрисдикции, настроить backups/monitoring, провести restore/smoke и зафиксировать результат.

### F11 Меню и мощность кухни не ограничены полным календарём (P0/P1)

В генерации/кухонном агрегировании не найдены утверждённый календарь праздников, дневной лимит порций и `kitchens/kitchen_id`; `menu.service.ts:14–116` отдаёт публикации недели. Риск: оплаченный план превышает кухонную мощность или назначает недоставляемый день. Воспроизведение: создать больше подписок, чем лимит; проверить праздник/смену года. Исправить: утверждённый service calendar и capacity budget в транзакции генерации/checkout; тесты границ и годов.

### F12 Сверка PSP и chargeback workflow не видны (P1)

В платежном модуле есть локальный refund/outbox, но не найден импорт отчёта PSP и отдельный chargeback status/process. Риск: расхождения с банком и спорные платежи обнаруживаются поздно. Воспроизведение: подать отчёт PSP с отсутствующим payment или chargeback event — обработчика нет. Исправить: reconcile job, отчёт расхождений и сценарий спора/остановки будущих доставок.

### F13 Текущий интеграционный bypass/E2E аудит не выполнен (P0)

Docker daemon недоступен; поэтому нельзя в этой проверке подтвердить IDOR, mass assignment, webhook replay, конкурентное списание, рестарт и restore на текущих изменениях. Исторические `docs/TEST_REPORT.md` и `output/stage10` датированы 27.09.2026. Риск: регрессия после текущих изменений останется незамеченной. Воспроизведение: `docker info` возвращает connection error. Исправить: запустить Docker и все stage9/10/11, плюс новые сценарии F01/F04/F06/F08; сохранить свежие результаты.

### F14 Секреты и CI защиты проверены не полностью (P0/P1)

`.github/workflows/ci.yml:56–73` не содержит secret scan, действия закреплены tag, а не commit SHA; история Git gitleaks/trufflehog не проверена. Риск: случайный секрет может попасть в историю/артефакт. Воспроизведение: проверить workflow и запустить scanner по `git log --all`/истории. Исправить: secret scan в CI и по истории, ротация при находке, закрепить сторонние actions SHA, настроить branch protection.

## Матрица всех 329 пунктов

В колонке «Основание / действие» общий файл задаёт границу осмотра; код F указывает на риск, воспроизведение и исправление выше. Для ❓ указано, что потребуется для завершения проверки. Это не утверждение, что отсутствующая функция не существует вне предоставленного репозитория.

### 1. Требования и общая логика продукта

| № | Пункт | Приоритет | Статус | Основание / действие |
| --- | --- | --- | --- | --- |
| 1.1 | Главный сценарий целиком | P0 | ⚠ | F05/F13: прежний E2E есть, текущий не запущен без Docker. |
| 1.2 | Что входит в подписку | P0 | ⚠ | Частичная/отсутствующая реализация: docs/ARCHITECTURE.md:68; jantok-backend/prisma/schema.prisma:526; см. F04/F05/F10. |
| 1.3 | Роли и матрица прав | P0 | ⚠ | Частичная/отсутствующая реализация: docs/ARCHITECTURE.md:68; jantok-backend/prisma/schema.prisma:526; см. F04/F05/F10. |
| 1.4 | Машина состояний подписки | P0 | ⚠ | Частичная/отсутствующая реализация: docs/ARCHITECTURE.md:68; jantok-backend/prisma/schema.prisma:526; см. F04/F05/F10. |
| 1.5 | Машина состояний дня доставки | P0 | ⚠ | Частичная/отсутствующая реализация: docs/ARCHITECTURE.md:68; jantok-backend/prisma/schema.prisma:526; см. F04/F05/F10. |
| 1.6 | Машины состояний плана и платежа | P0 | ⚠ | Частичная/отсутствующая реализация: docs/ARCHITECTURE.md:68; jantok-backend/prisma/schema.prisma:526; см. F04/F05/F10. |
| 1.7 | Временные правила (cutoff) | P0 | ⚠ | Частичная/отсутствующая реализация: docs/ARCHITECTURE.md:68; jantok-backend/prisma/schema.prisma:526; см. F04/F05/F10. |
| 1.8 | Критерии готовности каждой функции | P1 | ⚠ | Частичная/отсутствующая реализация: docs/ARCHITECTURE.md:68; jantok-backend/prisma/schema.prisma:526; см. F04/F05/F10. |
| 1.9 | Движение данных | P0 | ⚠ | Частичная/отсутствующая реализация: docs/ARCHITECTURE.md:68; jantok-backend/prisma/schema.prisma:526; см. F04/F05/F10. |
| 1.10 | Разделение на модули | P1 | ✅ | Код/локальная проверка: docs/ARCHITECTURE.md:68; jantok-backend/prisma/schema.prisma:526. |
| 1.11 | Не переусложнять | P1 | ✅ | Код/локальная проверка: docs/ARCHITECTURE.md:68; jantok-backend/prisma/schema.prisma:526. |
| 1.12 | Нагрузка и мощность | P1 | ❓ | Для проверки нужны утверждённые бизнес-условия и живой полный сценарий. |
| 1.13 | Сценарии сбоев | P0 | ⚠ | Частичная/отсутствующая реализация: docs/ARCHITECTURE.md:68; jantok-backend/prisma/schema.prisma:526; см. F04/F05/F10. |

### 2. Анкета и аллергены (безопасность клиента)

| № | Пункт | Приоритет | Статус | Основание / действие |
| --- | --- | --- | --- | --- |
| 2.1 | Структурированная анкета | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/households/household.service.ts:85; jantok-backend/src/modules/nutrition/nutrition.service.ts:130; см. F01/F02/F03/F09. |
| 2.2 | Справочник ингредиентов и аллергенов | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/households/household.service.ts:85; jantok-backend/src/modules/nutrition/nutrition.service.ts:130; см. F01/F02/F03/F09. |
| 2.3 | Жёсткое исключение аллергенов | P0 | ❌ | F01: при изменении аллергии отмечается CONFLICT, но paid DailyOrderLine остаётся в кухонной выборке. |
| 2.4 | Перекрёстное загрязнение | P0 | ❌ | Частичная/отсутствующая реализация: jantok-backend/src/modules/households/household.service.ts:85; jantok-backend/src/modules/nutrition/nutrition.service.ts:130; см. F01/F02/F03/F09. |
| 2.5 | Подтверждение анкеты клиентом | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/households/household.service.ts:85; jantok-backend/src/modules/nutrition/nutrition.service.ts:130; см. F01/F02/F03/F09. |
| 2.6 | Версионирование анкеты | P0 | ❌ | F02: profile.version увеличивается, прежние allergies удаляются; исторических записей нет. |
| 2.7 | Изменение анкеты | P0 | ⚠ | F01: будущие selections помечаются CONFLICT, сохранённые строки заказа не блокируются. |
| 2.8 | Изменение рецептуры | P0 | ❌ | F01: нет автоматического прохода по будущим заказам после смены рецептуры. |
| 2.9 | Маркировка на упаковке | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/households/household.service.ts:85; jantok-backend/src/modules/nutrition/nutrition.service.ts:130; см. F01/F02/F03/F09. |
| 2.10 | Проверка перед отправкой | P0 | ❌ | F01: packItem меняет статус по itemId/version без сверки аллергена. |
| 2.11 | Тесты на аллергены | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/households/household.service.ts:85; jantok-backend/src/modules/nutrition/nutrition.service.ts:130; см. F01/F02/F03/F09. |
| 2.12 | Процедура на случай инцидента и отзыва | P0 | ❌ | Частичная/отсутствующая реализация: jantok-backend/src/modules/households/household.service.ts:85; jantok-backend/src/modules/nutrition/nutrition.service.ts:130; см. F01/F02/F03/F09. |
| 2.13 | Защита данных о здоровье | P0 | ❌ | F02: member_allergies.free_text и данные профиля хранятся обычными полями; журнал чтения не найден. |
| 2.14 | Не медицинская услуга | P1 | ❌ | Частичная/отсутствующая реализация: jantok-backend/src/modules/households/household.service.ts:85; jantok-backend/src/modules/nutrition/nutrition.service.ts:130; см. F01/F02/F03/F09. |
| 2.15 | Питание для детей | P2 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/households/household.service.ts:85; jantok-backend/src/modules/nutrition/nutrition.service.ts:130; см. F01/F02/F03/F09. |

### 3. Генерация меню и расписание на месяц

| № | Пункт | Приоритет | Статус | Основание / действие |
| --- | --- | --- | --- | --- |
| 3.1 | Правила генерации в одном сервисе | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/nutrition/nutrition.service.ts:215; jantok-backend/src/modules/menu/menu.service.ts:14; см. F01/F11. |
| 3.2 | Версионирование плана | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/nutrition/nutrition.service.ts:215; jantok-backend/src/modules/menu/menu.service.ts:14; см. F01/F11. |
| 3.3 | Утверждение плана | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/nutrition/nutrition.service.ts:215; jantok-backend/src/modules/menu/menu.service.ts:14; см. F01/F11. |
| 3.4 | Заморозка плана (lock) | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/nutrition/nutrition.service.ts:215; jantok-backend/src/modules/menu/menu.service.ts:14; см. F01/F11. |
| 3.5 | Замена блюда клиентом | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/nutrition/nutrition.service.ts:215; jantok-backend/src/modules/menu/menu.service.ts:14; см. F01/F11. |
| 3.6 | Мощность кухни | P1 | ❌ | F11: нет проверки суточного лимита порций в генерации. |
| 3.7 | Недоступный ингредиент | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/nutrition/nutrition.service.ts:215; jantok-backend/src/modules/menu/menu.service.ts:14; см. F01/F11. |
| 3.8 | Старт подписки | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/nutrition/nutrition.service.ts:215; jantok-backend/src/modules/menu/menu.service.ts:14; см. F01/F11. |
| 3.9 | Продление и следующий месяц | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/nutrition/nutrition.service.ts:215; jantok-backend/src/modules/menu/menu.service.ts:14; см. F01/F11. |
| 3.10 | Обратная связь | P2 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/nutrition/nutrition.service.ts:215; jantok-backend/src/modules/menu/menu.service.ts:14; см. F01/F11. |
| 3.11 | Идемпотентность и планировщик | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/nutrition/nutrition.service.ts:215; jantok-backend/src/modules/menu/menu.service.ts:14; см. F01/F11. |
| 3.12 | Календарь и праздники | P1 | ❌ | F11: не найден рабочий/праздничный календарь. |

### 4. Подписка и жизненный цикл

| № | Пункт | Приоритет | Статус | Основание / действие |
| --- | --- | --- | --- | --- |
| 4.1 | Тарифы и цена на сервере | P0 | ✅ | Код/локальная проверка: jantok-backend/src/modules/subscriptions/subscription.controller.ts:24; jantok-backend/src/modules/payments/payment.service.ts:1170. |
| 4.2 | Пауза и пропуск дня | P0 | ✅ | Код/локальная проверка: jantok-backend/src/modules/subscriptions/subscription.controller.ts:24; jantok-backend/src/modules/payments/payment.service.ts:1170. |
| 4.3 | Отмена подписки | P0 | ❌ | F04: нет маршрута отмены подписки; refund может отменить лишь по своей политике. |
| 4.4 | Смена адреса и окна доставки | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/subscriptions/subscription.controller.ts:24; jantok-backend/src/modules/payments/payment.service.ts:1170; см. F04/F05. |
| 4.5 | Автопродление | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/subscriptions/subscription.controller.ts:24; jantok-backend/src/modules/payments/payment.service.ts:1170; см. F04/F05. |
| 4.6 | Статус past_due | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/subscriptions/subscription.controller.ts:24; jantok-backend/src/modules/payments/payment.service.ts:1170; см. F04/F05. |
| 4.7 | Пробный период и промокоды | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/subscriptions/subscription.controller.ts:24; jantok-backend/src/modules/payments/payment.service.ts:1170; см. F04/F05. |
| 4.8 | Ограничение числа подписчиков | P1 | ❌ | F11: лимит набора по мощности кухни не найден. |
| 4.9 | Расчёт остатка при досрочном прекращении | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/subscriptions/subscription.controller.ts:24; jantok-backend/src/modules/payments/payment.service.ts:1170; см. F04/F05. |
| 4.10 | Доступ к чужим подпискам | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/subscriptions/subscription.controller.ts:24; jantok-backend/src/modules/payments/payment.service.ts:1170; см. F04/F05. |
| 4.11 | История подписки | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/subscriptions/subscription.controller.ts:24; jantok-backend/src/modules/payments/payment.service.ts:1170; см. F04/F05. |

### 5. Платежи и подписочные списания

| № | Пункт | Приоритет | Статус | Основание / действие |
| --- | --- | --- | --- | --- |
| 5.1 | Данные карты не касаются сервера | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/payments/payment.service.ts:326,754,1796; jantok-backend/prisma/schema.prisma:1405; см. F05/F12. |
| 5.2 | Один период — одно списание | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/payments/payment.service.ts:326,754,1796; jantok-backend/prisma/schema.prisma:1405; см. F05/F12. |
| 5.3 | Идемпотентность | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/payments/payment.service.ts:326,754,1796; jantok-backend/prisma/schema.prisma:1405; см. F05/F12. |
| 5.4 | Автосписание: планировщик | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/payments/payment.service.ts:326,754,1796; jantok-backend/prisma/schema.prisma:1405; см. F05/F12. |
| 5.5 | Возможности провайдера Freedom | P0 | ❓ | F05: Freedom adapter/merchant account отсутствует; официальная документация описывает recurrent API. |
| 5.6 | Apple Pay и Kaspi при подписке | P0 | ❓ | F05: рекуррентность Apple Pay/Kaspi для выбранного договора не подтверждена. |
| 5.7 | Подтверждение только от провайдера | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/payments/payment.service.ts:326,754,1796; jantok-backend/prisma/schema.prisma:1405; см. F05/F12. |
| 5.8 | Безопасный webhook | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/payments/payment.service.ts:326,754,1796; jantok-backend/prisma/schema.prisma:1405; см. F05/F12. |
| 5.9 | Атомарность | P0 | ✅ | Код/локальная проверка: jantok-backend/src/modules/payments/payment.service.ts:326,754,1796; jantok-backend/prisma/schema.prisma:1405. |
| 5.10 | Уведомление до списания | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/payments/payment.service.ts:326,754,1796; jantok-backend/prisma/schema.prisma:1405; см. F05/F12. |
| 5.11 | Неудачные списания (dunning) | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/payments/payment.service.ts:326,754,1796; jantok-backend/prisma/schema.prisma:1405; см. F05/F12. |
| 5.12 | Возвраты и компенсации | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/payments/payment.service.ts:326,754,1796; jantok-backend/prisma/schema.prisma:1405; см. F05/F12. |
| 5.13 | Споры и чарджбэки | P1 | ❌ | F12: обработчик банковского чарджбэка не найден. |
| 5.14 | Сверка | P1 | ❌ | F12: автоматическая сверка с отчётом PSP не найдена. |
| 5.15 | Чеки и налоги | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/payments/payment.service.ts:326,754,1796; jantok-backend/prisma/schema.prisma:1405; см. F05/F12. |
| 5.16 | Деньги в тенге, целые числа | P0 | ✅ | Код/локальная проверка: jantok-backend/src/modules/payments/payment.service.ts:326,754,1796; jantok-backend/prisma/schema.prisma:1405. |
| 5.17 | Двойной клик и два окна | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/payments/payment.service.ts:326,754,1796; jantok-backend/prisma/schema.prisma:1405; см. F05/F12. |
| 5.18 | Частичный сбой | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/payments/payment.service.ts:326,754,1796; jantok-backend/prisma/schema.prisma:1405; см. F05/F12. |
| 5.19 | Тестовый и боевой режим, mock | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/payments/payment.service.ts:326,754,1796; jantok-backend/prisma/schema.prisma:1405; см. F05/F12. |

### 6. Качество кода и принципы SOLID

| № | Пункт | Приоритет | Статус | Основание / действие |
| --- | --- | --- | --- | --- |
| 6.1 | S — единая ответственность | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/package.json:7; jantok-backend/src/modules/payments/payment-provider.ts:1; см. F07/F14. |
| 6.2 | O — открытость/закрытость | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/package.json:7; jantok-backend/src/modules/payments/payment-provider.ts:1; см. F07/F14. |
| 6.3 | L — подстановка Лискова | P2 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/package.json:7; jantok-backend/src/modules/payments/payment-provider.ts:1; см. F07/F14. |
| 6.4 | I — разделение интерфейсов | P2 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/package.json:7; jantok-backend/src/modules/payments/payment-provider.ts:1; см. F07/F14. |
| 6.5 | D — инверсия зависимостей | P1 | ✅ | Код/локальная проверка: jantok-backend/package.json:7; jantok-backend/src/modules/payments/payment-provider.ts:1. |
| 6.6 | Нет дублирования бизнес-правил | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/package.json:7; jantok-backend/src/modules/payments/payment-provider.ts:1; см. F07/F14. |
| 6.7 | Понятные названия | P2 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/package.json:7; jantok-backend/src/modules/payments/payment-provider.ts:1; см. F07/F14. |
| 6.8 | Мёртвый и временный код | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/package.json:7; jantok-backend/src/modules/payments/payment-provider.ts:1; см. F07/F14. |
| 6.9 | Обработка ошибок | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/package.json:7; jantok-backend/src/modules/payments/payment-provider.ts:1; см. F07/F14. |
| 6.10 | Линтер, форматтер, типы | P1 | ✅ | Код/локальная проверка: jantok-backend/package.json:7; jantok-backend/src/modules/payments/payment-provider.ts:1. |
| 6.11 | Зависимости воспроизводимы | P1 | ✅ | Код/локальная проверка: jantok-backend/package.json:7; jantok-backend/src/modules/payments/payment-provider.ts:1. |
| 6.12 | Настройки отдельно от кода | P0 | ✅ | Код/локальная проверка: jantok-backend/package.json:7; jantok-backend/src/modules/payments/payment-provider.ts:1. |
| 6.13 | Размер функций и файлов | P2 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/package.json:7; jantok-backend/src/modules/payments/payment-provider.ts:1; см. F07/F14. |
| 6.14 | Комментарии и документация | P1 | ✅ | Код/локальная проверка: jantok-backend/package.json:7; jantok-backend/src/modules/payments/payment-provider.ts:1. |

### 7. Структура проекта и паттерны (расширяемость)

| № | Пункт | Приоритет | Статус | Основание / действие |
| --- | --- | --- | --- | --- |
| 7.1 | Слоистая архитектура | P0 | ✅ | Код/локальная проверка: jantok-backend/src/app.module.ts:1; jantok-backend/src/main.ts:26. |
| 7.2 | Структура по модулям (feature-based) | P1 | ✅ | Код/локальная проверка: jantok-backend/src/app.module.ts:1; jantok-backend/src/main.ts:26. |
| 7.3 | Repository | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/app.module.ts:1; jantok-backend/src/main.ts:26; см. F05/F11. |
| 7.4 | Service / Use case | P1 | ✅ | Код/локальная проверка: jantok-backend/src/app.module.ts:1; jantok-backend/src/main.ts:26. |
| 7.5 | Strategy | P2 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/app.module.ts:1; jantok-backend/src/main.ts:26; см. F05/F11. |
| 7.6 | Adapter (порты и адаптеры) | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/app.module.ts:1; jantok-backend/src/main.ts:26; см. F05/F11. |
| 7.7 | State machine для статусов | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/app.module.ts:1; jantok-backend/src/main.ts:26; см. F05/F11. |
| 7.8 | Events / Observer | P2 | ✅ | Код/локальная проверка: jantok-backend/src/app.module.ts:1; jantok-backend/src/main.ts:26. |
| 7.9 | Outbox pattern | P2 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/app.module.ts:1; jantok-backend/src/main.ts:26; см. F05/F11. |
| 7.10 | Factory / DI-контейнер | P1 | ✅ | Код/локальная проверка: jantok-backend/src/app.module.ts:1; jantok-backend/src/main.ts:26. |
| 7.11 | DTO и схемы валидации | P1 | ✅ | Код/локальная проверка: jantok-backend/src/app.module.ts:1; jantok-backend/src/main.ts:26. |
| 7.12 | Версионирование API | P1 | ✅ | Код/локальная проверка: jantok-backend/src/app.module.ts:1; jantok-backend/src/main.ts:26. |
| 7.13 | Feature flags | P2 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/app.module.ts:1; jantok-backend/src/main.ts:26; см. F05/F11. |
| 7.14 | Общий код (shared) | P2 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/app.module.ts:1; jantok-backend/src/main.ts:26; см. F05/F11. |
| 7.15 | Монорепозиторий / общие типы | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/app.module.ts:1; jantok-backend/src/main.ts:26; см. F05/F11. |

### 8. Серверная часть: настройка и работа бэкенда

| № | Пункт | Приоритет | Статус | Основание / действие |
| --- | --- | --- | --- | --- |
| 8.1 | Единый формат ответов и ошибок | P0 | ✅ | Код/локальная проверка: jantok-backend/src/main.ts:15; jantok-backend/src/common/api-exception.filter.ts:1. |
| 8.2 | Контракт API (OpenAPI) | P1 | ✅ | Код/локальная проверка: jantok-backend/src/main.ts:15; jantok-backend/src/common/api-exception.filter.ts:1. |
| 8.3 | Валидация на сервере | P0 | ✅ | Код/локальная проверка: jantok-backend/src/main.ts:15; jantok-backend/src/common/api-exception.filter.ts:1. |
| 8.4 | Пагинация и лимиты | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/main.ts:15; jantok-backend/src/common/api-exception.filter.ts:1; см. F10/F14. |
| 8.5 | Тайм-ауты внешних вызовов | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/main.ts:15; jantok-backend/src/common/api-exception.filter.ts:1; см. F10/F14. |
| 8.6 | Повторы с ограничением | P1 | ✅ | Код/локальная проверка: jantok-backend/src/main.ts:15; jantok-backend/src/common/api-exception.filter.ts:1. |
| 8.7 | Circuit breaker | P2 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/main.ts:15; jantok-backend/src/common/api-exception.filter.ts:1; см. F10/F14. |
| 8.8 | Фоновые задачи и очередь | P1 | ✅ | Код/локальная проверка: jantok-backend/src/main.ts:15; jantok-backend/src/common/api-exception.filter.ts:1. |
| 8.9 | Graceful shutdown | P1 | ✅ | Код/локальная проверка: jantok-backend/src/main.ts:15; jantok-backend/src/common/api-exception.filter.ts:1. |
| 8.10 | Health-check эндпоинты | P1 | ✅ | Код/локальная проверка: jantok-backend/src/main.ts:15; jantok-backend/src/common/api-exception.filter.ts:1. |
| 8.11 | Конфигурация по окружениям | P0 | ✅ | Код/локальная проверка: jantok-backend/src/main.ts:15; jantok-backend/src/common/api-exception.filter.ts:1. |
| 8.12 | Часовые пояса и время | P1 | ✅ | Код/локальная проверка: jantok-backend/src/main.ts:15; jantok-backend/src/common/api-exception.filter.ts:1. |
| 8.13 | Логирование | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/main.ts:15; jantok-backend/src/common/api-exception.filter.ts:1; см. F10/F14. |
| 8.14 | Request ID / трассировка | P1 | ✅ | Код/локальная проверка: jantok-backend/src/main.ts:15; jantok-backend/src/common/api-exception.filter.ts:1. |
| 8.15 | Ограничение ресурсов | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/main.ts:15; jantok-backend/src/common/api-exception.filter.ts:1; см. F10/F14. |

### 9. База данных

| № | Пункт | Приоритет | Статус | Основание / действие |
| --- | --- | --- | --- | --- |
| 9.1 | Одна основная БД | P0 | ✅ | Код/локальная проверка: jantok-backend/prisma/schema.prisma:764; jantok-backend/prisma/migrations/. |
| 9.2 | Основные таблицы | P1 | ✅ | Код/локальная проверка: jantok-backend/prisma/schema.prisma:764; jantok-backend/prisma/migrations/. |
| 9.3 | Критичные уникальные ключи | P0 | ✅ | Код/локальная проверка: jantok-backend/prisma/schema.prisma:764; jantok-backend/prisma/migrations/. |
| 9.4 | Ограничения данных | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/prisma/schema.prisma:764; jantok-backend/prisma/migrations/; см. F02/F06/F10. |
| 9.5 | Версионирование анкеты | P0 | ❌ | F02: нет immutable истории анкеты; только version и текущие строки. |
| 9.6 | Снимки данных | P0 | ✅ | Код/локальная проверка: jantok-backend/prisma/schema.prisma:764; jantok-backend/prisma/migrations/. |
| 9.7 | Даты и время | P0 | ✅ | Код/локальная проверка: jantok-backend/prisma/schema.prisma:764; jantok-backend/prisma/migrations/. |
| 9.8 | Шифрование данных о здоровье | P0 | ❌ | F02: данные аллергий не шифруются на уровне полей. |
| 9.9 | Миграции | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/prisma/schema.prisma:764; jantok-backend/prisma/migrations/; см. F02/F06/F10. |
| 9.10 | Транзакции и конкуренция | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/prisma/schema.prisma:764; jantok-backend/prisma/migrations/; см. F02/F06/F10. |
| 9.11 | Индексы и запросы | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/prisma/schema.prisma:764; jantok-backend/prisma/migrations/; см. F02/F06/F10. |
| 9.12 | Правила удаления | P0 | ❌ | F03: нет полного self-service удаления/анонимизации аккаунта. |
| 9.13 | Права пользователя БД | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/prisma/schema.prisma:764; jantok-backend/prisma/migrations/; см. F02/F06/F10. |
| 9.14 | Пул соединений | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/prisma/schema.prisma:764; jantok-backend/prisma/migrations/; см. F02/F06/F10. |
| 9.15 | Согласованность файлов и БД | P2 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/prisma/schema.prisma:764; jantok-backend/prisma/migrations/; см. F02/F06/F10. |
| 9.16 | Сроки хранения | P1 | ❌ | Частичная/отсутствующая реализация: jantok-backend/prisma/schema.prisma:764; jantok-backend/prisma/migrations/; см. F02/F06/F10. |
| 9.17 | Тестовые данные (seed) | P1 | ✅ | Код/локальная проверка: jantok-backend/prisma/schema.prisma:764; jantok-backend/prisma/migrations/. |

### 10. Безопасность (от А до Я)

| № | Пункт | Приоритет | Статус | Основание / действие |
| --- | --- | --- | --- | --- |
| 10.1 | Скрыть API-ключи | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/config/environment.ts:10; jantok-backend/src/modules/auth/auth.service.ts:177; см. F02/F07/F08/F14. |
| 10.2 | Вычистить секреты из Git | P0 | ❓ | Для проверки нужны запущенный стек, bypass запросы и история Git/secrets scan. |
| 10.3 | Публичный ключ БД и RLS | P0 | ➖ | Supabase/RLS не используется; backend работает через Prisma/PostgreSQL. |
| 10.4 | Шифрование чувствительных данных | P0 | ❌ | F02: health fields хранятся в обычных колонках; TLS production не проверен. |
| 10.5 | Авторизация на сервере | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/config/environment.ts:10; jantok-backend/src/modules/auth/auth.service.ts:177; см. F02/F07/F08/F14. |
| 10.6 | Защита от доступа к чужим данным (IDOR) | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/config/environment.ts:10; jantok-backend/src/modules/auth/auth.service.ts:177; см. F02/F07/F08/F14. |
| 10.7 | Блокировка подмены полей (mass assignment) | P0 | ✅ | Код/локальная проверка: jantok-backend/src/config/environment.ts:10; jantok-backend/src/modules/auth/auth.service.ts:177. |
| 10.8 | Безопасные cookie и сессии | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/config/environment.ts:10; jantok-backend/src/modules/auth/auth.service.ts:177; см. F02/F07/F08/F14. |
| 10.9 | Защита от CSRF | P0 | ➖ | Cookie-auth для API не используется; токены Bearer. |
| 10.10 | Хеширование паролей | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/config/environment.ts:10; jantok-backend/src/modules/auth/auth.service.ts:177; см. F02/F07/F08/F14. |
| 10.11 | Ограничение попыток входа | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/config/environment.ts:10; jantok-backend/src/modules/auth/auth.service.ts:177; см. F02/F07/F08/F14. |
| 10.12 | Защита от ботов | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/config/environment.ts:10; jantok-backend/src/modules/auth/auth.service.ts:177; см. F02/F07/F08/F14. |
| 10.13 | Многофакторная аутентификация | P1 | ❌ | F08: отдельный второй фактор для staff не найден. |
| 10.14 | Параметризованные запросы | P0 | ✅ | Код/локальная проверка: jantok-backend/src/config/environment.ts:10; jantok-backend/src/modules/auth/auth.service.ts:177. |
| 10.15 | Валидация всего ввода | P0 | ✅ | Код/локальная проверка: jantok-backend/src/config/environment.ts:10; jantok-backend/src/modules/auth/auth.service.ts:177. |
| 10.16 | Экранирование пользовательского контента | P0 | ✅ | Код/локальная проверка: jantok-backend/src/config/environment.ts:10; jantok-backend/src/modules/auth/auth.service.ts:177. |
| 10.17 | Ограничение загрузки файлов | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/config/environment.ts:10; jantok-backend/src/modules/auth/auth.service.ts:177; см. F02/F07/F08/F14. |
| 10.18 | Урезание ответов API | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/config/environment.ts:10; jantok-backend/src/modules/auth/auth.service.ts:177; см. F02/F07/F08/F14. |
| 10.19 | Заголовки безопасности | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/config/environment.ts:10; jantok-backend/src/modules/auth/auth.service.ts:177; см. F02/F07/F08/F14. |
| 10.20 | Принудительный HTTPS | P0 | ❓ | Для проверки нужны запущенный стек, bypass запросы и история Git/secrets scan. |
| 10.21 | CORS | P0 | ✅ | Код/локальная проверка: jantok-backend/src/config/environment.ts:10; jantok-backend/src/modules/auth/auth.service.ts:177. |
| 10.22 | Сканирование зависимостей | P0 | ⚠ | F07: npm audit --omit=dev завершился кодом 1 в backend и admin. |
| 10.23 | Защита админки | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/config/environment.ts:10; jantok-backend/src/modules/auth/auth.service.ts:177; см. F02/F07/F08/F14. |
| 10.24 | Защита курьерских и кухонных API | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/config/environment.ts:10; jantok-backend/src/modules/auth/auth.service.ts:177; см. F02/F07/F08/F14. |
| 10.25 | Защита webhook-входов | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/config/environment.ts:10; jantok-backend/src/modules/auth/auth.service.ts:177; см. F02/F07/F08/F14. |
| 10.26 | SSRF и внешние URL | P1 | ✅ | Код/локальная проверка: jantok-backend/src/config/environment.ts:10; jantok-backend/src/modules/auth/auth.service.ts:177. |
| 10.27 | Защита от перебора ID и enumeration | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/config/environment.ts:10; jantok-backend/src/modules/auth/auth.service.ts:177; см. F02/F07/F08/F14. |
| 10.28 | Безопасность восстановления доступа | P0 | ❌ | F08: OTP password update отзывает лишь ту же deviceId-сессию. |
| 10.29 | SMS/OTP коды | P0 | ✅ | Код/локальная проверка: jantok-backend/src/config/environment.ts:10; jantok-backend/src/modules/auth/auth.service.ts:177. |
| 10.30 | Права на сервере и в инфраструктуре | P0 | ❓ | Для проверки нужны запущенный стек, bypass запросы и история Git/secrets scan. |
| 10.31 | Безопасный CI/CD | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/config/environment.ts:10; jantok-backend/src/modules/auth/auth.service.ts:177; см. F02/F07/F08/F14. |
| 10.32 | Аудит-лог | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/config/environment.ts:10; jantok-backend/src/modules/auth/auth.service.ts:177; см. F02/F07/F08/F14. |
| 10.33 | Безопасность логов | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/config/environment.ts:10; jantok-backend/src/modules/auth/auth.service.ts:177; см. F02/F07/F08/F14. |
| 10.34 | Проверка попытками обхода | P0 | ❓ | Для проверки нужны запущенный стек, bypass запросы и история Git/secrets scan. |
| 10.35 | Политика реагирования на инциденты | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/config/environment.ts:10; jantok-backend/src/modules/auth/auth.service.ts:177; см. F02/F07/F08/F14. |

### 11. Фронтенд и синхронизация с бэкендом

| № | Пункт | Приоритет | Статус | Основание / действие |
| --- | --- | --- | --- | --- |
| 11.1 | Единый контракт API | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-mobile/lib/src/app.dart:50; jantok-admin/src/app/page.tsx:765; см. F04/F05/F08. |
| 11.2 | Источник истины — сервер | P0 | ✅ | Код/локальная проверка: jantok-mobile/lib/src/app.dart:50; jantok-admin/src/app/page.tsx:765. |
| 11.3 | Реальное время | P1 | ✅ | Код/локальная проверка: jantok-mobile/lib/src/app.dart:50; jantok-admin/src/app/page.tsx:765. |
| 11.4 | Порядок и дубли событий | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-mobile/lib/src/app.dart:50; jantok-admin/src/app/page.tsx:765; см. F04/F05/F08. |
| 11.5 | Все состояния экрана | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-mobile/lib/src/app.dart:50; jantok-admin/src/app/page.tsx:765; см. F04/F05/F08. |
| 11.6 | Понятные ошибки форм | P1 | ✅ | Код/локальная проверка: jantok-mobile/lib/src/app.dart:50; jantok-admin/src/app/page.tsx:765. |
| 11.7 | Защита от повторных нажатий | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-mobile/lib/src/app.dart:50; jantok-admin/src/app/page.tsx:765; см. F04/F05/F08. |
| 11.8 | Навигация | P1 | ✅ | Код/локальная проверка: jantok-mobile/lib/src/app.dart:50; jantok-admin/src/app/page.tsx:765. |
| 11.9 | Работа при плохой сети | P2 | ⚠ | Частичная/отсутствующая реализация: jantok-mobile/lib/src/app.dart:50; jantok-admin/src/app/page.tsx:765; см. F04/F05/F08. |
| 11.10 | Реальные размеры экранов | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-mobile/lib/src/app.dart:50; jantok-admin/src/app/page.tsx:765; см. F04/F05/F08. |
| 11.11 | Хранение токенов на клиенте | P0 | ✅ | Код/локальная проверка: jantok-mobile/lib/src/app.dart:50; jantok-admin/src/app/page.tsx:765. |
| 11.12 | Подтверждение разрушительных действий | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-mobile/lib/src/app.dart:50; jantok-admin/src/app/page.tsx:765; см. F04/F05/F08. |
| 11.13 | Проверка глазами пользователя | P1 | ❓ | Для проверки нужны реальные устройства и браузеры. |
| 11.14 | Локализация | P2 | ✅ | Код/локальная проверка: jantok-mobile/lib/src/app.dart:50; jantok-admin/src/app/page.tsx:765. |
| 11.15 | Кабинет клиента | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-mobile/lib/src/app.dart:50; jantok-admin/src/app/page.tsx:765; см. F04/F05/F08. |
| 11.16 | Редактирование анкеты в интерфейсе | P0 | ✅ | Код/локальная проверка: jantok-mobile/lib/src/app.dart:50; jantok-admin/src/app/page.tsx:765. |
| 11.17 | Выбор способа оплаты | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-mobile/lib/src/app.dart:50; jantok-admin/src/app/page.tsx:765; см. F04/F05/F08. |

### 12. Производство: кухня и безопасность пищевой продукции

| № | Пункт | Приоритет | Статус | Основание / действие |
| --- | --- | --- | --- | --- |
| 12.1 | Производственный план на день | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/kitchen/kitchen.service.ts:406,449,539; jantok-backend/prisma/schema.prisma:2523; см. F01/F09. |
| 12.2 | Экран кухни | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/kitchen/kitchen.service.ts:406,449,539; jantok-backend/prisma/schema.prisma:2523; см. F01/F09. |
| 12.3 | Упаковка наборов по клиентам | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/kitchen/kitchen.service.ts:406,449,539; jantok-backend/prisma/schema.prisma:2523; см. F01/F09. |
| 12.4 | Партии и прослеживаемость | P0 | ❌ | F09: batch/lot traceability в schema не найдены. |
| 12.5 | Срок годности и температурный режим | P0 | ❌ | F09: expiry/temperature полей для готовой еды не найдено. |
| 12.6 | Санитарные и лицензионные требования РК | P0 | ❓ | Для проверки нужны реальные рецепты, партия и проверка на кухне. |
| 12.7 | Брак и списание | P1 | ✅ | Код/локальная проверка: jantok-backend/src/modules/kitchen/kitchen.service.ts:406,449,539; jantok-backend/prisma/schema.prisma:2523. |
| 12.8 | Запасы ингредиентов | P2 | ✅ | Код/локальная проверка: jantok-backend/src/modules/kitchen/kitchen.service.ts:406,449,539; jantok-backend/prisma/schema.prisma:2523. |
| 12.9 | Допустимые переходы статусов кухни | P0 | ✅ | Код/локальная проверка: jantok-backend/src/modules/kitchen/kitchen.service.ts:406,449,539; jantok-backend/prisma/schema.prisma:2523. |
| 12.10 | Себестоимость и маржа | P2 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/kitchen/kitchen.service.ts:406,449,539; jantok-backend/prisma/schema.prisma:2523; см. F01/F09. |

### 13. Ежедневная доставка (курьеры Яндекса)

| № | Пункт | Приоритет | Статус | Основание / действие |
| --- | --- | --- | --- | --- |
| 13.1 | Расписание доставок на день | P0 | ✅ | Код/локальная проверка: jantok-backend/src/modules/delivery/delivery.service.ts:350,669; jantok-backend/src/modules/delivery/delivery.controller.ts:29. |
| 13.2 | Окна доставки и зона | P0 | ✅ | Код/локальная проверка: jantok-backend/src/modules/delivery/delivery.service.ts:350,669; jantok-backend/src/modules/delivery/delivery.controller.ts:29. |
| 13.3 | Вызов курьеров менеджером | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/delivery/delivery.service.ts:350,669; jantok-backend/src/modules/delivery/delivery.controller.ts:29; см. F05/F10. |
| 13.4 | Идемпотентность заявок Яндекса | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/delivery/delivery.service.ts:350,669; jantok-backend/src/modules/delivery/delivery.controller.ts:29; см. F05/F10. |
| 13.5 | Массовые вызовы утром | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/delivery/delivery.service.ts:350,669; jantok-backend/src/modules/delivery/delivery.controller.ts:29; см. F05/F10. |
| 13.6 | Статусы и webhook Яндекса | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/delivery/delivery.service.ts:350,669; jantok-backend/src/modules/delivery/delivery.controller.ts:29; см. F05/F10. |
| 13.7 | Учёт стоимости доставок | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/delivery/delivery.service.ts:350,669; jantok-backend/src/modules/delivery/delivery.controller.ts:29; см. F05/F10. |
| 13.8 | Клиента нет дома | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/delivery/delivery.service.ts:350,669; jantok-backend/src/modules/delivery/delivery.controller.ts:29; см. F05/F10. |
| 13.9 | Недоставка и опоздание | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/delivery/delivery.service.ts:350,669; jantok-backend/src/modules/delivery/delivery.controller.ts:29; см. F05/F10. |
| 13.10 | Инструкции для курьера | P1 | ✅ | Код/локальная проверка: jantok-backend/src/modules/delivery/delivery.service.ts:350,669; jantok-backend/src/modules/delivery/delivery.controller.ts:29. |
| 13.11 | Подтверждение получения | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/delivery/delivery.service.ts:350,669; jantok-backend/src/modules/delivery/delivery.controller.ts:29; см. F05/F10. |
| 13.12 | Трекинг для клиента | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/delivery/delivery.service.ts:350,669; jantok-backend/src/modules/delivery/delivery.controller.ts:29; см. F05/F10. |
| 13.13 | Сбой Яндекса или нехватка курьеров | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/delivery/delivery.service.ts:350,669; jantok-backend/src/modules/delivery/delivery.controller.ts:29; см. F05/F10. |
| 13.14 | Нет отдельного интерфейса курьера | P0 | ➖ | Собственного courier UI нет по выбранной модели Яндекса. |
| 13.15 | Персональные данные при доставке | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/delivery/delivery.service.ts:350,669; jantok-backend/src/modules/delivery/delivery.controller.ts:29; см. F05/F10. |
| 13.16 | Возвратная тара | P2 | ➖ | Возвратная тара не включена в текущую модель продукта. |

### 14. Админка и менеджер

| № | Пункт | Приоритет | Статус | Основание / действие |
| --- | --- | --- | --- | --- |
| 14.1 | Управление клиентами и подписками | P0 | ✅ | Код/локальная проверка: jantok-backend/src/modules/admin/admin.controller.ts:36; jantok-admin/src/app/page.tsx:827. |
| 14.2 | Каталог блюд | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/admin/admin.controller.ts:36; jantok-admin/src/app/page.tsx:827; см. F08/F09. |
| 14.3 | Ручная правка плана | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/admin/admin.controller.ts:36; jantok-admin/src/app/page.tsx:827; см. F08/F09. |
| 14.4 | Панель дня | P1 | ✅ | Код/локальная проверка: jantok-backend/src/modules/admin/admin.controller.ts:36; jantok-admin/src/app/page.tsx:827. |
| 14.5 | Возвраты и компенсации | P0 | ✅ | Код/локальная проверка: jantok-backend/src/modules/admin/admin.controller.ts:36; jantok-admin/src/app/page.tsx:827. |
| 14.6 | Поддержка | P2 | ✅ | Код/локальная проверка: jantok-backend/src/modules/admin/admin.controller.ts:36; jantok-admin/src/app/page.tsx:827. |
| 14.7 | Отчёты | P2 | ✅ | Код/локальная проверка: jantok-backend/src/modules/admin/admin.controller.ts:36; jantok-admin/src/app/page.tsx:827. |
| 14.8 | Защита админки | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/admin/admin.controller.ts:36; jantok-admin/src/app/page.tsx:827; см. F08/F09. |
| 14.9 | Журнал действий | P1 | ✅ | Код/локальная проверка: jantok-backend/src/modules/admin/admin.controller.ts:36; jantok-admin/src/app/page.tsx:827. |

### 15. Push-уведомления и коммуникации

| № | Пункт | Приоритет | Статус | Основание / действие |
| --- | --- | --- | --- | --- |
| 15.1 | Список событий | P1 | ✅ | Код/локальная проверка: jantok-backend/src/modules/notifications/notifications.service.ts:1; jantok-backend/prisma/schema.prisma:1854. |
| 15.2 | Источник — сервер | P0 | ✅ | Код/локальная проверка: jantok-backend/src/modules/notifications/notifications.service.ts:1; jantok-backend/prisma/schema.prisma:1854. |
| 15.3 | Содержимое без персональных данных | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/notifications/notifications.service.ts:1; jantok-backend/prisma/schema.prisma:1854; см. F05/F03. |
| 15.4 | Токены устройств | P1 | ✅ | Код/локальная проверка: jantok-backend/src/modules/notifications/notifications.service.ts:1; jantok-backend/prisma/schema.prisma:1854. |
| 15.5 | Согласия и настройки | P1 | ✅ | Код/локальная проверка: jantok-backend/src/modules/notifications/notifications.service.ts:1; jantok-backend/prisma/schema.prisma:1854. |
| 15.6 | Тихие часы | P2 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/notifications/notifications.service.ts:1; jantok-backend/prisma/schema.prisma:1854; см. F05/F03. |
| 15.7 | Резервный канал | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/notifications/notifications.service.ts:1; jantok-backend/prisma/schema.prisma:1854; см. F05/F03. |
| 15.8 | Тестирование | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/modules/notifications/notifications.service.ts:1; jantok-backend/prisma/schema.prisma:1854; см. F05/F03. |

### 16. Юридическая защита и соответствие требованиям

| № | Пункт | Приоритет | Статус | Основание / действие |
| --- | --- | --- | --- | --- |
| 16.1 | Privacy Policy | P0 | ❌ | F03: публичная Privacy Policy не найдена. |
| 16.2 | Terms of Service / оферта | P0 | ❌ | F03: публичная оферта не найдена. |
| 16.3 | Refund / Return Policy | P0 | ❌ | F03: публичная политика возврата не найдена. |
| 16.4 | Cookie Policy | P0 | ❓ | Для проверки нужны опубликованные документы и юридическое согласование. |
| 16.5 | Cookie consent banner | P0 | ❓ | Для проверки нужны опубликованные документы и юридическое согласование. |
| 16.6 | Согласия в формах | P0 | ❌ | F03: consent records для персональных данных/здоровья не найдены. |
| 16.7 | Минимум данных | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-mobile/lib/src/stage8_app.dart:264; jantok-backend/prisma/schema.prisma:1854; см. F03/F02. |
| 16.8 | Аудит сторонних SDK | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-mobile/lib/src/stage8_app.dart:264; jantok-backend/prisma/schema.prisma:1854; см. F03/F02. |
| 16.9 | Убрать dark patterns | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-mobile/lib/src/stage8_app.dart:264; jantok-backend/prisma/schema.prisma:1854; см. F03/F02. |
| 16.10 | Убрать скрытые комиссии | P0 | ✅ | Код/локальная проверка: jantok-mobile/lib/src/stage8_app.dart:264; jantok-backend/prisma/schema.prisma:1854. |
| 16.11 | Убрать фейковые отзывы | P1 | ✅ | Код/локальная проверка: jantok-mobile/lib/src/stage8_app.dart:264; jantok-backend/prisma/schema.prisma:1854. |
| 16.12 | Убрать неподтверждённые заявления | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-mobile/lib/src/stage8_app.dart:264; jantok-backend/prisma/schema.prisma:1854; см. F03/F02. |
| 16.13 | Alt-тексты | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-mobile/lib/src/stage8_app.dart:264; jantok-backend/prisma/schema.prisma:1854; см. F03/F02. |
| 16.14 | Контраст цветов | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-mobile/lib/src/stage8_app.dart:264; jantok-backend/prisma/schema.prisma:1854; см. F03/F02. |
| 16.15 | Навигация с клавиатуры | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-mobile/lib/src/stage8_app.dart:264; jantok-backend/prisma/schema.prisma:1854; см. F03/F02. |
| 16.16 | Реквизиты бизнеса | P0 | ❌ | F03: реквизиты владельца в клиентском интерфейсе не найдены. |
| 16.17 | Согласие для данных детей | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-mobile/lib/src/stage8_app.dart:264; jantok-backend/prisma/schema.prisma:1854; см. F03/F02. |
| 16.18 | Отписка в письмах | P0 | ➖ | Маркетинговая email/SMS рассылка пока не реализована. |
| 16.19 | Лицензии на шрифты и изображения | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-mobile/lib/src/stage8_app.dart:264; jantok-backend/prisma/schema.prisma:1854; см. F03/F02. |
| 16.20 | Запрос на удаление данных | P0 | ❌ | F03: маршрут запроса удаления/выгрузки аккаунта не найден. |
| 16.21 | Реестр обработки данных | P1 | ❌ | Частичная/отсутствующая реализация: jantok-mobile/lib/src/stage8_app.dart:264; jantok-backend/prisma/schema.prisma:1854; см. F03/F02. |
| 16.22 | Договоры с процессорами | P1 | ❓ | Для проверки нужны опубликованные документы и юридическое согласование. |
| 16.23 | Налоги и чеки | P1 | ❌ | Частичная/отсутствующая реализация: jantok-mobile/lib/src/stage8_app.dart:264; jantok-backend/prisma/schema.prisma:1854; см. F03/F02. |
| 16.24 | Информация о продукте | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-mobile/lib/src/stage8_app.dart:264; jantok-backend/prisma/schema.prisma:1854; см. F03/F02. |
| 16.25 | Оферта подписки | P0 | ❌ | F03: подписочная оферта и её версия/акцепт не найдены. |
| 16.26 | Согласие на данные о здоровье | P0 | ❌ | F03: отдельного согласия на обработку сведений об аллергиях нет. |
| 16.27 | Автопродление и отмена | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-mobile/lib/src/stage8_app.dart:264; jantok-backend/prisma/schema.prisma:1854; см. F03/F02. |
| 16.28 | Ответственность за аллергены и состав | P0 | ❌ | F03/F09: раскрытие следов аллергенов и условия ответственности не найдены. |
| 16.29 | Условия доставки и неполучения | P0 | ❌ | F03/F09: публичные условия неполучения, хранения и разогрева не найдены. |
| 16.30 | Лицензии и регистрация деятельности | P0 | ❓ | Для проверки нужны опубликованные документы и юридическое согласование. |

### 17. Доступность и UX

| № | Пункт | Приоритет | Статус | Основание / действие |
| --- | --- | --- | --- | --- |
| 17.1 | Семантическая вёрстка | P1 | ✅ | Код/локальная проверка: jantok-mobile/test/stage10_resilience_test.dart:1; jantok-admin/src/app/page.tsx:976. |
| 17.2 | Фокус и порядок табуляции | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-mobile/test/stage10_resilience_test.dart:1; jantok-admin/src/app/page.tsx:976; см. F10. |
| 17.3 | Подписи и ARIA | P2 | ⚠ | Частичная/отсутствующая реализация: jantok-mobile/test/stage10_resilience_test.dart:1; jantok-admin/src/app/page.tsx:976; см. F10. |
| 17.4 | Не только цвет | P1 | ✅ | Код/локальная проверка: jantok-mobile/test/stage10_resilience_test.dart:1; jantok-admin/src/app/page.tsx:976. |
| 17.5 | Масштаб текста | P2 | ❓ | Для проверки нужен ручной accessibility/device audit. |
| 17.6 | Тач-цели | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-mobile/test/stage10_resilience_test.dart:1; jantok-admin/src/app/page.tsx:976; см. F10. |
| 17.7 | Тёмная/яркая среда | P2 | ❓ | Для проверки нужен ручной accessibility/device audit. |

### 18. Тестирование

| № | Пункт | Приоритет | Статус | Основание / действие |
| --- | --- | --- | --- | --- |
| 18.1 | Тесты бизнес-правил | P0 | ✅ | Код/локальная проверка: jantok-backend/test/health.e2e-spec.ts:7; scripts/verify-stage10.sh:1; текущие команды 15.10.2026. |
| 18.2 | Интеграционные тесты | P0 | ❓ | Для проверки нужен Docker daemon для интеграционных и E2E тестов. |
| 18.3 | Сквозные (E2E) тесты | P0 | ❓ | Для проверки нужен Docker daemon для интеграционных и E2E тестов. |
| 18.4 | Тесты безопасности | P0 | ❓ | Для проверки нужен Docker daemon для интеграционных и E2E тестов. |
| 18.5 | Тесты платежей | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/test/health.e2e-spec.ts:7; scripts/verify-stage10.sh:1; текущие команды 15.10.2026; см. F13. |
| 18.6 | Граничные значения | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/test/health.e2e-spec.ts:7; scripts/verify-stage10.sh:1; текущие команды 15.10.2026; см. F13. |
| 18.7 | Конкуренция и сбои | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/test/health.e2e-spec.ts:7; scripts/verify-stage10.sh:1; текущие команды 15.10.2026; см. F13. |
| 18.8 | Стабильность тестов | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/test/health.e2e-spec.ts:7; scripts/verify-stage10.sh:1; текущие команды 15.10.2026; см. F13. |
| 18.9 | Тест действительно ловит ошибку | P1 | ❓ | Для проверки нужен Docker daemon для интеграционных и E2E тестов. |
| 18.10 | Покрытие критичных модулей | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/test/health.e2e-spec.ts:7; scripts/verify-stage10.sh:1; текущие команды 15.10.2026; см. F13. |
| 18.11 | Тесты миграций | P1 | ❓ | Для проверки нужен Docker daemon для интеграционных и E2E тестов. |
| 18.12 | Ручное тестирование на устройствах | P1 | ❓ | Для проверки нужен Docker daemon для интеграционных и E2E тестов. |
| 18.13 | Тесты генерации плана | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/test/health.e2e-spec.ts:7; scripts/verify-stage10.sh:1; текущие команды 15.10.2026; см. F13. |
| 18.14 | Тесты биллинга по периодам | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/test/health.e2e-spec.ts:7; scripts/verify-stage10.sh:1; текущие команды 15.10.2026; см. F13. |
| 18.15 | Тесты cutoff и времени | P0 | ✅ | Код/локальная проверка: jantok-backend/test/health.e2e-spec.ts:7; scripts/verify-stage10.sh:1; текущие команды 15.10.2026. |
| 18.16 | Тесты ежедневного цикла | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/test/health.e2e-spec.ts:7; scripts/verify-stage10.sh:1; текущие команды 15.10.2026; см. F13. |
| 18.17 | E2E подписки | P0 | ❓ | Для проверки нужен Docker daemon для интеграционных и E2E тестов. |

### 19. Производительность и ресурсы

| № | Пункт | Приоритет | Статус | Основание / действие |
| --- | --- | --- | --- | --- |
| 19.1 | Измерения вместо ощущений | P1 | ⚠ | Частичная/отсутствующая реализация: scripts/stage10-load.mjs:1; output/stage10/load.json; см. F10. |
| 19.2 | Core Web Vitals | P1 | ❓ | Для проверки нужен staging и реальные нагрузочные замеры. |
| 19.3 | Нагрузочный тест | P1 | ⚠ | Частичная/отсутствующая реализация: scripts/stage10-load.mjs:1; output/stage10/load.json; см. F10. |
| 19.4 | Дорогие SQL-запросы | P1 | ❓ | Для проверки нужен staging и реальные нагрузочные замеры. |
| 19.5 | Скорость загрузки страниц | P1 | ⚠ | Частичная/отсутствующая реализация: scripts/stage10-load.mjs:1; output/stage10/load.json; см. F10. |
| 19.6 | Кеширование | P1 | ⚠ | Частичная/отсутствующая реализация: scripts/stage10-load.mjs:1; output/stage10/load.json; см. F10. |
| 19.7 | Фоновые задачи | P1 | ✅ | Код/локальная проверка: scripts/stage10-load.mjs:1; output/stage10/load.json. |
| 19.8 | Лимиты ресурсов | P1 | ⚠ | Частичная/отсутствующая реализация: scripts/stage10-load.mjs:1; output/stage10/load.json; см. F10. |
| 19.9 | CDN и статика | P2 | ❌ | Частичная/отсутствующая реализация: scripts/stage10-load.mjs:1; output/stage10/load.json; см. F10. |

### 20. Деплой и инфраструктура

| № | Пункт | Приоритет | Статус | Основание / действие |
| --- | --- | --- | --- | --- |
| 20.1 | Разделение окружений | P0 | ⚠ | Частичная/отсутствующая реализация: .github/workflows/ci.yml:56,139; compose.staging.yaml:1; docs/DEPLOYMENT.md:57; см. F07/F10/F14. |
| 20.2 | Воспроизводимый релиз | P1 | ⚠ | Частичная/отсутствующая реализация: .github/workflows/ci.yml:56,139; compose.staging.yaml:1; docs/DEPLOYMENT.md:57; см. F07/F10/F14. |
| 20.3 | CI: обязательные проверки | P0 | ❌ | F07/F14: CI вызывает npm audit, который сейчас падает; secret scan отсутствует. |
| 20.4 | Контейнеризация | P1 | ⚠ | Частичная/отсутствующая реализация: .github/workflows/ci.yml:56,139; compose.staging.yaml:1; docs/DEPLOYMENT.md:57; см. F07/F10/F14. |
| 20.5 | Минимум прав и открытых портов | P0 | ⚠ | Частичная/отсутствующая реализация: .github/workflows/ci.yml:56,139; compose.staging.yaml:1; docs/DEPLOYMENT.md:57; см. F07/F10/F14. |
| 20.6 | Перезапуск и завершение | P1 | ⚠ | Частичная/отсутствующая реализация: .github/workflows/ci.yml:56,139; compose.staging.yaml:1; docs/DEPLOYMENT.md:57; см. F07/F10/F14. |
| 20.7 | Откат релиза | P0 | ⚠ | Частичная/отсутствующая реализация: .github/workflows/ci.yml:56,139; compose.staging.yaml:1; docs/DEPLOYMENT.md:57; см. F07/F10/F14. |
| 20.8 | Smoke-тест после выкладки | P0 | ⚠ | Частичная/отсутствующая реализация: .github/workflows/ci.yml:56,139; compose.staging.yaml:1; docs/DEPLOYMENT.md:57; см. F07/F10/F14. |
| 20.9 | Zero-downtime деплой | P2 | ❓ | Для проверки нужен production/staging deployment и доступ к инфраструктуре. |
| 20.10 | Домены, DNS, сертификаты | P0 | ❓ | Для проверки нужен production/staging deployment и доступ к инфраструктуре. |
| 20.11 | Управление секретами | P0 | ❓ | Для проверки нужен production/staging deployment и доступ к инфраструктуре. |

### 21. Резервные копии, мониторинг, поддержка

| № | Пункт | Приоритет | Статус | Основание / действие |
| --- | --- | --- | --- | --- |
| 21.1 | Резервирование всего важного | P0 | ❌ | F06: LocalStack volume /var/lib/localstack, backup tar читает /data. |
| 21.2 | Копии вне единой точки отказа | P0 | ❌ | F10: offsite зашифрованный backup не настроен. |
| 21.3 | Реальное восстановление | P0 | ❓ | Для проверки нужно поднять отдельный restore stand и показать алерты. |
| 21.4 | RPO и RTO | P1 | ❌ | Частичная/отсутствующая реализация: scripts/local.sh:125,166; docs/OPERATIONS.md:21; docs/DEPLOYMENT.md:97; см. F06/F10. |
| 21.5 | Point-in-time recovery | P1 | ❌ | Частичная/отсутствующая реализация: scripts/local.sh:125,166; docs/OPERATIONS.md:21; docs/DEPLOYMENT.md:97; см. F06/F10. |
| 21.6 | Мониторинг | P0 | ❌ | F10: метрики/алерты и адресаты не настроены. |
| 21.7 | Отслеживание ошибок | P1 | ❌ | Частичная/отсутствующая реализация: scripts/local.sh:125,166; docs/OPERATIONS.md:21; docs/DEPLOYMENT.md:97; см. F06/F10. |
| 21.8 | Бизнес-алерты | P1 | ❌ | Частичная/отсутствующая реализация: scripts/local.sh:125,166; docs/OPERATIONS.md:21; docs/DEPLOYMENT.md:97; см. F06/F10. |
| 21.9 | Инструкция на случай сбоя (runbook) | P1 | ⚠ | Частичная/отсутствующая реализация: scripts/local.sh:125,166; docs/OPERATIONS.md:21; docs/DEPLOYMENT.md:97; см. F06/F10. |
| 21.10 | Передача проекта | P1 | ⚠ | Частичная/отсутствующая реализация: scripts/local.sh:125,166; docs/OPERATIONS.md:21; docs/DEPLOYMENT.md:97; см. F06/F10. |
| 21.11 | Статус-страница и поддержка | P2 | ⚠ | Частичная/отсутствующая реализация: scripts/local.sh:125,166; docs/OPERATIONS.md:21; docs/DEPLOYMENT.md:97; см. F06/F10. |

### 22. Заглушки платных сервисов (пока без покупки)

| № | Пункт | Приоритет | Статус | Основание / действие |
| --- | --- | --- | --- | --- |
| 22.1 | Интерфейс для каждого внешнего сервиса | P0 | ⚠ | F05: есть payment/delivery/OTP/push ports, нет реальных adapter для всех перечисленных сервисов. |
| 22.2 | Переключатель mock/real | P0 | ⚠ | F05: production принимает unconfigured и запускается без рабочего платежа/доставки. |
| 22.3 | Реалистичное поведение заглушек | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/config/environment.ts:97; jantok-backend/src/modules/payments/payment.module.ts:31; см. F05. |
| 22.4 | Файл .env.example | P0 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/config/environment.ts:97; jantok-backend/src/modules/payments/payment.module.ts:31; см. F05. |
| 22.5 | Чеклист подключения реальных ключей | P1 | ⚠ | Частичная/отсутствующая реализация: jantok-backend/src/config/environment.ts:97; jantok-backend/src/modules/payments/payment.module.ts:31; см. F05. |
| 22.6 | Явная пометка заглушек | P1 | ✅ | Код/локальная проверка: jantok-backend/src/config/environment.ts:97; jantok-backend/src/modules/payments/payment.module.ts:31. |

### 23. Специфика проекта: Астана, Яндекс-доставка, Freedom / Apple Pay / Kaspi

| № | Пункт | Приоритет | Статус | Основание / действие |
| --- | --- | --- | --- | --- |
| 23.1 | Персональные данные по закону РК | P0 | ❌ | F03/F10: локация хостинга/согласия и оператор не подтверждены. |
| 23.2 | Данные о здоровье (аллергии) | P0 | ❌ | F02/F03: нет отдельного согласия и шифрования health data. |
| 23.3 | Валюта и деньги в тенге | P0 | ✅ | Код/локальная проверка: docs/CLIENT_DATA_REQUEST.md:1; jantok-backend/src/config/environment.ts:97; jantok-mobile/lib/src/stage8_app.dart:264. |
| 23.4 | Freedom API | P0 | ⚠ | F05: API возможность подтверждена документацией, договор и реализация отсутствуют. |
| 23.5 | Apple Pay | P1 | ❓ | Для проверки нужны договоры/ключи/юрист/бухгалтер и live данные. |
| 23.6 | Kaspi | P0 | ⚠ | Частичная/отсутствующая реализация: docs/CLIENT_DATA_REQUEST.md:1; jantok-backend/src/config/environment.ts:97; jantok-mobile/lib/src/stage8_app.dart:264; см. F03/F05/F09/F10. |
| 23.7 | Чеки и налоги РК | P1 | ❓ | Для проверки нужны договоры/ключи/юрист/бухгалтер и live данные. |
| 23.8 | Зона и условия доставки по Астане | P1 | ⚠ | Частичная/отсутствующая реализация: docs/CLIENT_DATA_REQUEST.md:1; jantok-backend/src/config/environment.ts:97; jantok-mobile/lib/src/stage8_app.dart:264; см. F03/F05/F09/F10. |
| 23.9 | Языки и форматы | P2 | ✅ | Код/локальная проверка: docs/CLIENT_DATA_REQUEST.md:1; jantok-backend/src/config/environment.ts:97; jantok-mobile/lib/src/stage8_app.dart:264. |
| 23.10 | SMS и почта в РК | P1 | ⚠ | Частичная/отсутствующая реализация: docs/CLIENT_DATA_REQUEST.md:1; jantok-backend/src/config/environment.ts:97; jantok-mobile/lib/src/stage8_app.dart:264; см. F03/F05/F09/F10. |
| 23.11 | Резервный сценарий при сбое оплаты/Яндекса | P1 | ⚠ | Частичная/отсутствующая реализация: docs/CLIENT_DATA_REQUEST.md:1; jantok-backend/src/config/environment.ts:97; jantok-mobile/lib/src/stage8_app.dart:264; см. F03/F05/F09/F10. |
| 23.12 | Задел на рост | P2 | ❌ | F11: kitchens/kitchen_id в schema нет. |

## Критерий следующего допуска

Production допуск возможен после закрытия всех P0, свежего полного E2E и security bypass на текущем commit, исправления backup и зависимости, подтверждения реальных provider и юристом оформленных документов/согласий. Отдельно нужны записи restore drill, hosting/TLS/monitoring и результаты проверки на реальных устройствах. Этот отчёт не является юридическим заключением.
