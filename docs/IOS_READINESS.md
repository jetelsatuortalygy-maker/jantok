# Готовность iOS

Проверено 2026-10-20 на Mac владельца.

## Что доступно сейчас

- Xcode 26.6, CocoaPods 1.16.2 и Flutter toolchain установлены.
- Исходники iOS находятся в `jantok-mobile/ios/`.
- Flutter web preview собран с HTTPS API `https://preview.example.kz/api/v1` и размещён по адресу `https://preview.example.kz/mobile/`. Он открывается в браузере при размере экрана iPhone; тестовые входы работают с backend.
- Android preview APK находится на Desktop, отдельно от iOS.

## Что мешает нативной установке на iPhone

Команда `flutter build ios --simulator --debug` остановилась в `xcodebuild`: компонент платформы iOS 26.5 не установлен (`iOS 26.5 is not installed`). Xcode предлагает установить его через **Settings → Components**. Установленные runtimes симулятора 26.1, 26.2 и 26.4 не заменяют этот компонент. Свободного места при проверке было около 3.3 GiB, поэтому сначала нужно освободить место для загрузки компонента.

Физический iPhone сейчас не доступен Mac для сборки. В системе нет действующего сертификата подписи (`security find-identity -v -p codesigning` показывает 0 identities); у проекта не настроена `DEVELOPMENT_TEAM`. Поэтому подписанный IPA и установка на реальный iPhone пока не подтверждены.

## Следующие шаги для нативного приложения

1. Освободить место и установить iOS 26.5 platform component в Xcode → Settings → Components.
2. Подключить разблокированный iPhone кабелем или по одной сети, включить Developer Mode и подтвердить доверие Mac.
3. Войти в Apple Account в Xcode → Settings → Accounts; выбрать команду в `Runner` → Signing & Capabilities и настроить development signing. Для распространения вне собственного устройства понадобится подходящий способ дистрибуции Apple.
4. Собрать и запустить preview на устройстве:

   ```bash
   cd /Users/balgynyerlanqyzy/Desktop/jantok/jantok-mobile
   flutter devices
   flutter run -d <IOS_DEVICE_ID> \
     --dart-define=APP_ENV=dev \
     --dart-define=API_BASE_URL=https://preview.example.kz/api/v1
   ```

5. Проверить OTP/пароль, deep links, доступ к фото и восстановление сессии на устройстве. Затем готовить подписанный архив или TestFlight для распространения.

Секретные ключи Apple, сертификаты и provisioning profiles не хранить в репозитории или Flutter bundle.
