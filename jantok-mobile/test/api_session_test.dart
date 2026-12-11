import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jantok/src/api.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const storage = FlutterSecureStorage();
  setUp(
    () => FlutterSecureStorage.setMockInitialValues({
      'access_token': 'expired',
      'refresh_token': 'refresh',
    }),
  );

  test('parallel expired requests share one refresh and retry once', () async {
    var refreshes = 0;
    final api = ApiClient(storage);
    final values = await http.runWithClient(
      () => Future.wait([
        api.call('GET', '/household'),
        api.call('GET', '/subscriptions/current'),
      ]),
      () => MockClient((request) async {
        if (request.url.path.endsWith('/auth/refresh')) {
          refreshes++;
          await Future<void>.delayed(const Duration(milliseconds: 15));
          return http.Response(
            jsonEncode({'accessToken': 'fresh', 'refreshToken': 'rotated'}),
            200,
          );
        }
        if (request.headers['authorization'] == 'Bearer fresh') {
          return http.Response('{"ok":true}', 200);
        }
        return http.Response('{"error":{"code":"UNAUTHORIZED"}}', 401);
      }),
    );
    expect(refreshes, 1);
    expect(values.every((value) => value['ok'] == true), isTrue);
    expect(await storage.read(key: 'refresh_token'), 'rotated');
  });

  test('temporary refresh failure preserves saved credentials', () async {
    final api = ApiClient(storage);
    final result = await http.runWithClient(
      api.refresh,
      () => MockClient((_) async {
        throw http.ClientException('offline');
      }),
    );
    expect(result, isFalse);
    expect(await storage.read(key: 'refresh_token'), 'refresh');
  });

  test('a revoked session is cleared and does not loop', () async {
    var requests = 0;
    final api = ApiClient(storage);
    await http.runWithClient(
      () async {
        await expectLater(
          api.call('GET', '/household'),
          throwsA(isA<ApiException>()),
        );
      },
      () => MockClient((request) async {
        requests++;
        return http.Response(
          jsonEncode({
            'error': {
              'code': request.url.path.endsWith('/auth/refresh')
                  ? 'SESSION_REVOKED'
                  : 'UNAUTHORIZED',
            },
          }),
          401,
        );
      }),
    );
    expect(requests, 2);
    expect(await storage.read(key: 'access_token'), isNull);
  });
}
