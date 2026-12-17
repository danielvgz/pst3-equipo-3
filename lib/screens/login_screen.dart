import 'package:material_ui/material_ui.dart';

import '../services/auth_api_service.dart';
import 'admin_shell.dart';
import 'my_attendance_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.authApi});

  final RrhhAuthApi? authApi;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _codeController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  late final RrhhAuthApi _authApi = widget.authApi ?? AuthApiService.instance;
  String? _errorMessage;
  bool _busy = false;
  bool _mfaPending = false;
  bool _passwordChangePending = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _codeController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _errorMessage = null;
    });
    try {
      if (_passwordChangePending) {
        final password = _newPasswordController.text;
        if (password != _confirmPasswordController.text) {
          throw const AuthApiException('Las contraseñas no coinciden.');
        }
        await _authApi.changePassword(password: password);
        final user = await _authApi.restoreSession();
        if (user == null) {
          throw const AuthApiException('No se pudo restaurar la sesión.');
        }
        await _openAuthenticated(user);
        return;
      }
      if (_mfaPending) {
        final user = await _authApi.verifyMfa(_codeController.text.trim());
        if (user.mustChangePassword) {
          setState(() {
            _mfaPending = false;
            _passwordChangePending = true;
          });
          return;
        }
        await _openAuthenticated(user);
        return;
      }

      final result = await _authApi.login(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
      if (result.mfaRequired) {
        setState(() => _mfaPending = true);
        return;
      }
      final user = result.user;
      if (user == null) {
        throw const AuthApiException(
          'La API no devolvió el usuario autenticado.',
        );
      }
      if (user.mustChangePassword) {
        setState(() => _passwordChangePending = true);
        return;
      }
      await _openAuthenticated(user);
    } on AuthApiException catch (error) {
      if (mounted) setState(() => _errorMessage = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openAuthenticated(AuthUser user) async {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => AdminShell(
          role: user.role,
          userName: user.name,
          onAuthenticatedLogout: _authApi.logout,
        ),
      ),
    );
  }

  void _enterDemo() {
    FocusScope.of(context).unfocus();
    _emailController.clear();
    _passwordController.clear();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => const AdminShell(
          role: 'DEMO',
          userName: 'Invitado',
          demoReadOnly: true,
        ),
      ),
    );
  }

  void _tryLocalAttendance() {
    FocusScope.of(context).unfocus();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const MyAttendanceScreen(localTestMode: true),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 800;
          return Row(
            children: [
              if (isWide) const Expanded(child: _WelcomePanel()),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(28),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: _loginForm(isWide),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _loginForm(bool isWide) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!isWide) ...[
            const Icon(
              Icons.groups_rounded,
              size: 52,
              color: Color(0xFF079BE5),
            ),
            const SizedBox(height: 12),
            Text(
              'RRHH ADMIN',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: const Color(0xFF079BE5),
                fontWeight: FontWeight.w800,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 32),
          ],
          Text(
            _passwordChangePending
                ? 'Cambiar contraseña inicial'
                : _mfaPending
                ? 'Verificación en dos pasos'
                : 'Iniciar sesión',
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            _passwordChangePending
                ? 'La cuenta requiere una contraseña nueva antes de continuar.'
                : _mfaPending
                ? 'Ingrese el código de seis dígitos de su autenticador.'
                : 'Ingrese sus credenciales registradas en RRHH.',
            style: TextStyle(color: Colors.blueGrey.shade600),
          ),
          const SizedBox(height: 24),
          if (_passwordChangePending) ...[
            TextFormField(
              controller: _newPasswordController,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Nueva contraseña'),
              validator: (value) => value == null || value.length < 8
                  ? 'Use al menos 8 caracteres.'
                  : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _confirmPasswordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Confirmar contraseña',
              ),
              validator: (value) => value != _newPasswordController.text
                  ? 'Las contraseñas no coinciden.'
                  : null,
            ),
          ] else if (!_mfaPending) ...[
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.username],
              decoration: const InputDecoration(
                labelText: 'Correo electrónico',
                hintText: 'usuario@empresa.com',
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Ingrese su correo.'
                  : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _passwordController,
              obscureText: true,
              autofillHints: const [AutofillHints.password],
              decoration: const InputDecoration(labelText: 'Contraseña'),
              onFieldSubmitted: (_) => _submit(),
              validator: (value) => value == null || value.isEmpty
                  ? 'Ingrese su contraseña.'
                  : null,
            ),
          ] else
            TextFormField(
              controller: _codeController,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(labelText: 'Código TOTP'),
              onFieldSubmitted: (_) => _submit(),
              validator: (value) =>
                  value == null || !RegExp(r'^\d{6}$').hasMatch(value.trim())
                  ? 'Ingrese el código de seis dígitos.'
                  : null,
            ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _busy ? null : _submit,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            child: _busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    _passwordChangePending
                        ? 'Guardar contraseña'
                        : _mfaPending
                        ? 'Verificar código'
                        : 'Entrar',
                  ),
          ),
          if (_errorMessage case final errorMessage?) ...[
            const SizedBox(height: 14),
            _Notice(
              icon: Icons.lock_outline,
              color: const Color(0xFF9A5A00),
              background: const Color(0xFFFFF4E5),
              text: errorMessage,
            ),
          ],
          const SizedBox(height: 12),
          if (_mfaPending)
            TextButton(
              onPressed: _busy
                  ? null
                  : () => setState(() {
                      _mfaPending = false;
                      _codeController.clear();
                      _errorMessage = null;
                    }),
              child: const Text('Volver al inicio de sesión'),
            )
          else ...[
            TextButton(
              onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'La recuperación requiere configurar el servidor de RRHH.',
                  ),
                ),
              ),
              child: const Text('¿Olvidó su contraseña?'),
            ),
            const Divider(height: 28),
            OutlinedButton.icon(
              onPressed: _enterDemo,
              icon: const Icon(Icons.visibility_outlined),
              label: const Text('Entrar en modo demostración'),
            ),
            const SizedBox(height: 6),
            Text(
              'Solo lectura. No valida credenciales y no registra marcaciones.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.blueGrey.shade600),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _tryLocalAttendance,
              icon: const Icon(Icons.fingerprint),
              label: const Text('Probar marcación local'),
            ),
            const SizedBox(height: 6),
            Text(
              'Prueba no autenticada: guarda eventos solo en este teléfono.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.blueGrey.shade600),
            ),
          ],
        ],
      ),
    );
  }
}

class _WelcomePanel extends StatelessWidget {
  const _WelcomePanel();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF079BE5),
      padding: const EdgeInsets.all(48),
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'RRHH ADMIN',
              style: TextStyle(
                color: Colors.white,
                fontSize: 30,
                fontWeight: FontWeight.w800,
                letterSpacing: 3,
              ),
            ),
            SizedBox(height: 18),
            Text(
              'Gestión de recursos humanos en un solo lugar',
              style: TextStyle(
                color: Colors.white,
                fontSize: 25,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 14),
            Text(
              'Empleados, asistencia, nómina, vacaciones y reclutamiento.',
              style: TextStyle(color: Colors.white, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.icon,
    required this.color,
    required this.background,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final Color background;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: TextStyle(color: color)),
          ),
        ],
      ),
    );
  }
}
