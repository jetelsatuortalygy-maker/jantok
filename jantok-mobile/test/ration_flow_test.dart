import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jantok/l10n/app_localizations.dart';
import 'package:jantok/src/api.dart';
import 'package:jantok/src/app.dart' as legacy;
import 'package:jantok/src/design_system.dart';
import 'package:jantok/src/onboarding_flow.dart';
import 'package:jantok/src/orbit_loader.dart';
import 'package:jantok/src/ration.dart';
import 'package:jantok/src/stage8_app.dart';

const _milk = {'id': 'milk', 'code': 'MILK', 'nameRu': 'Молоко'};

const _answers = <String, dynamic>{
  'birthDate': '1995-01-01',
  'biologicalSex': 'UNSPECIFIED',
  'heightCm': '172,5',
  'weightKg': '68',
  'goal': 'MAINTAIN',
  'activityLevelId': 'activity',
  'sportIntensity': 'NONE',
  'sportHoursPerWeek': '0',
  'sportTypeIds': <String>[],
  'dietTypeId': 'diet',
  'portionPreference': 'RECOMMENDED',
  'allergyDeclarationStatus': 'NONE',
  'allergies': <Map<String, dynamic>>[],
  'notes': '',
};

class _Api extends ApiClient {
  _Api() : super(const FlutterSecureStorage());
  final sent = <(String, bool, Object?)>[];

  @override
  Future<String> deviceId() async => 'device';

  @override
  Future<Map<String, dynamic>> call(
    String method,
    String path, {
    Object? body,
    bool authenticated = true,
  }) async {
    sent.add(('$method $path', authenticated, body));
    if (path == '/catalogs/questionnaire') {
      return {
        'allergens': [_milk],
        'activityLevels': [
          {'id': 'activity', 'nameRu': 'Умеренная'},
        ],
        'dietTypes': [
          {'id': 'diet', 'code': 'BALANCED', 'nameRu': 'Сбалансированное'},
        ],
        'sportTypes': <dynamic>[],
        'ingredients': <dynamic>[],
      };
    }
    if (path.startsWith('/catalogs/allergy-search')) {
      return {
        'matches': [_milk],
        'segments': [
          {
            'text': 'молоко',
            'codes': ['MILK'],
            'exact': true,
          },
          {'text': 'личи', 'codes': <String>[], 'exact': false},
        ],
        'requiresConfirmation': true,
        'unresolvedText': 'личи',
      };
    }
    if (path == '/public/plan') {
      final minor = '${(body! as Map)['birthDate']}'.startsWith('201');
      return {
        'ageGroup': minor ? 'AGE_13_17' : 'AGE_18_PLUS',
        'caloriesKcal': 2100,
        'serviceStartDate': '2099-01-01',
        'menuProposal': [
          {
            'date': '2099-01-01',
            'meals': [
              {'mealType': 'LUNCH', 'nameRu': 'Кеспе с курицей'},
            ],
          },
        ],
      };
    }
    if (path.startsWith('/public/catalog')) {
      return {
        'serviceDays': 30,
        'prices': {'adultMonthlyKzt': 70000, 'teenMonthlyKzt': 45000},
        'meals': <dynamic>[],
      };
    }
    return {};
  }
}

class _Guest extends legacy.AuthController {
  @override
  Future<bool> build() async => false;
}

