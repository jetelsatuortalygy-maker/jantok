import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jantok/l10n/app_localizations.dart';
import 'package:jantok/src/api.dart';
import 'package:jantok/src/app.dart' as legacy;
import 'package:jantok/src/onboarding_flow.dart';
import 'package:jantok/src/stage8_app.dart' as stage;

const memberId = '81000000-0000-4000-8000-000000000001';
const milkId = '82000000-0000-4000-8000-000000000001';

class TestLocale extends stage.LocaleController {
  @override
  Future<Locale> build() async => const Locale('ru');
}

class OnboardingApi extends ApiClient {
  OnboardingApi({this.step, this.conflict = false})
    : super(const FlutterSecureStorage());
  final int? step;
  bool conflict;
  int draftVersion = 1, writes = 0, confirmations = 0;
  final savedBodies = <Map<String, dynamic>>[];
  String? deletedPath;
  Map<String, dynamic> get answer => {
    'biologicalSex': 'UNSPECIFIED',
    'heightCm': '172',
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
    'preferences': <Map<String, dynamic>>[],
    'notes': '',
  };
  Map<String, dynamic> get member => {
    'id': memberId,
    'firstName': 'Алия',
    'birthDate': '1995-01-01',
    'version': 3,
    'profile': {...answer, 'questionnaireCompletedAt': '2026-11-05T00:00:00Z'},
    'allergies': [],
    'sports': [],
    'foodPreferences': [],
  };
  @override
  Future<Map<String, dynamic>> call(
    String method,
    String path, {
    Object? body,
    bool authenticated = true,
  }) async {
    if (path == '/household') {
      return {
        'id': 'household',
        'members': deletedPath == null ? [member] : [],
      };
    }
    if (path == '/catalogs/questionnaire') {
      return {
        'allergens': [
          {
            'id': milkId,
            'code': 'MILK',
            'nameRu': 'Молоко',
            'nameKk': 'Сүт',
            'nameEn': 'Milk',
          },
        ],
        'ingredients': [],
        'activityLevels': [],
        'dietTypes': [],
        'sportTypes': [],
      };
    }
    if (path.startsWith('/catalogs/allergy-search')) {
      return {
        'matches': [
          {'id': milkId, 'code': 'MILK', 'nameRu': 'Молоко'},
        ],
        'segments': [
          {
            'text': 'молоко',
            'codes': ['MILK'],
            'exact': true,
          },
          {'text': 'личи', 'codes': [], 'exact': false},
        ],
        'requiresConfirmation': true,
        'unresolvedText': 'личи',
      };
    }
    if (path == '/household/onboarding-draft') {
      if (method == 'GET') {
        return {
          'version': draftVersion,
          'payload': step == null
              ? {}
              : {
                  'phase': 'questions',
                  'memberIndex': 0,
                  'stepIndex': step,
                  'answers': {memberId: answer},
                },
        };
      }
      writes++;
      if (conflict) {
        conflict = false;
        draftVersion++;
        throw ApiException('DRAFT_VERSION_CONFLICT', 'Conflict');
      }
      final data = jsonDecode(jsonEncode(body)) as Map<String, dynamic>;
      if (data['expectedVersion'] != draftVersion) {
        throw StateError('Stale draft was written');
      }
      savedBodies.add(data);
      return {'version': ++draftVersion};
    }
    if (method == 'DELETE' && path.startsWith('/household/members/')) {
      deletedPath = path;
      return {'deleted': true};
    }
    if (path.endsWith('/questionnaire')) {
      return member['profile'] as Map<String, dynamic>;
    }
    if (path == '/subscriptions/options') {
      return {'earliestStartDate': '2026-11-08'};
    }
    if (path.endsWith('/recommendations/confirm')) {
      confirmations++;
      return {'confirmed': true, 'recommendationId': 'rec1'};
    }
    if (path.endsWith('/recommendations')) {
      return {
        'id': 'rec1',
        'inputSnapshot': {'requiresPreferenceConfirmation': true},
        'menuProposal': [
          {
            'date': '2026-11-08',
            'meals': [
              for (final type in ['BREAKFAST', 'LUNCH', 'DINNER'])
                {
                  'mealType': type,
                  'nameRu': 'Рис с овощами',
                  'nutrition': {'caloriesKcal': 400},
                  'ingredients': [
                    {'nameRu': 'Рис'},
                    {'nameRu': 'Морковь'},
                  ],
                  'requiresPreferenceConfirmation': true,
                },
            ],
          },
        ],
      };
    }
    throw StateError('Unexpected API call: $method $path');
  }
}

