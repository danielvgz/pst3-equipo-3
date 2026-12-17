import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'dashboard_screen.dart';
import 'employees_screen.dart';
import 'login_screen.dart';
import 'modules_screen.dart';
import 'expanded_views_screen.dart';
import 'my_attendance_screen.dart';
import '../services/auth_api_service.dart';
import 'remote_employees_screen.dart';

const _menuItems = [
  _MenuItem('Tablero', Icons.dashboard_outlined),
  _MenuItem('Fichas de empleados', Icons.badge_outlined),
  _MenuItem('Contratos', Icons.description_outlined),
  _MenuItem('Documentos', Icons.folder_open_outlined),
  _MenuItem('Departamentos', Icons.apartment_outlined),
  _MenuItem('Cargos', Icons.work_outline),
  _MenuItem('Sucursales', Icons.location_city_outlined),
  _MenuItem('Horarios y turnos', Icons.calendar_month_outlined),
  _MenuItem('Marcaciones', Icons.punch_clock_outlined),
  _MenuItem('Ausencias', Icons.person_off_outlined),
  _MenuItem('Mi marcación', Icons.fingerprint),
  _MenuItem('Conceptos', Icons.category_outlined),
  _MenuItem('Cálculo de nómina', Icons.calculate_outlined),
  _MenuItem('Recibos de pago', Icons.receipt_long_outlined),
  _MenuItem('Prestaciones', Icons.volunteer_activism_outlined),
  _MenuItem('Solicitudes', Icons.request_page_outlined),
  _MenuItem('Calendario', Icons.calendar_today_outlined),
  _MenuItem('Saldos', Icons.account_balance_wallet_outlined),
  _MenuItem('Vacantes', Icons.work_history_outlined),
  _MenuItem('Candidatos', Icons.people_alt_outlined),
  _MenuItem('Evaluaciones', Icons.fact_check_outlined),
  _MenuItem('Cursos', Icons.menu_book_outlined),
  _MenuItem('Reportes', Icons.bar_chart_outlined),
  _MenuItem('Configuración', Icons.settings_outlined),
  _MenuItem('Ayuda', Icons.help_outline),
  _MenuItem('Usuarios', Icons.manage_accounts_outlined),
  _MenuItem('Perfiles y permisos', Icons.admin_panel_settings_outlined),
  _MenuItem('Bitácora y auditoría', Icons.policy_outlined),
  _MenuItem('Mensajes', Icons.mail_outline),
  _MenuItem('Notificaciones', Icons.notifications_none),
  _MenuItem('Mi perfil', Icons.person_outline),
  _MenuItem('Cuentas y seguridad', Icons.phonelink_lock_outlined),
];

class AdminShell extends StatefulWidget {
  const AdminShell({
    super.key,
    this.role = 'ADMIN',
    this.userName = 'admin',
    this.demoReadOnly = false,
    this.onAuthenticatedLogout,
  });

  final String role;
  final String userName;
  final bool demoReadOnly;
  final Future<void> Function()? onAuthenticatedLogout;

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _selectedIndex = 0;

  void _select(int index) {
    setState(() => _selectedIndex = index);
    if (MediaQuery.sizeOf(context).width < 900) {
      Navigator.of(context).pop();
    }
  }

  void _openMenuItem(String label) {
    final index = _menuItems.indexWhere((item) => item.label == label);
    if (index != -1) setState(() => _selectedIndex = index);
  }

  void _handleLogout() {
    unawaited(_logout());
  }

