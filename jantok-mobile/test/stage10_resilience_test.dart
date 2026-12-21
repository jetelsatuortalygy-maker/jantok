import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jantok/l10n/app_localizations.dart';
import 'package:jantok/src/api.dart';
import 'package:jantok/src/app.dart' as legacy;
import 'package:jantok/src/design_system.dart';
import 'package:jantok/src/stage8_app.dart';

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  Future<void> pumpLogin(
    WidgetTester tester, {
    Locale locale = const Locale('kk'),
    Size size = const Size(320, 568),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          legacy.apiProvider.overrideWithValue(OfflineApiClient()),
          legacy.authProvider.overrideWith(TestAuthController.new),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: JantokTheme.light(),
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          home: const LoginScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
  }

  for (final locale in const [Locale('kk'), Locale('ru'), Locale('en')]) {
    testWidgets('${locale.languageCode} renders on a 320px screen', (
      tester,
    ) async {
      await pumpLogin(tester, locale: locale);
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(CompactLanguagePicker), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  Future<void> scrollTo(WidgetTester tester, Finder target) async {
    await tester.scrollUntilVisible(
      target,
      80,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(target);
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('keyboard does not overflow the small-screen login flow', (
    tester,
  ) async {
    await pumpLogin(tester);
    final phone = find.widgetWithText(TextField, 'Телефон');
    await scrollTo(tester, phone);
    await tester.tap(phone);
    await tester.showKeyboard(phone);
    await tester.enterText(phone, '+77000000001');
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('offline OTP failure is visible and keeps the form usable', (
    tester,
  ) async {
    await pumpLogin(tester, size: const Size(320, 1300));
    final registerButton = find.text('Аккаунт ашу');
    await tester.scrollUntilVisible(
      registerButton,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(registerButton);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(
      find.widgetWithText(TextField, 'Телефон'),
      '+77000000001',
    );
    final nextButton = find.text('Жалғастыру');
    await tester.ensureVisible(nextButton);
    await tester.tap(nextButton);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(find.widgetWithText(TextField, 'Аты'), 'Тест');
    await tester.enterText(find.widgetWithText(TextField, 'Тегі'), 'Қолданушы');
    await tester.enterText(
      find.widgetWithText(TextField, 'Құпиясөз · кемінде 8 таңба'),
      'Jantok123!',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Құпиясөзді қайталаңыз'),
      'Jantok123!',
    );
    final consent = find.byType(Checkbox);
    await tester.ensureVisible(consent);
    await tester.tap(consent);
    await tester.pump();
    final sendCode = find.text('Код алу');
    await tester.scrollUntilVisible(
      sendCode,
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(sendCode);
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      find.text('Желіге қосылмады. Байланысты тексеріп, қайталаңыз.'),
      findsOneWidget,
    );
    expect(find.widgetWithText(TextField, 'Аты'), findsOneWidget);
    expect(
      find.widgetWithText(TextField, 'Құпиясөз · кемінде 8 таңба'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}

class OfflineApiClient extends ApiClient {
  OfflineApiClient() : super(const FlutterSecureStorage());

  @override
  Future<String> deviceId() async => 'stage10-offline-device';

  @override
  Future<Map<String, dynamic>> call(
    String method,
    String path, {
    Object? body,
    bool authenticated = true,
  }) async {
    throw ApiException('OFFLINE', 'Желі жоқ — кейін қайталап көріңіз');
  }
}

class TestAuthController extends legacy.AuthController {
  @override
  Future<bool> build() async => false;
}
