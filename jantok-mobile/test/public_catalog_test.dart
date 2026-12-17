import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jantok/l10n/app_localizations.dart';
import 'package:jantok/src/api.dart';
import 'package:jantok/src/app.dart' as legacy;
import 'package:jantok/src/design_system.dart';
import 'package:jantok/src/public_catalog_screen.dart';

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
        'adultMonthlyKzt': 150000,
        'teenMonthlyKzt': 120000,
        'childMonthlyKzt': 90000,
        'infantMonthlyKzt': 60000,
        'secondMemberDiscountBps': 500,
        'thirdPlusDiscountBps': 1000,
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
        },
      ],
    };
  }
}

void main() {
  testWidgets('shows programs, prices and meals without signing in', (
    tester,
  ) async {
    final api = _Api();
    var started = false;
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
          home: PublicCatalogScreen(onStart: () => started = true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(api.calls.single, ('/public/catalog?locale=ru', false));
    expect(find.text('Сбалансированное'), findsOneWidget);
    expect(find.text('Лёгкое'), findsOneWidget);
    expect(find.text('Сытное'), findsOneWidget);
    expect(find.text('Цена за 30 дней'), findsOneWidget);
    expect(find.text('150\u00a0000\u00a0₸'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Гречка с грушей'), 200);
    await tester.scrollUntilVisible(find.text('Подобрать меню для семьи'), 200);
    await tester.tap(find.text('Подобрать меню для семьи'));
    expect(started, isTrue);
  });
}
