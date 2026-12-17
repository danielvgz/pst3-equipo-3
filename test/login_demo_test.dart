import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/screens/admin_shell.dart';
import 'package:flutter_application_1/screens/my_attendance_screen.dart';
import 'package:flutter_application_1/screens/login_screen.dart';
import 'package:flutter_application_1/services/auth_api_service.dart';

class _FakeAuthApi implements RrhhAuthApi {
  _FakeAuthApi({this.loginResult = const AuthLoginResult.mfaRequired()});

  final AuthLoginResult loginResult;
  var loginCalled = false;
  var verifyCalled = false;

  @override
  Future<AuthUser?> restoreSession() async => null;

  @override
  Future<AuthLoginResult> login({
    required String email,
    required String password,
  }) async {
    loginCalled = true;
    return loginResult;
  }

  @override
  Future<AuthUser> verifyMfa(String code) async {
    verifyCalled = true;
    return const AuthUser(
      id: 1,
      email: 't@example.co',
      name: 'Usuario de prueba',
      role: 'PRUEBA_API',
      mustChangePassword: false,
    );
  }

  @override
  Future<void> changePassword({required String password}) async {}

  @override
  Future<List<Map<String, dynamic>>> employees() async => const [];

  @override
  Future<Map<String, dynamic>> myEmployee() async => const {};

  @override
  Future<Map<String, dynamic>> workerCatalogs() async => const {
    'sedes': [],
    'cargos': [],
  };

  @override
  Future<Map<String, dynamic>> createEmployee(
    Map<String, Object?> values,
  ) async => values.cast<String, dynamic>();

  @override
  Future<Map<String, dynamic>> updateEmployee(
    int id,
    Map<String, Object?> values,
  ) async => {'id': id, ...values};

  @override
  Future<void> deleteEmployee(int id) async {}

  @override
  Future<void> logout() async {}
}

void main() {
  testWidgets('demo session is read-only and clearly labeled', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: LoginScreen(authApi: _FakeAuthApi())),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Entrar en modo demostración'));
    await tester.pumpAndSettle();

    expect(
      find.text('MODO DEMOSTRACIÓN · solo lectura · sesión no autenticada'),
      findsOneWidget,
    );
    expect(find.text('Iniciar sesión'), findsNothing);
    await tester.tap(find.byTooltip('Abrir menú'));
    await tester.pumpAndSettle();
    final drawer = find.byType(Drawer);
    expect(
      find.descendant(of: drawer, matching: find.text('Tablero')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: drawer, matching: find.text('Reportes')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: drawer, matching: find.text('Mi marcación')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: drawer, matching: find.text('Empleados')),
      findsNothing,
    );
    await tester.tap(find.text('Mi marcación'));
    await tester.pumpAndSettle();
    final enrollmentButton = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Enrolamiento no disponible'),
    );
    expect(enrollmentButton.onPressed, isNull);
    await tester.scrollUntilVisible(
      find.text('Entrada'),
      300,
      scrollable: find.descendant(
        of: find.byType(MyAttendanceScreen),
        matching: find.byType(Scrollable),
      ),
    );
    final attendanceButton = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Entrada'),
    );
    expect(attendanceButton.onPressed, isNull);
  });

  testWidgets('API login calls auth service and opens authenticated shell', (
    tester,
  ) async {
    final authApi = _FakeAuthApi(
      loginResult: const AuthLoginResult.authenticated(
        AuthUser(
          id: 1,
          email: 't@example.co',
          name: 'Usuario de prueba',
          role: 'PRUEBA_API',
          mustChangePassword: false,
        ),
      ),
    );
    await tester.pumpWidget(MaterialApp(home: LoginScreen(authApi: authApi)));
    await tester.enterText(find.byType(TextFormField).at(0), 't@example.co');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'TestPassword123!',
    );
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();
    expect(authApi.loginCalled, isTrue);
    expect(find.byType(AdminShell), findsOneWidget);
  });

  testWidgets('MFA challenge verifies code before opening shell', (
    tester,
  ) async {
    final authApi = _FakeAuthApi();
    await tester.pumpWidget(MaterialApp(home: LoginScreen(authApi: authApi)));
    await tester.enterText(find.byType(TextFormField).at(0), 't@example.co');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'TestPassword123!',
    );
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();
    expect(find.byType(AdminShell), findsNothing);
    expect(find.text('Verificación en dos pasos'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '123456');
    await tester.tap(find.text('Verificar código'));
    await tester.pumpAndSettle();
    expect(authApi.verifyCalled, isTrue);
    expect(find.byType(AdminShell), findsOneWidget);
  });
}
