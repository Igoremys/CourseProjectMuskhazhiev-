import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'route_catalog_service.dart';

class AccountException implements Exception {
  const AccountException(this.message);

  final String message;

  @override
  String toString() => message;
}

class AccountAuthenticationException extends AccountException {
  const AccountAuthenticationException(super.message);
}

class AccountService {
  AccountService({http.Client? client}) : _client = client ?? http.Client();

  static const _tokenKey = 'audio_guide_access_token';
  static const _requestTimeout = Duration(seconds: 8);
  final http.Client _client;
  String? _token;

  String? get token => _token;

  Future<Map<String, dynamic>?> restoreSession() async {
    final preferences = await SharedPreferences.getInstance();
    _token = preferences.getString(_tokenKey);
    if (_token == null) return null;

    try {
      return await profile();
    } on AccountAuthenticationException {
      await signOut();
      return null;
    }
  }

  Future<Map<String, dynamic>> loginAdmin(String username, String password) =>
      _authenticate('/api/v1/auth/login', {
        'username': username,
        'password': password,
      });

  Future<Map<String, dynamic>> loginUser(String username, String password) =>
      _authenticate('/api/v1/auth/user-login', {
        'username': username,
        'password': password,
      });

  Future<Map<String, dynamic>> registerUser({
    required String displayName,
    required String username,
    required String password,
  }) => _authenticate('/api/v1/auth/register', {
    'display_name': displayName,
    'username': username,
    'password': password,
  });

  Future<Map<String, dynamic>> _authenticate(
    String path,
    Map<String, dynamic> body,
  ) async {
    final response = await _request(
      'POST',
      path,
      body: body,
      authenticated: false,
    );
    final payload = _decodeObject(response);
    final token = payload['access_token'];
    if (token is! String || token.isEmpty) {
      throw const AccountException('Сервер не вернул токен входа.');
    }
    _token = token;
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_tokenKey, token);
    return profile();
  }

  Future<Map<String, dynamic>> profile() async {
    final response = await _request('GET', '/api/v1/me');
    return _decodeObject(response);
  }

  Future<List<Map<String, dynamic>>> adminRoutes() async {
    final response = await _request('GET', '/api/v1/routes');
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! List) {
      throw const AccountException('Сервер вернул неверный список маршрутов.');
    }
    return decoded
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Future<void> createRoute(Map<String, dynamic> route) async {
    final response = await _request('POST', '/api/v1/routes', body: route);
    _ensureSuccess(response);
  }

  Future<void> updateRoute(String routeId, Map<String, dynamic> updates) async {
    final response = await _request(
      'PATCH',
      '/api/v1/routes/${Uri.encodeComponent(routeId)}',
      body: updates,
    );
    _ensureSuccess(response);
  }

  Future<void> updateStop(
    String routeId,
    String stopId,
    Map<String, dynamic> updates,
  ) async {
    final response = await _request(
      'PATCH',
      '/api/v1/routes/${Uri.encodeComponent(routeId)}'
          '/stops/${Uri.encodeComponent(stopId)}',
      body: updates,
    );
    _ensureSuccess(response);
  }

  Future<void> deleteRoute(String routeId) async {
    final response = await _request(
      'DELETE',
      '/api/v1/routes/${Uri.encodeComponent(routeId)}',
    );
    _ensureSuccess(response);
  }

  Future<void> signOut() async {
    _token = null;
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_tokenKey);
  }

  Future<http.Response> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
  }) async {
    Object? lastConnectionError;
    for (final baseUrl in RouteCatalogService.baseUrls) {
      try {
        final request = http.Request(method, Uri.parse('$baseUrl$path'));
        request.headers['Accept'] = 'application/json';
        if (body != null) {
          request.headers['Content-Type'] = 'application/json; charset=utf-8';
          request.body = jsonEncode(body);
        }
        if (authenticated && _token != null) {
          request.headers['Authorization'] = 'Bearer $_token';
        }
        final streamed = await _client.send(request).timeout(_requestTimeout);
        return await http.Response.fromStream(streamed);
      } on http.ClientException catch (error) {
        lastConnectionError = error;
      } on TimeoutException catch (error) {
        lastConnectionError = error;
      }
    }
    throw AccountException(
      'Не удалось подключиться к серверу. Проверьте подключение и адрес API.'
      '${lastConnectionError == null ? '' : ' ($lastConnectionError)'}',
    );
  }

  Map<String, dynamic> _decodeObject(http.Response response) {
    _ensureSuccess(response);
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map) {
      throw const AccountException('Сервер вернул неверный ответ.');
    }
    return Map<String, dynamic>.from(decoded);
  }

  void _ensureSuccess(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) return;
    var message = 'Ошибка сервера (${response.statusCode}).';
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map && decoded['detail'] is String) {
        message = decoded['detail'] as String;
      }
    } on FormatException {
      // Keep the HTTP status message when the server does not return JSON.
    }
    if (response.statusCode == 401) {
      throw AccountAuthenticationException(message);
    }
    throw AccountException(message);
  }

  void close() => _client.close();
}
