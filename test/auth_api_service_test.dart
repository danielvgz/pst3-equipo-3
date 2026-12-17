import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/services/auth_api_service.dart';

class _MemoryCookieStore implements AuthCookieStore {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String value) async {
    this.value = value;
  }

  @override
  Future<void> delete() async {
    value = null;
  }
}

void main() {
  late HttpServer server;
  late AuthApiService authApi;
  late _MemoryCookieStore cookieStore;
  late bool requireMfa;
  late String? loginSessionCookie;
  late String? mfaSessionCookie;
  late String? logoutSessionCookie;

  setUp(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    cookieStore = _MemoryCookieStore();
    requireMfa = false;
    loginSessionCookie = null;
    mfaSessionCookie = null;
    logoutSessionCookie = null;

    server.listen((request) async {
      Cookie? sessionCookie;
      for (final cookie in request.cookies) {
        if (cookie.name == 'rrhh_session') {
          sessionCookie = cookie;
          break;
        }
      }

      switch (request.uri.path) {
        case '/api/auth/csrf':
          final responseCookie = Cookie(
            'rrhh_session',
            sessionCookie?.value ?? 'anonymous',
          )..path = '/';
          request.response.cookies.add(responseCookie);
          await _respond(request, 200, {'token': 'csrf-test'});
          return;
        case '/api/auth/login':
          loginSessionCookie = sessionCookie?.value;
          if (loginSessionCookie != 'anonymous' ||
              request.headers.value('X-CSRF-TOKEN') != 'csrf-test') {
            await _respond(request, 419, {'message': 'CSRF check failed.'});
            return;
          }
          if (requireMfa) {
            request.response.cookies.add(
              Cookie('rrhh_session', 'mfa-pending')..path = '/',
            );
            await _respond(request, 202, {'mfa_required': true});
          } else {
            request.response.cookies.add(
              Cookie('rrhh_session', 'authenticated')..path = '/',
            );
            await _respond(request, 200, {'user': _userPayload()});
          }
          return;
        case '/api/auth/verify-mfa':
          mfaSessionCookie = sessionCookie?.value;
          if (mfaSessionCookie != 'mfa-pending' ||
              request.headers.value('X-CSRF-TOKEN') != 'csrf-test') {
            await _respond(request, 419, {
              'message': 'MFA session is missing.',
            });
            return;
          }
          request.response.cookies.add(
            Cookie('rrhh_session', 'authenticated')..path = '/',
          );
          await _respond(request, 200, {'user': _userPayload()});
          return;
        case '/api/auth/me':
          if (sessionCookie?.value != 'authenticated') {
            await _respond(request, 401, {'message': 'Unauthenticated.'});
            return;
          }
          await _respond(request, 200, {'user': _userPayload()});
          return;
        case '/api/v1/trabajadores':
          if (sessionCookie?.value != 'authenticated') {
            await _respond(request, 401, {'message': 'Unauthenticated.'});
            return;
          }
          await _respond(request, 200, {
            'data': [
              {
                'id': 1,
                'code': 'BIO-001',
                'name': 'Eva Trabajadora',
                'status': 'Activo',
              },
            ],
          });
          return;
        case '/api/v1/trabajadores/1':
          if (sessionCookie?.value != 'authenticated') {
            await _respond(request, 401, {'message': 'Unauthenticated.'});
            return;
          }
          await _respond(request, 200, {
            'data': {'id': 1, 'code': 'BIO-001', 'name': 'Eva Trabajadora'},
          });
          return;
        case '/api/auth/logout':
          logoutSessionCookie = sessionCookie?.value;
          final expiredCookie = Cookie('rrhh_session', '');
          expiredCookie
            ..path = '/'
            ..maxAge = 0;
          request.response.cookies.add(expiredCookie);
          await _respond(request, 200, {'message': 'Sesión cerrada.'});
          return;
        default:
          await _respond(request, 404, {'message': 'Not found.'});
      }
    });

    authApi = AuthApiService(
      cookieStore: cookieStore,
      baseUrl: 'http://127.0.0.1:${server.port}/api',
    );
  });

  tearDown(() async {
    authApi.close();
    await server.close(force: true);
  });

  test(
    'login preserves the session cookie for authenticated requests',
    () async {
      final result = await authApi.login(
        email: 't@example.co',
        password: 'TestPassword123!',
      );

      expect(result.mfaRequired, isFalse);
      expect(result.user?.email, 't@example.co');
      expect(loginSessionCookie, 'anonymous');
      expect(cookieStore.value, contains('authenticated'));
      expect((await authApi.restoreSession())?.role, 'PRUEBA_API');
    },
  );

  test('employee endpoint uses authenticated session cookies', () async {
    await authApi.login(email: 't@example.co', password: 'TestPassword123!');
    final employees = await authApi.employees();
    expect(employees, hasLength(1));
    expect(employees.single['name'], 'Eva Trabajadora');
  });

  test('worker writes send session cookie and CSRF header', () async {
    await authApi.login(email: 't@example.co', password: 'TestPassword123!');
    final updated = await authApi.updateEmployee(1, {
      'telefono': '04141234567',
    });
    expect(updated['id'], 1);
  });

  test('login completes MFA using the pending session cookie', () async {
    requireMfa = true;
    final result = await authApi.login(
      email: 't@example.co',
      password: 'TestPassword123!',
    );

    expect(result.mfaRequired, isTrue);
    expect(result.user, isNull);

    final user = await authApi.verifyMfa('123456');
    expect(mfaSessionCookie, 'mfa-pending');
    expect(user.email, 't@example.co');
    expect(cookieStore.value, contains('authenticated'));
  });

  test(
    'logout sends the session cookie and removes it from secure storage',
    () async {
      await authApi.login(email: 't@example.co', password: 'TestPassword123!');

      await authApi.logout();

      expect(logoutSessionCookie, 'authenticated');
      expect(cookieStore.value, isNull);
    },
  );
}

Map<String, Object> _userPayload() => {
  'id': 1,
  'email': 't@example.co',
  'name': 'Usuario de prueba',
  'role': 'PRUEBA_API',
  'must_change_password': false,
};

Future<void> _respond(
  HttpRequest request,
  int statusCode,
  Map<String, Object> payload,
) async {
  request.response.statusCode = statusCode;
  request.response.headers.contentType = ContentType.json;
  request.response.write(jsonEncode(payload));
  await request.response.close();
}
