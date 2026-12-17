import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

const _cookieStorageKey = 'rrhh.auth.cookies.v1';
const _requestTimeout = Duration(seconds: 20);

String get _defaultApiBaseUrl {
  const configured = String.fromEnvironment('RRHH_API_BASE_URL');
  if (configured.isNotEmpty) return configured;
  return Platform.isAndroid
      ? 'http://10.0.2.2:8082/api'
      : 'http://localhost:8082/api';
}

Uri _normalizedBaseUri(String baseUrl) {
  final uri = Uri.parse(baseUrl);
  final path = uri.path.endsWith('/') ? uri.path : '${uri.path}/';
  return uri.replace(path: path);
}

abstract interface class RrhhAuthApi {
  Future<AuthUser?> restoreSession();
  Future<AuthLoginResult> login({
    required String email,
    required String password,
  });
  Future<AuthUser> verifyMfa(String code);
  Future<void> changePassword({required String password});
  Future<List<Map<String, dynamic>>> employees();
  Future<Map<String, dynamic>> myEmployee();
  Future<Map<String, dynamic>> workerCatalogs();
  Future<Map<String, dynamic>> createEmployee(Map<String, Object?> values);
  Future<Map<String, dynamic>> updateEmployee(
    int id,
    Map<String, Object?> values,
  );
  Future<void> deleteEmployee(int id);
  Future<void> logout();
}

abstract interface class AuthCookieStore {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> delete();
}

class FlutterAuthCookieStore implements AuthCookieStore {
  FlutterAuthCookieStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() => _storage.read(key: _cookieStorageKey);
  @override
  Future<void> write(String value) =>
      _storage.write(key: _cookieStorageKey, value: value);
  @override
  Future<void> delete() => _storage.delete(key: _cookieStorageKey);
}

class AuthApiException implements Exception {
  const AuthApiException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;
  @override
  String toString() => message;
}

class AuthUser {
  const AuthUser({
    required this.id,
    required this.email,
    required this.name,
    required this.role,
    required this.mustChangePassword,
  });

  final int? id;
  final String email;
  final String name;
  final String role;
  final bool mustChangePassword;

  factory AuthUser.fromJson(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const AuthApiException('La API devolvió una identidad inválida.');
    }
    final id = value['id'];
    final email = value['email'];
    final name = value['name'];
    final role = value['role'];
    final mustChangePassword = value['must_change_password'] ?? false;
    if ((id != null && id is! int) ||
        email is! String ||
        name is! String ||
        role is! String ||
        mustChangePassword is! bool) {
      throw const AuthApiException('La API devolvió una identidad incompleta.');
    }
    return AuthUser(
      id: id is int ? id : null,
      email: email,
      name: name,
      role: role,
      mustChangePassword: mustChangePassword,
    );
  }
}

class AuthLoginResult {
  const AuthLoginResult.mfaRequired() : mfaRequired = true, user = null;
  const AuthLoginResult.authenticated(AuthUser authenticatedUser)
    : mfaRequired = false,
      user = authenticatedUser;
  final bool mfaRequired;
  final AuthUser? user;
}

class AuthApiService implements RrhhAuthApi {
  AuthApiService({
    AuthCookieStore? cookieStore,
    HttpClient? httpClient,
    String? baseUrl,
  }) : _cookieStore = cookieStore ?? FlutterAuthCookieStore(),
       _httpClient = httpClient ?? HttpClient(),
       _ownsHttpClient = httpClient == null,
       _baseUri = _normalizedBaseUri(baseUrl ?? _defaultApiBaseUrl);

  static final instance = AuthApiService();
  final AuthCookieStore _cookieStore;
  final HttpClient _httpClient;
  final bool _ownsHttpClient;
  final Uri _baseUri;
  final Map<String, String> _cookies = {};
  bool _cookiesLoaded = false;

  @override
  Future<AuthUser?> restoreSession() async {
    await _loadCookies();
    if (_cookies.isEmpty) return null;
    try {
      final payload = await _request('GET', 'auth/me');
      return AuthUser.fromJson(payload['user']);
    } on AuthApiException catch (error) {
      if (error.statusCode == HttpStatus.unauthorized) {
        await _clearCookies();
        return null;
      }
      rethrow;
    }
  }

  @override
  Future<AuthLoginResult> login({
    required String email,
    required String password,
  }) async {
    final payload = await _post('auth/login', {
      'email': email,
      'password': password,
    });
    if (payload['mfa_required'] == true) {
      return const AuthLoginResult.mfaRequired();
    }
    return AuthLoginResult.authenticated(AuthUser.fromJson(payload['user']));
  }

  @override
  Future<AuthUser> verifyMfa(String code) async {
    final payload = await _post('auth/verify-mfa', {'code': code});
    return AuthUser.fromJson(payload['user']);
  }

  @override
  Future<void> changePassword({required String password}) async {
    await _post('auth/change-password', {
      'password': password,
      'password_confirmation': password,
    });
  }

  @override
  Future<List<Map<String, dynamic>>> employees() async {
    final payload = await _request('GET', 'v1/trabajadores');
    final data = payload['data'];
    if (data is! List) {
      throw const AuthApiException('La respuesta de trabajadores es inválida.');
    }
    return data.whereType<Map<String, dynamic>>().toList(growable: false);
  }

  @override
  Future<Map<String, dynamic>> myEmployee() async {
    final payload = await _request('GET', 'v1/mi-expediente');
    return Map<String, dynamic>.from(payload['data'] as Map);
  }

