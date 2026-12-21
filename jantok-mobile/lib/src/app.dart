import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'api.dart';

/// What the person sees in the list of signed-in devices.
String deviceLabel() => kIsWeb
    ? 'Jantok Web'
    : switch (defaultTargetPlatform) {
        TargetPlatform.iOS => 'Jantok iPhone',
        TargetPlatform.android => 'Jantok Android',
        _ => 'Jantok',
      };

final storageProvider = Provider((_) => const FlutterSecureStorage());
final apiProvider = Provider((ref) => ApiClient(ref.watch(storageProvider)));
final authProvider = AsyncNotifierProvider<AuthController, bool>(
  AuthController.new,
);

class AuthController extends AsyncNotifier<bool> {
  @override
  Future<bool> build() => ref.read(apiProvider).refresh();

  Future<void> verify(
    String phone,
    String code,
    String first,
    String last,
    String referral, [
    String? password,
    String? challengeId,
  ]) async {
    state = await AsyncValue.guard(() async {
      final api = ref.read(apiProvider);
      final data = await api.call(
        'POST',
        '/auth/otp/verify',
        authenticated: false,
        body: {
          'phone': phone,
          'code': code,
          'deviceId': await api.deviceId(),
          'deviceName': deviceLabel(),
          if (password?.isNotEmpty ?? false) 'password': password,
          'challengeId': ?challengeId,
          if (first.trim().isNotEmpty) 'firstName': first.trim(),
          if (last.trim().isNotEmpty) 'lastName': last.trim(),
          if (referral.trim().isNotEmpty)
            'referralCode': referral.trim().toUpperCase(),
        },
      );
      await api.saveTokens(data);
      return true;
    });
  }

  Future<void> login(String phone, String password) async {
    state = await AsyncValue.guard(() async {
      final api = ref.read(apiProvider);
      final data = await api.call(
        'POST',
        '/auth/login',
        authenticated: false,
        body: {
          'phone': phone.trim(),
          'password': password,
          'deviceId': await api.deviceId(),
          'deviceName': deviceLabel(),
        },
      );
      await api.saveTokens(data);
      return true;
    });
  }

  /// Throws on failure, so the SMS screen can show the reason itself.
  Future<void> smsLogin({
    required String phone,
    required String code,
    required String challengeId,
    String? newPassword,
  }) async {
    final api = ref.read(apiProvider);
    final data = await api.call(
      'POST',
      '/auth/otp/verify',
      authenticated: false,
      body: {
        'phone': phone,
        'code': code,
        'challengeId': challengeId,
        'deviceId': await api.deviceId(),
        'deviceName': 'JANTOK mobile',
        'password': ?newPassword,
      },
    );
    await api.saveTokens(data);
    state = const AsyncData(true);
  }

  Future<void> logout() async {
    final api = ref.read(apiProvider);
    try {
      await api.call('DELETE', '/auth/sessions/current');
    } finally {
      await api.clear();
      state = const AsyncData(false);
    }
  }
}
