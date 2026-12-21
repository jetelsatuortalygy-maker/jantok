import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jantok/l10n/app_localizations.dart';
import 'package:jantok/src/api.dart';
import 'package:jantok/src/app.dart' as legacy;
import 'package:jantok/src/delivery_status_card.dart';
import 'package:jantok/src/design_system.dart';
import 'package:jantok/src/sms_login_screen.dart';

class _Api extends ApiClient {
  _Api(this.replies) : super(const FlutterSecureStorage());
  final Map<String, Object> replies;
  final bodies = <String, Object?>{};
  Map<String, dynamic>? saved;

  @override
  Future<bool> refresh() async => false;
  @override
  Future<String> deviceId() async => 'device';
  @override
  Future<void> saveTokens(Map<String, dynamic> data) async => saved = data;
  @override
  Future<Map<String, dynamic>> call(
    String method,
    String path, {
    Object? body,
    bool authenticated = true,
  }) async {
    bodies[path] = body;
    final reply = replies[path];
    if (reply is Exception) throw reply;
    return (reply ?? <String, dynamic>{}) as Map<String, dynamic>;
  }
}

Widget _app(ApiClient api, Widget home) => ProviderScope(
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
    home: home,
  ),
);

Map<String, dynamic> _day(String date, String status) => {
  'serviceDate': '${date}T00:00:00.000Z',
  'dailyFulfillment': {'id': date, 'status': status},
};

void main() {
  test('picks the delivery the customer waits for', () {
    // 20:00 in Astana on 22 December.
    final now = DateTime.utc(2026, 12, 22, 15);
    String? pick(List<Map<String, dynamic>> days) =>
        currentFulfillment({'serviceDays': days}, now: now)?['id'] as String?;
    expect(pick([]), isNull);
    expect(
      pick([
        _day('2026-12-24', 'SCHEDULED'),
        _day('2026-12-23', 'COURIER_ASSIGNED'),
        _day('2026-12-22', 'DELIVERED'),
      ]),
      '2026-12-23',
    );
    // Tomorrow's food has arrived tonight: keep "delivered" on screen.
    expect(
      pick([_day('2026-12-23', 'DELIVERED'), _day('2026-12-24', 'LOCKED')]),
      '2026-12-23',
    );
    expect(
      pick([_day('2026-12-22', 'DELIVERED'), _day('2026-12-24', 'LOCKED')]),
      '2026-12-24',
    );
  });

  test('shows arrival in Astana time', () {
    expect(etaClock('2026-12-22T14:05:00+00:00'), '19:05');
    expect(etaClock('soon'), isNull);
    expect(etaClock(null), isNull);
  });

  testWidgets('profile card shows status, arrival and courier link', (
    tester,
  ) async {
    final api = _Api({
      '/subscriptions/current': {
        'serviceDays': [_day('2026-12-23', 'ON_THE_WAY')],
      },
      '/deliveries/daily-orders/2026-12-23/tracking': {
        'status': 'ON_THE_WAY',
        'tracking': {'url': 'https://dostavka.yandex.kz/route/1'},
        'eta': {'eta': '2026-12-22T14:05:00Z'},
      },
    });
    await tester.pumpWidget(
      _app(api, const Scaffold(body: DeliveryStatusCard())),
    );
    await tester.pumpAndSettle();
    expect(find.text('Курьер едет к вам'), findsOneWidget);
    expect(find.text('Будет около 19:05'), findsOneWidget);
    expect(find.text('Где курьер'), findsOneWidget);
  });

  testWidgets('profile card is absent without a subscription', (tester) async {
    final api = _Api({
      '/subscriptions/current': ApiException('NOT_FOUND', 'none'),
    });
    await tester.pumpWidget(
      _app(api, const Scaffold(body: DeliveryStatusCard())),
    );
    await tester.pumpAndSettle();
    expect(find.byType(JantokSurface), findsNothing);
  });

  testWidgets('signs in with an SMS code and a new password', (tester) async {
    final api = _Api({
      '/auth/otp/request': {'challengeId': 'c1', 'resendAfterSeconds': 60},
    });
    await tester.pumpWidget(
      _app(api, const SmsLoginScreen(initialPhone: '+7 701 123-45-67')),
    );
    await tester.tap(find.text('Получить код'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Новый код через 60 с'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, '123456');
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    await tester.enterText(find.byType(TextField).last, 'new-password');
    await tester.tap(find.text('Войти'));
    await tester.pump();
    await tester.pump();
    expect(api.bodies['/auth/otp/verify'], {
      'phone': '+77011234567',
      'code': '123456',
      'challengeId': 'c1',
      'deviceId': 'device',
      'deviceName': 'JANTOK mobile',
      'password': 'new-password',
    });
    expect(api.saved, isNotNull);
  });

  testWidgets('explains that the SMS was not sent', (tester) async {
    final api = _Api({
      '/auth/otp/request': ApiException('SMS_SEND_FAILED', 'x'),
    });
    await tester.pumpWidget(
      _app(api, const SmsLoginScreen(initialPhone: '+77011234567')),
    );
    await tester.tap(find.text('Получить код'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Не получилось отправить СМС'), findsOneWidget);
  });
}
