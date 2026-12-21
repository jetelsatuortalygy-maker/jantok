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

class _Api extends ApiClient {
  _Api() : super(const FlutterSecureStorage());
  final calls = <(String, bool)>[];
  @override
  Future<Map<String, dynamic>> call(
    String method,
    String path, {
    Object? body,
    bool authenticated = true,
  }) async {
    calls.add((path, authenticated));
    return {
      'serviceDays': 30,
      'prices': {
        'adultMonthlyKzt': 70000,
        'teenMonthlyKzt': 45000,
        'childMonthlyKzt': 45000,
        'infantMonthlyKzt': 45000,
        'secondMemberDiscountBps': 0,
        'thirdPlusDiscountBps': 0,
      },
      'programs': [
        {'code': 'BALANCED', 'title': 'Сбалансированное', 'description': 'd1'},
        {'code': 'LIGHT', 'title': 'Лёгкое', 'description': 'd2'},
        {'code': 'HEARTY', 'title': 'Сытное', 'description': 'd3'},
      ],
      'meals': [
        {
          'mealType': 'BREAKFAST',
          'name': 'Гречка с грушей',
          'description': null,
          'caloriesKcal': 295,
          'photoUrl': null,
          'ingredients': ['Гречка', 'Груша'],
          'allergens': <String>[],
        },
        {
          'mealType': 'DINNER',
          'name': 'Треска с картофелем',
          'description': null,
          'caloriesKcal': 420,
          'photoUrl': null,
        },
      ],
    };
  }
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('a guest sees prices and the menu without signing in', (
    tester,
  ) async {
    final api = _Api();
    tester.view
      ..physicalSize = const Size(1440, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [legacy.apiProvider.overrideWithValue(api)],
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
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: const MainShell(guest: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(api.calls, contains(('/public/catalog?locale=ru', false)));
    expect(find.text(formatKzt(70000)), findsOneWidget);
    expect(find.text(formatKzt(45000)), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('main-nav-1')));
    await tester.pumpAndSettle();
    expect(find.text('Гречка с грушей'), findsOneWidget);
    expect(find.text('Треска с картофелем'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Ужины'));
    await tester.pumpAndSettle();
    expect(find.text('Гречка с грушей'), findsNothing);
    await tester.tap(find.text('Треска с картофелем'));
    await tester.pumpAndSettle();
    expect(find.textContaining('420'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
