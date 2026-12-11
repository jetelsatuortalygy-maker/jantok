import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jantok/l10n/app_localizations.dart';
import 'package:jantok/src/api.dart';
import 'package:jantok/src/app.dart' as legacy;
import 'package:jantok/src/design_system.dart';
import 'package:jantok/src/meal_plan_screens.dart';

final _nutrition = {
  'weightGrams': 300,
  'caloriesKcal': 450,
  'proteinGrams': 25,
  'fatGrams': 15,
  'carbGrams': 45,
};
final _members = [
  {'id': 'alia', 'firstName': 'Алия', 'foodPreferences': []},
  {'id': 'amir', 'firstName': 'Амир', 'foodPreferences': []},
];
Map<String, dynamic> _meal(String id) => {
  'id': id,
  'code': id,
  'photoUrl': '',
  'translations': [
    for (final lang in ['ru', 'kk', 'en'])
      {
        'locale': lang,
        'name': id == 'unsafe'
            ? 'Запрещённое блюдо'
            : id == 'alia-meal'
            ? 'Гречка с грушей'
            : 'Каша с бананом',
        'description': 'Нежная каша с фруктами',
      },
  ],
  'ingredients': [
    {
      'ingredientId': 'pear',
      'ingredient': {
        'nameRu': 'Груша',
        'nameKk': 'Алмұрт',
        'nameEn': 'Pear',
        'allergens': [],
      },
    },
  ],
  'allergenRisks': [],
  'portions': [
    {'code': 'STANDARD', 'nutrition': _nutrition},
  ],
  ..._nutrition,
};
final _options = [
  {
    'mealId': 'unsafe',
    'mealType': 'BREAKFAST',
    'meal': _meal('unsafe'),
    'memberSafety': [
      for (final person in _members) {'memberId': person['id'], 'safe': false},
    ],
  },
  for (final member in _members)
    for (final type in ['BREAKFAST', 'LUNCH', 'DINNER'])
      {
        'mealId': '${member['id']}-meal',
        'mealType': type,
        'meal': _meal('${member['id']}-meal'),
        'memberSafety': [
          for (final person in _members)
            {'memberId': person['id'], 'safe': true},
        ],
      },
];

class _Api extends ApiClient {
  _Api() : super(const FlutterSecureStorage());
  String? selectionPath;
  Object? selectionBody;
  @override
  Future<Object?> callObject(
    String method,
    String path, {
    Object? body,
    bool authenticated = true,
    bool retryAuthentication = true,
  }) async {
    if (path == '/subscriptions/current') return {};
    return call(method, path, body: body, authenticated: authenticated);
  }

  @override
  Future<Map<String, dynamic>> call(
    String method,
    String path, {
    Object? body,
    bool authenticated = true,
  }) async {
    if (method == 'POST' && path.endsWith('/meal-selections')) {
      selectionPath = path;
      selectionBody = body;
      return {'status': 'SAFE'};
    }
    if (path == '/household') return {'members': _members};
    if (path.startsWith('/menu')) {
      return {
        'days': [
          {
            'serviceDate': '2026-11-07',
            'options': _options,
            'selections': [
              for (final member in _members)
                for (final type in ['BREAKFAST', 'LUNCH', 'DINNER'])
                  {
                    'memberId': member['id'],
                    'mealId': '${member['id']}-meal',
                    'mealType': type,
                    'meal': _meal('${member['id']}-meal'),
                    'status': 'SAFE',
                    'recipeSnapshot': {'portion': 'STANDARD'},
                    'nutritionSnapshot': _nutrition,
                  },
            ],
          },
        ],
      };
    }
    return {};
  }
}

void main() {
  Future<void> pump(
    WidgetTester tester,
    Widget screen, {
    Locale locale = const Locale('ru'),
    double width = 320,
    double textScale = 1,
    _Api? api,
  }) async {
    await tester.binding.setSurfaceSize(Size(width, 844));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [legacy.apiProvider.overrideWithValue(api ?? _Api())],
        child: MaterialApp(
          theme: JantokTheme.light(),
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Scaffold(body: screen),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'selected member controls the actual meals, not the first menu option',
    (tester) async {
      await pump(tester, const PersonalizedMenuScreen());
      expect(tester.takeException(), isNull);
      expect(find.text('Гречка с грушей'), findsWidgets);
      await tester.tap(find.text('Амир'));
      await tester.pumpAndSettle();
      expect(find.text('Каша с бананом'), findsWidgets);
      expect(find.text('Гречка с грушей'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.binding.setSurfaceSize(null);
    },
  );
  testWidgets(
    'replacement filters unsafe meals and submits the chosen member and date',
    (tester) async {
      final api = _Api();
      await pump(tester, const PersonalizedMenuScreen(), api: api, width: 390);
      await tester.ensureVisible(find.text('Заменить').first);
      await tester.tap(find.text('Заменить').first);
      await tester.pumpAndSettle();
      expect(find.text('Выберите замену'), findsOneWidget);
      expect(find.text('Запрещённое блюдо'), findsNothing);
      await tester.tap(find.text('Каша с бананом'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Выбрать это блюдо'),
        350,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.ensureVisible(find.text('Выбрать это блюдо'));
      await tester.tap(find.text('Выбрать это блюдо'));
      await tester.pumpAndSettle();
      expect(api.selectionPath, '/members/alia/meal-selections');
      expect(api.selectionBody, containsPair('mealId', 'amir-meal'));
      expect(api.selectionBody, containsPair('serviceDate', '2026-11-07'));
      expect(api.selectionBody, containsPair('mealType', 'BREAKFAST'));
      expect(api.selectionBody, containsPair('portion', 'STANDARD'));
      expect(tester.takeException(), isNull);
      await tester.binding.setSurfaceSize(null);
    },
  );
  for (final language in ['ru', 'kk', 'en']) {
    testWidgets('home and detail fit narrow screens in $language', (
      tester,
    ) async {
      await pump(
        tester,
        const PersonalizedHomeScreen(),
        locale: Locale(language),
        textScale: 1.25,
      );
      expect(tester.takeException(), isNull);
      await tester.drag(find.byType(ListView).first, const Offset(0, -550));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await pump(
        tester,
        PersonalizedMealDetailsScreen(
          option: _options[1],
          member: _members.first,
          serviceDate: '2026-11-07',
          replacing: true,
        ),
        locale: Locale(language),
        textScale: 1.25,
      );
      await tester.drag(find.byType(ListView).first, const Offset(0, -800));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.binding.setSurfaceSize(null);
    });
  }
}