  Future<void> _logout() async {
    try {
      await widget.onAuthenticatedLogout?.call();
    } on AuthApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }

    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 900;
    final content = switch (_menuItems[_selectedIndex].label) {
      'Tablero' => const DashboardScreen(),
      'Fichas de empleados' =>
        widget.demoReadOnly
            ? const EmployeesScreen()
            : RemoteEmployeesScreen(
                allowWrite: widget.role == 'RRHH',
                ownOnly: widget.role == 'EMPLEADOS',
              ),
      'Departamentos' ||
      'Cargos' ||
      'Sucursales' => const ModulesScreen(moduleIndex: 2),
      'Horarios y turnos' || 'Ausencias' => const ModulesScreen(moduleIndex: 3),
      'Mi marcación' ||
      'Marcaciones' => MyAttendanceScreen(readOnly: widget.demoReadOnly),
      'Conceptos' ||
      'Cálculo de nómina' ||
      'Recibos de pago' ||
      'Prestaciones' => const ModulesScreen(moduleIndex: 4),
      'Solicitudes' ||
      'Calendario' ||
      'Saldos' => const ModulesScreen(moduleIndex: 5),
      'Vacantes' || 'Candidatos' => const ModulesScreen(moduleIndex: 6),
      'Evaluaciones' || 'Cursos' => const ModulesScreen(moduleIndex: 7),
      'Reportes' => const ModulesScreen(moduleIndex: 8),
      final label => ExpandedViewsScreen(key: ValueKey(label), view: label),
    };

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF079BE5),
        foregroundColor: Colors.white,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'NOMBRE DE LA EMPRESA',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            Text('Sucursal principal', style: TextStyle(fontSize: 11)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Mensajes',
            onPressed: () => _openMenuItem('Mensajes'),
            icon: const Icon(Icons.mail_outline),
          ),
          IconButton(
            tooltip: 'Notificaciones',
            onPressed: () => _openMenuItem('Notificaciones'),
            icon: const Icon(Icons.notifications_none),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: PopupMenuButton<String>(
              tooltip: 'Menú de perfil',
              offset: const Offset(0, 48),
              color: Colors.white,
              onSelected: (value) {
                switch (value) {
                  case 'perfil':
                    _openMenuItem('Mi perfil');
                  case 'clave':
                    _openMenuItem('Cuentas y seguridad');
                  case 'preferencias':
                    _openMenuItem('Configuración');
                  case 'mensajes':
                    _openMenuItem('Mensajes');
                  case 'notificaciones':
                    _openMenuItem('Notificaciones');
                  case 'cerrar':
                    _handleLogout();
                }
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  enabled: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.userName,
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        widget.role,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.blueGrey,
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuDivider(),
                PopupMenuItem(
                  value: 'perfil',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.person_outline),
                    title: Text('Mi perfil'),
                  ),
                ),
                PopupMenuItem(
                  value: 'clave',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.key_outlined),
                    title: Text('Cambiar contraseña'),
                  ),
                ),
                PopupMenuItem(
                  value: 'preferencias',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.settings_outlined),
                    title: Text('Preferencias'),
                  ),
                ),
                PopupMenuItem(
                  value: 'mensajes',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.mail_outline),
                    title: Text('Mensajes'),
                  ),
                ),
                PopupMenuItem(
                  value: 'notificaciones',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.notifications_none),
                    title: Text('Notificaciones'),
                  ),
                ),
                PopupMenuDivider(),
                PopupMenuItem(
                  value: 'cerrar',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.logout, color: Colors.red),
                    title: Text(
                      'Cerrar sesión',
                      style: TextStyle(color: Colors.red),
                    ),
                  ),
                ),
              ],
              child: CircleAvatar(
                radius: 17,
                backgroundColor: Colors.white,
                child: Text(
                  widget.demoReadOnly
                      ? 'DE'
                      : widget.role == 'CONSULTA'
                      ? 'CO'
                      : 'AD',
                  style: const TextStyle(color: Color(0xFF079BE5)),
                ),
              ),
            ),
          ),
        ],
      ),
      drawer: isWide
          ? null
          : Drawer(
              child: SafeArea(
                child: _Sidebar(
                  selectedIndex: _selectedIndex,
                  onSelect: _select,
                  onLogout: _handleLogout,
                  role: widget.role,
                  userName: widget.userName,
                  demoReadOnly: widget.demoReadOnly,
                ),
              ),
            ),
      body: Row(
        children: [
          if (isWide)
            SizedBox(
              width: 245,
              child: _Sidebar(
                selectedIndex: _selectedIndex,
                onSelect: (index) => setState(() => _selectedIndex = index),
                onLogout: _handleLogout,
                role: widget.role,
                userName: widget.userName,
                demoReadOnly: widget.demoReadOnly,
              ),
            ),
          Expanded(
            child: Column(
              children: [
                if (widget.demoReadOnly)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    color: const Color(0xFFFFF4E5),
                    child: const Text(
                      'MODO DEMOSTRACIÓN · solo lectura · sesión no autenticada',
                      style: TextStyle(
                        color: Color(0xFF9A5A00),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                if (!isWide)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Builder(
                      builder: (context) => IconButton(
                        tooltip: 'Abrir menú',
                        onPressed: () => Scaffold.of(context).openDrawer(),
                        icon: const Icon(Icons.menu),
                      ),
                    ),
                  ),
                Expanded(child: content),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.selectedIndex,
    required this.onSelect,
    required this.onLogout,
    required this.role,
    required this.userName,
    required this.demoReadOnly,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onLogout;
  final String role;
  final String userName;
  final bool demoReadOnly;

  bool _isAllowed(String label) {
    if (demoReadOnly) {
      return const {'Tablero', 'Reportes', 'Mi marcación'}.contains(label);
    }
    if (role == 'RRHH' || role == 'ADMIN' || role == 'ADMINISTRADOR') {
      return true;
    }
    if (role == 'DIRECCION') {
      return const {
        'Tablero',
        'Fichas de empleados',
        'Contratos',
        'Documentos',
        'Departamentos',
        'Cargos',
        'Sucursales',
        'Horarios y turnos',
        'Marcaciones',
        'Ausencias',
        'Reportes',
        'Mi perfil',
      }.contains(label);
    }
    if (role == 'EMPLEADOS') {
      return const {
        'Tablero',
        'Fichas de empleados',
        'Mi marcación',
        'Mi perfil',
      }.contains(label);
    }
    if (role == 'CONSULTA') {
      return const {
        'Tablero',
        'Empleados',
        'Fichas de empleados',
        'Contratos',
        'Organización',
        'Departamentos',
        'Cargos',
        'Sucursales',
        'Reportes',
        'Mi perfil',
        'Mi marcación',
      }.contains(label);
    }
    if (role == 'SUPERVISOR') {
      return const {
        'Tablero',
        'Empleados',
        'Fichas de empleados',
        'Contratos',
        'Asistencia',
        'Mi marcación',
        'Horarios y turnos',
        'Marcaciones',
        'Ausencias',
        'Vacaciones y permisos',
        'Solicitudes',
        'Historial de permisos',
        'Reportes',
        'Mi perfil',
      }.contains(label);
    }
    return !const {
      'Usuarios',
      'Perfiles y permisos',
      'Bitácora y auditoría',
      'Configuración',
    }.contains(label);
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
            color: const Color(0xFF079BE5),
            child: const Text(
              'RRHH ADMIN',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: 2,
              ),
            ),
          ),
          Expanded(
            child: ListView(
              primary: false,
              padding: const EdgeInsets.symmetric(vertical: 12),
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Text('Menú principal'),
                ),
                for (var index = 0; index < _menuItems.length; index++)
                  if (_isAllowed(_menuItems[index].label))
                    ListTile(
                      dense: true,
                      leading: Icon(_menuItems[index].icon, size: 20),
                      title: Text(
                        _menuItems[index].label,
                        style: const TextStyle(fontSize: 13),
                      ),
                      selected: selectedIndex == index,
                      selectedColor: const Color(0xFF079BE5),
                      selectedTileColor: const Color(0xFFEAF7FE),
                      onTap: () => onSelect(index),
                    ),
                const Divider(indent: 16, endIndent: 16),
                ListTile(
                  dense: true,
                  leading: const Icon(
                    Icons.logout,
                    color: Colors.red,
                    size: 20,
                  ),
                  title: const Text(
                    'Cerrar sesión',
                    style: TextStyle(color: Colors.red, fontSize: 13),
                  ),
                  onTap: onLogout,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuItem {
  const _MenuItem(this.label, this.icon);

  final String label;
  final IconData icon;
}