Future<void> pumpFlow(
  WidgetTester tester,
  OnboardingApi api, {
  String language = 'ru',
  Size size = const Size(390, 844),
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        legacy.apiProvider.overrideWithValue(api),
        stage.localeProvider.overrideWith(TestLocale.new),
      ],
      child: MaterialApp(
        locale: Locale(language),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: const FamilySetupFlow(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final language in ['ru', 'kk', 'en']) {
    testWidgets('family saved profile renders at 320px in $language', (
      tester,
    ) async {
      await pumpFlow(
        tester,
        OnboardingApi(),
        language: language,
        size: const Size(320, 568),
      );
      await tester.scrollUntilVisible(
        find.text('Алия'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Алия'), findsOneWidget);
      expect(
        find.text(switch (language) {
          'kk' => 'Сауалнама сақталды',
          'en' => 'Profile saved',
          _ => 'Анкета сохранена',
        }),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets(
    'draft conflict cannot overwrite a newer draft and offers explicit reload',
    (tester) async {
      final api = OnboardingApi(step: 0, conflict: true);
      await pumpFlow(tester, api);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Рост, см'),
        '181',
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      expect(api.writes, 1);
      final continueButton = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Продолжить'),
      );
      expect(continueButton.onPressed, isNull);
      final reload = find.text('Загрузить сохранённые ответы');
      await tester.ensureVisible(reload);
      await tester.tap(reload);
      await tester.pumpAndSettle();
      expect(find.text('172'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Рост, см'),
        '175',
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      expect(api.savedBodies.last['expectedVersion'], 2);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'allergy search confirms canonical ids and preserves unknown segments for review',
    (tester) async {
      final api = OnboardingApi(step: 4);
      await pumpFlow(tester, api);
      final search = find.text('Найти по названию или описать');
      await tester.ensureVisible(search);
      await tester.tap(search);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'молоко, личи');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.tap(find.text('Найти'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Применить выбранные'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      final payload = api.savedBodies.last['payload'] as Map;
      final saved = payload['answers'][memberId] as Map;
      expect(saved['allergies'], contains(equals({'allergenId': milkId})));
      expect(saved['allergies'], contains(equals({'freeText': 'личи'})));
      expect(saved['allergyDeclarationStatus'], 'DECLARED');
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'nested preference-confirmation snapshot blocks checkout until server confirmation',
    (tester) async {
      final api = OnboardingApi(step: 8);
      await pumpFlow(tester, api);
      await tester.tap(find.text('Подобрать рацион'));
      await tester.pumpAndSettle();
      expect(find.text('Ваш рацион готов'), findsOneWidget);
      final checkout = find.widgetWithText(
        FilledButton,
        'Перейти к оформлению',
      );
      expect(tester.widget<FilledButton>(checkout).onPressed, isNull);
      await tester.ensureVisible(find.text('Подтвердить этот вариант'));
      await tester.tap(find.text('Подтвердить этот вариант'));
      await tester.pumpAndSettle();
      expect(api.confirmations, 1);
      expect(tester.widget<FilledButton>(checkout).onPressed, isNotNull);
      expect(find.text('Состав: Рис, Морковь'), findsNWidgets(3));
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'member removal requires confirmation and sends current version',
    (tester) async {
      final api = OnboardingApi();
      await pumpFlow(tester, api);
      await tester.ensureVisible(find.byTooltip('Удалить'));
      await tester.tap(find.byTooltip('Удалить'));
      await tester.pumpAndSettle();
      expect(api.deletedPath, isNull);
      await tester.tap(find.widgetWithText(FilledButton, 'Удалить'));
      await tester.pumpAndSettle();
      expect(api.deletedPath, '/household/members/$memberId?version=3');
      expect(find.text('Алия'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
