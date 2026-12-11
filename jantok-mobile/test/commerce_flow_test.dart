import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jantok/l10n/app_localizations.dart';
import 'package:jantok/src/api.dart';
import 'package:jantok/src/app.dart' as legacy;
import 'package:jantok/src/commerce_screens.dart';
import 'package:jantok/src/design_system.dart';

class CommerceApi extends ApiClient {
  CommerceApi() : super(const FlutterSecureStorage());
  final payments = <Map<String, dynamic>>[];
  @override
  Future<Map<String, dynamic>> call(
    String method,
    String path, {
    Object? body,
    bool authenticated = true,
  }) async {
    if (path == '/household') {
      return {
        'members': [
          {'id': 'member', 'firstName': 'Аружан'},
        ],
        'addresses': [
          {
            'id': 'address',
            'streetAddress': 'Астана, центральная точка доставки',
            'deliverySlotId': 'slot',
            'isDefault': true,
          },
        ],
      };
    }
    if (path == '/subscriptions/options') {
      return {'earliestStartDate': '2026-11-10', 'serviceDaysPerCycle': 30};
    }
    if (path == '/deliveries/config') {
      return {
        'slots': [
          {'id': 'slot', 'name': '08:00–10:00'},
        ],
      };
    }
    if (path == '/loyalty/club') {
      return {
        'wallet': {'availableKzt': 0},
      };
    }
    if (path == '/subscriptions/quotes') {
      return {
        'id': 'quote',
        'cashKzt': 70000,
        'subtotalKzt': 70000,
        'bonusKzt': 0,
        'discountKzt': 0,
        'lines': [],
      };
    }
    if (path == '/subscriptions/checkout') {
      payments.add(Map<String, dynamic>.from(body as Map));
      if (payments.length == 1) throw ApiException('NETWORK', 'Unavailable');
      return {
        'id': 'subscription',
        'status': 'ACTIVE',
        'summary': {'remainingDays': 30},
        'cashbackKzt': 7000,
      };
    }
    throw StateError('Unexpected $method $path');
  }
}

void main() {
  Future<void> pump(WidgetTester tester, CommerceApi api, Locale locale) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [legacy.apiProvider.overrideWithValue(api)],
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
          home: const DemoCheckoutScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final language in ['ru', 'kk', 'en']) {
    testWidgets('checkout fits a narrow Android screen in $language', (
      tester,
    ) async {
      await pump(tester, CommerceApi(), Locale(language));
      await tester.drag(find.byType(ListView), const Offset(0, -1200));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets(
    'payment failure keeps the frozen quote and retry key, success shows persisted days',
    (tester) async {
      final api = CommerceApi();
      await pump(tester, api, const Locale('ru'));
      await tester.scrollUntilVisible(
        find.text('Рассчитать стоимость'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Рассчитать стоимость'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Рассчитать стоимость'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Перейти к оплате'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Перейти к оплате'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Перейти к оплате'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Оплатить'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Оплатить'));
      await tester.pumpAndSettle();
      expect(find.text('Оплатить'), findsOneWidget);
      await tester.ensureVisible(find.text('Оплатить'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Оплатить'));
      await tester.pumpAndSettle();
      expect(api.payments.length, 2);
      expect(api.payments[0], api.payments[1]);
      expect(find.text('Осталось 30 дней питания'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
