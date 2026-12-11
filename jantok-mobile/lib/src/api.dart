import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';

import 'config.dart';

class ApiException implements Exception {
  ApiException(this.code, this.message);
  final String code;
  final String message;
  @override
  String toString() => message;
}

class ApiClient {
  ApiClient(this.storage);
  final FlutterSecureStorage storage;
  Future<bool>? _refreshInFlight;
  static String get baseUrl => AppConfig.apiBaseUrl;

  Future<String> deviceId() async {
    final existing = await storage.read(key: 'device_id');
    if (existing != null) return existing;
    final value =
        '${DateTime.now().microsecondsSinceEpoch}-${kIsWeb ? 'web' : defaultTargetPlatform.name}';
    await storage.write(key: 'device_id', value: value);
    return value;
  }

  Future<Object?> callObject(
    String method,
    String path, {
    Object? body,
    bool authenticated = true,
    bool retryAuthentication = true,
  }) async {
    final headers = {'content-type': 'application/json'};
    if (authenticated) {
      final token = await storage.read(key: 'access_token');
      if (token != null) headers['authorization'] = 'Bearer $token';
    }
    final uri = Uri.parse('$baseUrl$path');
    final response =
        await switch (method) {
          'GET' => http.get(uri, headers: headers),
          'DELETE' => http.delete(uri, headers: headers),
          'PUT' => http.put(uri, headers: headers, body: jsonEncode(body)),
          'PATCH' => http.patch(uri, headers: headers, body: jsonEncode(body)),
          _ => http.post(uri, headers: headers, body: jsonEncode(body)),
        }.timeout(
          Duration(
            seconds:
                path.contains('recommendations') ||
                    path.contains('quotes') ||
                    path.contains('checkout')
                ? 90
                : 25,
          ),
        );
    if (response.statusCode == 401 && authenticated && retryAuthentication) {
      final sentToken = headers['authorization'];
      final currentToken = await storage.read(key: 'access_token');
      if ((currentToken != null && sentToken != 'Bearer $currentToken') ||
          await refresh()) {
        return callObject(
          method,
          path,
          body: body,
          authenticated: true,
          retryAuthentication: false,
        );
      }
    }
    Object? decoded;
    try {
      decoded = response.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body);
    } on FormatException {
      throw ApiException(
        'SERVICE_UNAVAILABLE',
        'Сервис временно недоступен. Попробуйте ещё раз.',
      );
    }
    if (response.statusCode >= 400) {
      final error = decoded is Map<String, dynamic>
          ? decoded['error'] as Map<String, dynamic>?
          : null;
      throw ApiException(
        '${error?['code'] ?? 'REQUEST_FAILED'}',
        '${error?['message'] ?? 'Request failed'}',
      );
    }
    return decoded;
  }

  Future<Map<String, dynamic>> call(
    String method,
    String path, {
    Object? body,
    bool authenticated = true,
  }) async {
    final value = await callObject(
      method,
      path,
      body: body,
      authenticated: authenticated,
    );
    if (value is Map<String, dynamic>) return value;
    throw ApiException('INVALID_RESPONSE', 'Expected an object response');
  }

  Future<List<dynamic>> callList(
    String method,
    String path, {
    Object? body,
    bool authenticated = true,
  }) async {
    final value = await callObject(
      method,
      path,
      body: body,
      authenticated: authenticated,
    );
    if (value is List<dynamic>) return value;
    throw ApiException('INVALID_RESPONSE', 'Expected a list response');
  }

  Future<Map<String, dynamic>> uploadSupportPhoto(XFile file) async {
    final token = await storage.read(key: 'access_token');
    final bytes = await file.readAsBytes();
    final lower = file.name.toLowerCase();
    final contentType = lower.endsWith('.png')
        ? 'image/png'
        : lower.endsWith('.webp')
        ? 'image/webp'
        : 'image/jpeg';
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/support/attachments'),
    );
    if (token != null) request.headers['authorization'] = 'Bearer $token';
    request.files.add(
      http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: file.name,
        contentType: MediaType.parse(contentType),
      ),
    );
    final streamed = await request.send().timeout(const Duration(seconds: 30));
    final response = await http.Response.fromStream(streamed);
    final decoded = response.body.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode >= 400) {
      final error = decoded['error'] as Map<String, dynamic>?;
      throw ApiException(
        '${error?['code'] ?? 'UPLOAD_FAILED'}',
        '${error?['message'] ?? 'Photo upload failed'}',
      );
    }
    return decoded;
  }

  Future<void> saveTokens(Map<String, dynamic> data) async {
    await storage.write(
      key: 'access_token',
      value: data['accessToken'] as String,
    );
    await storage.write(
      key: 'refresh_token',
      value: data['refreshToken'] as String,
    );
  }

  Future<bool> refresh() async {
    if (_refreshInFlight != null) return _refreshInFlight!;
    final operation = _refreshTokens();
    _refreshInFlight = operation;
    try {
      return await operation;
    } finally {
      _refreshInFlight = null;
    }
  }

  Future<bool> _refreshTokens() async {
    final token = await storage.read(key: 'refresh_token');
    if (token == null) return false;
    try {
      final result = await call(
        'POST',
        '/auth/refresh',
        authenticated: false,
        body: {'refreshToken': token},
      );
      await saveTokens(result);
      return true;
    } on ApiException catch (error) {
      if ([
        'INVALID_TOKEN',
        'UNAUTHORIZED',
        'INVALID_REFRESH_TOKEN',
        'REFRESH_REUSE_DETECTED',
        'SESSION_REVOKED',
      ].contains(error.code)) {
        await clear();
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<void> clear() async {
    await storage.delete(key: 'access_token');
    await storage.delete(key: 'refresh_token');
  }
}
