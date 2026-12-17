import 'package:material_ui/material_ui.dart';

import '../services/auth_api_service.dart';

class RemoteEmployeesScreen extends StatefulWidget {
  const RemoteEmployeesScreen({
    super.key,
    this.authApi,
    this.allowWrite = false,
    this.ownOnly = false,
  });
  final RrhhAuthApi? authApi;
  final bool allowWrite;
  final bool ownOnly;

  @override
  State<RemoteEmployeesScreen> createState() => _RemoteEmployeesScreenState();
}

class _RemoteEmployeesScreenState extends State<RemoteEmployeesScreen> {
  late final RrhhAuthApi _api = widget.authApi ?? AuthApiService.instance;
  late Future<List<Map<String, dynamic>>> _employees;

  @override
  void initState() {
    super.initState();
    _employees = _loadWorkers();
  }

  Future<List<Map<String, dynamic>>> _loadWorkers() async {
    if (widget.ownOnly) {
      final worker = await _api.myEmployee();
      return [worker];
    }
    return _api.employees();
  }

  void _reload() => setState(() => _employees = _loadWorkers());

  Future<void> _editEmployee([Map<String, dynamic>? employee]) async {
    try {
      final catalogs = await _api.workerCatalogs();
      if (!mounted) return;
      final result = await showDialog<Map<String, Object?>>(
        context: context,
        builder: (_) => _WorkerDialog(catalogs: catalogs, employee: employee),
      );
      if (result == null) return;
      if (employee == null) {
        await _api.createEmployee(result);
      } else {
        await _api.updateEmployee(employee['id'] as int, result);
      }
      _reload();
    } on AuthApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  Future<void> _delete(Map<String, dynamic> employee) async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Desactivar trabajador'),
        content: Text('¿Desactivar a ${employee['name']}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Desactivar'),
          ),
        ],
      ),
    );
    if (accepted != true) {
      return;
    }
    try {
      await _api.deleteEmployee(employee['id'] as int);
      _reload();
    } on AuthApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _employees,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          final error = snapshot.error;
          final message = error is AuthApiException
              ? error.message
              : 'No se pudieron cargar los trabajadores desde la API.';
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.cloud_off_outlined, size: 40),
                  const SizedBox(height: 12),
                  Text(message, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _reload,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Reintentar'),
                  ),
                ],
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final employees = snapshot.data!;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.ownOnly
                        ? 'Mi expediente'
                        : 'Trabajadores de PostgreSQL',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
                IconButton(
                  tooltip: 'Actualizar',
                  onPressed: _reload,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            Text('${employees.length} registros recibidos desde la API.'),
            if (widget.allowWrite)
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  onPressed: () => _editEmployee(),
                  icon: const Icon(Icons.add),
                  label: const Text('Nuevo trabajador'),
                ),
              ),
            if (employees.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text('No hay trabajadores registrados.'),
              ),
            for (final employee in employees)
              Card(
                color: Colors.white,
                child: ListTile(
                  onTap: widget.allowWrite
                      ? () => _editEmployee(employee)
                      : null,
                  leading: const CircleAvatar(
                    child: Icon(Icons.badge_outlined),
                  ),
                  title: Text('${employee['name'] ?? 'Sin nombre'}'),
                  subtitle: Text(
                    [
                          employee['code'],
                          employee['position'],
                          employee['department'],
                          employee['sede'],
                        ]
                        .where((value) => value != null && '$value'.isNotEmpty)
                        .join(' · '),
                  ),
                  trailing: widget.allowWrite
                      ? IconButton(
                          tooltip: 'Desactivar',
                          icon: const Icon(Icons.person_off_outlined),
                          onPressed: () => _delete(employee),
                        )
                      : Text('${employee['status'] ?? ''}'),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _WorkerDialog extends StatefulWidget {
  const _WorkerDialog({required this.catalogs, this.employee});
  final Map<String, dynamic> catalogs;
  final Map<String, dynamic>? employee;

  @override
  State<_WorkerDialog> createState() => _WorkerDialogState();
}

class _WorkerDialogState extends State<_WorkerDialog> {
  final _key = GlobalKey<FormState>();
  late final _code = TextEditingController(
    text: widget.employee?['code']?.toString() ?? '',
  );
  late final _cedula = TextEditingController(
    text: widget.employee?['cedula']?.toString() ?? '',
  );
  late final _first = TextEditingController(
    text: widget.employee?['nombres']?.toString() ?? '',
  );
  late final _last = TextEditingController(
    text: widget.employee?['apellidos']?.toString() ?? '',
  );
  late final _email = TextEditingController(
    text: widget.employee?['email']?.toString() ?? '',
  );
  late final _phone = TextEditingController(
    text: widget.employee?['telefono']?.toString() ?? '',
  );
  late int? _siteId = (widget.employee?['sede_id'] as num?)?.toInt();

  List<Map<String, dynamic>> _items(String key) =>
      (widget.catalogs[key] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();

  @override
  void dispose() {
    _code.dispose();
    _cedula.dispose();
    _first.dispose();
    _last.dispose();
    _email.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sites = _items('sedes');
    return AlertDialog(
      title: Text(
        widget.employee == null ? 'Nuevo trabajador' : 'Editar trabajador',
      ),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _key,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _field(_code, 'Código biométrico'),
                _field(_cedula, 'Cédula'),
                _field(_first, 'Nombres'),
                _field(_last, 'Apellidos'),
                _field(_email, 'Correo', required: false),
                _field(_phone, 'Teléfono', required: false),
                DropdownButtonFormField<int>(
                  initialValue: sites.any((site) => site['id'] == _siteId)
                      ? _siteId
                      : null,
                  decoration: const InputDecoration(labelText: 'Sede'),
                  items: sites
                      .map(
                        (site) => DropdownMenuItem<int>(
                          value: (site['id'] as num).toInt(),
                          child: Text('${site['nombre']}'),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => setState(() => _siteId = value),
                  validator: (value) =>
                      value == null ? 'Seleccione una sede.' : null,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _save, child: const Text('Guardar')),
      ],
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool required = true,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextFormField(
      controller: controller,
      decoration: InputDecoration(labelText: label),
      validator: (value) => required && (value == null || value.trim().isEmpty)
          ? 'Campo obligatorio.'
          : null,
    ),
  );

  void _save() {
    if (!_key.currentState!.validate()) return;
    Navigator.pop(context, <String, Object?>{
      'sede_id': _siteId,
      'code': _code.text.trim(),
      'cedula': _cedula.text.trim(),
      'nombres': _first.text.trim(),
      'apellidos': _last.text.trim(),
      'email': _email.text.trim().isEmpty ? null : _email.text.trim(),
      'telefono': _phone.text.trim().isEmpty ? null : _phone.text.trim(),
      'status': widget.employee?['status'] ?? 'Activo',
      'activo': widget.employee?['active'] ?? true,
    });
  }
}
