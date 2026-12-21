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
                    path.contains('public/plan') ||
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

  Future<Map<String, dynamic>> uploadSupportPhoto(XFile file) =>
      uploadPhoto('/support/attachments', file);

  /// Sends one picture as multipart form data; retries once after the access
  /// token is refreshed.
  Future<Map<String, dynamic>> uploadPhoto(String path, XFile file) async {
    final bytes = await file.readAsBytes();
    final lower = file.name.toLowerCase();
    final contentType = lower.endsWith('.png')
        ? 'image/png'
        : lower.endsWith('.webp')
        ? 'image/webp'
        : 'image/jpeg';
    Future<http.Response> send() async {
      final request = http.MultipartRequest('POST', Uri.parse('$baseUrl$path'));
      final token = await storage.read(key: 'access_token');
      if (token != null) request.headers['authorization'] = 'Bearer $token';
      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: file.name,
          contentType: MediaType.parse(contentType),
        ),
      );
      final streamed = await request.send().timeout(
        const Duration(seconds: 30),
      );
      return http.Response.fromStream(streamed);
    }

    var response = await send();
    if (response.statusCode == 401 && await refresh()) response = await send();
    final Object? decoded;
    try {
      decoded = response.body.isEmpty ? null : jsonDecode(response.body);
    } on FormatException {
      throw ApiException(
        response.statusCode == 413 ? 'FILE_TOO_LARGE' : 'SERVICE_UNAVAILABLE',
        'Photo upload failed',
      );
    }
    final data = decoded is Map<String, dynamic>
        ? decoded
        : <String, dynamic>{};
    if (response.statusCode >= 400) {
      final error = data['error'] as Map<String, dynamic>?;
      throw ApiException(
        '${error?['code'] ?? 'UPLOAD_FAILED'}',
        '${error?['message'] ?? 'Photo upload failed'}',
      );
    }
    return data;
  }

  /// Reads a private picture; null when there is none.
  Future<Uint8List?> bytes(String path) async {
    Future<http.Response> read() async {
      final token = await storage.read(key: 'access_token');
      return http
          .get(
            Uri.parse('$baseUrl$path'),
            headers: {if (token != null) 'authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 25));
    }

    var response = await read();
    if (response.statusCode == 401 && await refresh()) response = await read();
    return response.statusCode == 200 ? response.bodyBytes : null;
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