class _Draft extends RationController {
  _Draft(this.initial);
  final Map<String, dynamic>? initial;
  @override
  Future<Map<String, dynamic>?> build() async => initial;
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  Future<ProviderContainer> pump(
    WidgetTester tester,
    _Api api, {
    required Widget home,
    Map<String, dynamic>? draft,
    bool still = true,
  }) async {
    tester.view
      ..physicalSize = const Size(390, 1500)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [
        legacy.apiProvider.overrideWithValue(api),
        legacy.authProvider.overrideWith(_Guest.new),
        rationProvider.overrideWith(() => _Draft(draft)),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: JantokTheme.light(),
          locale: const Locale('ru'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: still),
            child: child!,
          ),
          home: home,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(text).first);
    await tester.pumpAndSettle();
  }

  for (final (birth, price) in [
    ('1995-01-01', formatKzt(70000)),
    ('2012-01-01', formatKzt(45000)),
  ]) {
    testWidgets('a guest born $birth gets a plan and pays $price', (
      tester,
    ) async {
      final api = _Api();
      final container = await pump(
        tester,
        api,
        home: const MainShell(guest: true),
        draft: {
          'answers': {..._answers, 'birthDate': birth},
          'step': 6,
        },
      );
      await tap(tester, 'Собрать рацион');
      expect(find.text('Всё верно?'), findsOneWidget);
      await tap(tester, 'Собрать рацион');
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();

      expect(find.text('Ваш рацион готов'), findsOneWidget);
      expect(find.text('Кеспе с курицей'), findsOneWidget);
      expect(find.text(price), findsOneWidget);
      final (_, authenticated, body) = api.sent.firstWhere(
        (call) => call.$1 == 'POST /public/plan',
      );
      expect(authenticated, isFalse);
      expect(body, containsPair('heightCm', 172.5));
      expect(body, containsPair('birthDate', birth));
      // Nothing asked for an account on the way.
      expect(api.sent.every((call) => !call.$1.contains('/auth/')), isTrue);
      expect(container.read(rationProvider).value?['plan'], isNotNull);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('allergy search keeps unknown words for a specialist', (
    tester,
  ) async {
    final container = await pump(
      tester,
      _Api(),
      home: const MainShell(guest: true),
      draft: {
        'answers': {..._answers, 'allergyDeclarationStatus': 'NOT_ANSWERED'},
        'step': 4,
      },
    );
    await tap(tester, 'Собрать рацион');
    await tap(tester, 'Другая аллергия');
    await tester.enterText(find.byType(TextField).last, 'молоко, личи');
    await tap(tester, 'Найти');
    await tap(tester, 'Добавить');
    await tap(tester, 'Продолжить');
    final saved = container.read(rationProvider).value!['answers'] as Map;
    expect(saved['allergyDeclarationStatus'], 'DECLARED');
    expect(saved['allergies'], [
      {'allergenId': 'milk'},
      {'freeText': 'личи'},
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('registering for a child needs the consent of a parent', (
    tester,
  ) async {
    final api = _Api();
    await pump(
      tester,
      api,
      home: const NewAuthScreen(register: true),
      draft: {
        'answers': {..._answers, 'birthDate': '2012-01-01'},
        'step': 6,
      },
    );
    await tester.enterText(find.byType(TextField).first, '+77001234567');
    await tap(tester, 'Продолжить');
    for (final (label, value) in [
      ('Имя', 'Дана'),
      ('Фамилия', 'Серикова'),
      ('Пароль · от 8 символов', 'Password123'),
      ('Повторите пароль', 'Password123'),
    ]) {
      await tester.enterText(find.widgetWithText(TextField, label), value);
    }
    expect(find.byType(Checkbox), findsNWidgets(2));
    await tester.ensureVisible(find.byType(Checkbox).first);
    await tester.tap(find.byType(Checkbox).first);
    await tap(tester, 'Получить код');
    expect(find.textContaining('нужно согласие родителя'), findsOneWidget);
    expect(api.sent.where((call) => call.$1.contains('/auth/')), isEmpty);
    await tester.ensureVisible(find.byType(Checkbox).last);
    await tester.tap(find.byType(Checkbox).last);
    await tap(tester, 'Получить код');
    expect(
      api.sent.where((call) => call.$1 == 'POST /auth/otp/request'),
      hasLength(1),
    );
    expect(find.text('Введите код из СМС'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the loading ring spins until it is removed', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('ru'),
        home: Scaffold(body: OrbitLoader()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.hasRunningAnimations, isTrue);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    expect(tester.hasRunningAnimations, isFalse);
  });
}