  @override
  Future<Map<String, dynamic>> workerCatalogs() =>
      _request('GET', 'v1/catalogos/trabajadores');

  @override
  Future<Map<String, dynamic>> createEmployee(
    Map<String, Object?> values,
  ) async {
    final payload = await _post('v1/trabajadores', values);
    return Map<String, dynamic>.from(payload['data'] as Map);
  }

  @override
  Future<Map<String, dynamic>> updateEmployee(
    int id,
    Map<String, Object?> values,
  ) async {
    final payload = await _request(
      'PUT',
      'v1/trabajadores/$id',
      body: values,
      csrfToken: await _csrfToken(),
    );
    return Map<String, dynamic>.from(payload['data'] as Map);
  }

  @override
  Future<void> deleteEmployee(int id) async {
    await _request(
      'DELETE',
      'v1/trabajadores/$id',
      body: const {},
      csrfToken: await _csrfToken(),
    );
  }

  @override
  Future<void> logout() async {
    await _loadCookies();
    if (_cookies.isEmpty) return;
    try {
      await _post('auth/logout', const {});
    } finally {
      await _clearCookies();
    }
  }

  void close() {
    if (_ownsHttpClient) _httpClient.close(force: true);
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, Object?> body,
  ) async => _request('POST', path, body: body, csrfToken: await _csrfToken());

  Future<String> _csrfToken() async {
    final payload = await _request('GET', 'auth/csrf');
    final token = payload['token'];
    if (token is! String || token.isEmpty) {
      throw const AuthApiException('La API no entregó el token CSRF.');
    }
    return token;
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, Object?>? body,
    String? csrfToken,
  }) async {
    await _loadCookies();
    try {
      final request = await _httpClient
          .openUrl(method, _baseUri.resolve(path))
          .timeout(_requestTimeout);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      request.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
      if (body != null) {
        request.headers.contentType = ContentType.json;
      }
      if (csrfToken != null) request.headers.set('X-CSRF-TOKEN', csrfToken);
      for (final entry in _cookies.entries) {
        request.cookies.add(Cookie(entry.key, entry.value));
      }
      if (body != null) {
        request.add(utf8.encode(jsonEncode(body)));
      }
      final response = await request.close().timeout(_requestTimeout);
      await _storeResponseCookies(response.cookies);
      final responseBody = await utf8.decoder
          .bind(response)
          .join()
          .timeout(_requestTimeout);
      Object? decoded;
      if (responseBody.isNotEmpty) {
        try {
          decoded = jsonDecode(responseBody);
        } on FormatException {
          throw AuthApiException(
            'La API devolvió una respuesta que no es JSON.',
            statusCode: response.statusCode,
          );
        }
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw AuthApiException(
          _responseMessage(decoded) ??
              'La solicitud no pudo completarse (${response.statusCode}).',
          statusCode: response.statusCode,
        );
      }
      if (decoded == null) return const {};
      if (decoded is! Map<String, dynamic>) {
        throw AuthApiException(
          'La API devolvió una respuesta inválida.',
          statusCode: response.statusCode,
        );
      }
      return decoded;
    } on SocketException {
      throw const AuthApiException(
        'No se pudo conectar con la API. Verifique la dirección del servidor y que esté activo.',
      );
    } on HttpException catch (error) {
      throw AuthApiException(
        'Falló la comunicación con la API: ${error.message}',
      );
    } on TimeoutException {
      throw const AuthApiException('La API tardó demasiado en responder.');
    }
  }

  String? _responseMessage(Object? response) {
    if (response is! Map<String, dynamic>) return null;
    final message = response['message'];
    if (message is String && message.isNotEmpty) return message;
    final errors = response['errors'];
    if (errors is Map<String, dynamic>) {
      for (final value in errors.values) {
        if (value is List && value.isNotEmpty && value.first is String) {
          return value.first as String;
        }
      }
    }
    return null;
  }

  Future<void> _loadCookies() async {
    if (_cookiesLoaded) return;
    try {
      final saved = await _cookieStore.read();
      if (saved != null && saved.isNotEmpty) {
        final decoded = jsonDecode(saved);
        if (decoded is Map<String, dynamic>) {
          for (final entry in decoded.entries) {
            if (entry.value is String) {
              _cookies[entry.key] = entry.value as String;
            }
          }
        }
      }
      _cookiesLoaded = true;
    } on FormatException {
      await _clearCookies();
    } on PlatformException {
      throw const AuthApiException(
        'No se pudo acceder al almacenamiento seguro del dispositivo.',
      );
    }
  }

  Future<void> _storeResponseCookies(List<Cookie> cookies) async {
    for (final cookie in cookies) {
      final expired =
          cookie.maxAge == 0 ||
          (cookie.expires != null && cookie.expires!.isBefore(DateTime.now()));
      if (expired) {
        _cookies.remove(cookie.name);
      } else {
        _cookies[cookie.name] = cookie.value;
      }
    }
    await _persistCookies();
  }

  Future<void> _persistCookies() async {
    try {
      if (_cookies.isEmpty) {
        await _cookieStore.delete();
      } else {
        await _cookieStore.write(jsonEncode(_cookies));
      }
    } on PlatformException {
      throw const AuthApiException(
        'No se pudo guardar la sesión en el almacenamiento seguro.',
      );
    }
  }

  Future<void> _clearCookies() async {
    _cookies.clear();
    _cookiesLoaded = true;
    try {
      await _cookieStore.delete();
    } on PlatformException {
      throw const AuthApiException(
        'No se pudo limpiar la sesión en el almacenamiento seguro.',
      );
    }
  }
}
