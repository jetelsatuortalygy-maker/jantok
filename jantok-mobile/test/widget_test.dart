import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:jantok/src/app.dart' hide JantokApp;
import 'package:jantok/src/stage8_app.dart';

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
  testWidgets('shows login when there is no persisted session', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith(TestAuthController.new),
          onboardingProvider.overrideWith(TestOnboardingController.new),
          localeProvider.overrideWith(TestLocaleController.new),
        ],
        child: const JantokApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Қайта келгеніңізге қуаныштымыз'), findsOneWidget);
    expect(find.text('Кіру'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('Аккаунт құру'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Аккаунт құру'), findsOneWidget);
  });

  testWidgets('switches kk to en without restarting the app', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith(TestAuthController.new),
          onboardingProvider.overrideWith(TestPendingOnboardingController.new),
          localeProvider.overrideWith(TestSwitchableLocaleController.new),
        ],
        child: const JantokApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Қамқорлық дәмді\nастан басталады'), findsOneWidget);
    await tester.tap(find.byType(CompactLanguagePicker));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.text('Good food.\nA little more care.'), findsOneWidget);
  });
}

class TestAuthController extends AuthController {
  @override
  Future<bool> build() async => false;
}

class TestOnboardingController extends OnboardingController {
  @override
  Future<bool> build() async => true;
}

class TestLocaleController extends LocaleController {
  @override
  Future<Locale> build() async => const Locale('kk');
}

class TestPendingOnboardingController extends OnboardingController {
  @override
  Future<bool> build() async => false;
}

class TestSwitchableLocaleController extends LocaleController {
  @override
  Future<Locale> build() async => const Locale('kk');

  @override
  Future<void> select(String code) async {
    state = AsyncData(Locale(code));
  }
}
