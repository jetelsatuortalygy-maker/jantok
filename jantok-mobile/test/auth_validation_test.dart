import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jantok/src/app.dart' as legacy;
import 'package:jantok/src/stage8_app.dart';

class _Auth extends legacy.AuthController {
  @override
  Future<bool> build() async => false;
}

class _Onboarding extends OnboardingController {
  @override
  Future<bool> build() async => true;
}

class _Locale extends LocaleController {
  _Locale(this.code);
  final String code;
  @override
  Future<Locale> build() async => Locale(code);
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    binding.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
  });
  tearDown(
    () => binding.platformDispatcher.clearAccessibilityFeaturesTestValue(),
  );
  for (final code in ['ru', 'kk', 'en']) {
    testWidgets('empty phone shows localized guidance before login in $code', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(390, 1400)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            legacy.authProvider.overrideWith(_Auth.new),
            onboardingProvider.overrideWith(_Onboarding.new),
            localeProvider.overrideWith(() => _Locale(code)),
          ],
          child: const JantokApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('main-nav-3')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(OutlinedButton, switch (code) {
          'ru' => 'Войти',
          'kk' => 'Кіру',
          _ => 'Sign in',
        }),
      );
      await tester.pumpAndSettle();
      final button = find.byType(FilledButton);
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(
        find.text(switch (code) {
          'ru' => 'Укажите номер с кодом страны, например +77001234567.',
          'kk' => 'Ел коды бар нөмірді енгізіңіз, мысалы +77001234567.',
          _ =>
            'Enter a phone number with country code, for example +77001234567.',
        }),
        findsOneWidget,
      );
      expect(find.text('Phone must be a valid number'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
