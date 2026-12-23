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
  CommerceApi({this.online = true}) : super(const FlutterSecureStorage());
  final bool online;
  final requests = <Map<String, dynamic>>[];
  final payments = <Map<String, dynamic>>[];
  final quotes = <Map<String, dynamic>>[];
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
    if (path.startsWith('/public/catalog')) {
      return {
        'payment': {'online': online, 'linkUrl': null},
        'prices': {
          'adultMonthlyKzt': 70000,
          'teenMonthlyKzt': 45000,
          'adultDailyKzt': 3000,
          'minorDailyKzt': 2000,
        },
      };
    }
    if (path == '/support/threads') {
      requests.add(Map<String, dynamic>.from(body as Map));
      return {'id': 'thread'};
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
      final request = Map<String, dynamic>.from(body as Map);
      quotes.add(request);
      if (request['schedule'] != null) {
        return {
          'id': 'quote',
          'cashKzt': 6000,
          'subtotalKzt': 6000,
          'startDate': '2026-11-17T00:00:00.000Z',
          'inputSnapshot': {
            'serviceDates': ['2026-11-17', '2026-11-24'],
          },
        };
      }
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
    tester.view
      ..physicalSize = const Size(320, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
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
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: const SubscriptionCheckoutScreen(),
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
  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.scrollUntilVisible(
      target,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  final pay = find.textContaining('Оплатить 70');

  testWidgets('a failed payment is retried with the same quote and key', (
    tester,
  ) async {
    final api = CommerceApi();
    await pump(tester, api, const Locale('ru'));
    await tap(tester, pay);
    expect(api.payments, isEmpty, reason: 'the offer is not accepted yet');
    await tap(tester, find.byType(Checkbox));
    await tap(tester, pay);
    expect(api.payments, hasLength(1));
    await tap(tester, pay);
    expect(api.payments, hasLength(2));
    expect(api.payments[0], api.payments[1]);
    expect(find.text('Подписка оформлена'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a customer pays only for the picked weekday', (tester) async {
    final api = CommerceApi(online: false);
    await pump(tester, api, const Locale('ru'));
    await tap(tester, find.text('Выбрать дни'));
    await tap(tester, find.text('По дням недели'));
    final before = api.quotes.length;
    await tap(tester, find.text('2 недели'));
    expect(api.quotes, hasLength(before), reason: 'no weekday is picked yet');
    await tap(tester, find.text('Вт'));
    expect(api.quotes.last['schedule'], {
      'kind': 'WEEKDAYS',
      'weekdays': [2],
      'weeks': 2,
    });
    await tap(tester, find.byType(Checkbox));
    await tap(tester, find.textContaining('Оплатить 6'));
    expect(
      api.requests.single['body'],
      contains('Дни питания: 17 ноября, 24 ноября'),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('without online payment staff get a request instead', (
    tester,
  ) async {
    final api = CommerceApi(online: false);
    await pump(tester, api, const Locale('ru'));
    await tap(tester, find.byType(Checkbox));
    await tap(tester, pay);
    expect(api.payments, isEmpty);
    expect(api.requests.single['clientMessageId'], 'payment-quote');
    expect(api.requests.single['body'], contains('10 ноября'));
    expect(find.text('Заявка принята'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
