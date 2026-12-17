import 'package:material_ui/material_ui.dart';

class ExpandedViewsScreen extends StatefulWidget {
  const ExpandedViewsScreen({required this.view, super.key});

  final String view;

  @override
  State<ExpandedViewsScreen> createState() => _ExpandedViewsScreenState();
}

class _ExpandedViewsScreenState extends State<ExpandedViewsScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String get _title => widget.view;

  List<_ViewColumn> get _columns => switch (widget.view) {
    'Mensajes' => const [
      _ViewColumn('De', 'María Pérez'),
      _ViewColumn('Asunto', 'Cambio de turno'),
      _ViewColumn('Fecha', '05/12/2026'),
      _ViewColumn('Estado', 'Nuevo'),
    ],
    'Notificaciones' => const [
      _ViewColumn('Tipo', 'Solicitud'),
      _ViewColumn('Mensaje', 'Solicitud pendiente de aprobación'),
      _ViewColumn('Fecha', '05/12/2026'),
      _ViewColumn('Estado', 'Sin leer'),
    ],
    'Cargos' => const [
      _ViewColumn('Código', 'CG-01'),
      _ViewColumn('Cargo', 'Cocinera'),
      _ViewColumn('Departamento', 'Cocina'),
      _ViewColumn('Sueldo base', r'$ 320'),
      _ViewColumn('Estado', 'Activo'),
    ],
    'Sucursales' => const [
      _ViewColumn('Código', 'S-01'),
      _ViewColumn('Sucursal', 'Sucursal principal'),
      _ViewColumn('Ciudad', 'San Carlos'),
      _ViewColumn('Teléfono', '0000-000-0000'),
      _ViewColumn('Estado', 'Activa'),
    ],
    'Contratos' => const [
      _ViewColumn('N.º', 'C-001'),
      _ViewColumn('Empleado', 'María Pérez'),
      _ViewColumn('Tipo', 'Indeterminado'),
      _ViewColumn('Inicio', '10/03/2024'),
      _ViewColumn('Estado', 'Vigente'),
    ],
    'Horarios y turnos' => const [
      _ViewColumn('Turno', 'Mañana'),
      _ViewColumn('Entrada', '07:00'),
      _ViewColumn('Salida', '15:00'),
      _ViewColumn('Descanso', '60 min'),
      _ViewColumn('Días', 'Lun–Sáb'),
    ],
    'Marcaciones' => const [
      _ViewColumn('Fecha', '05/12/2026'),
      _ViewColumn('Empleado', 'María Pérez'),
      _ViewColumn('Turno', 'Mañana'),
      _ViewColumn('Entrada', '06:58'),
      _ViewColumn('Estado', 'A tiempo'),
    ],
    'Ausencias' => const [
      _ViewColumn('Empleado', 'Luis Torres'),
      _ViewColumn('Motivo', 'Enfermedad'),
      _ViewColumn('Desde', '05/12/2026'),
      _ViewColumn('Hasta', '06/12/2026'),
      _ViewColumn('Justificada', 'Sí'),
    ],
    'Solicitudes' => const [
      _ViewColumn('N.º', 'S-210'),
      _ViewColumn('Empleado', 'María Pérez'),
      _ViewColumn('Tipo', 'Vacaciones'),
      _ViewColumn('Desde', '10/12/2026'),
      _ViewColumn('Estado', 'Pendiente'),
    ],
    'Historial de permisos' => const [
      _ViewColumn('Fecha', '05/12/2026'),
      _ViewColumn('Usuario', 'admin@empresa.com'),
      _ViewColumn('Permiso', 'Vacaciones'),
      _ViewColumn('Movimiento', 'Otorgado'),
      _ViewColumn('Detalle', 'Solicitud aprobada'),
    ],
    'Usuarios' => const [
      _ViewColumn('Usuario', 'admin'),
      _ViewColumn('Nombre', 'Nombre Usuario'),
      _ViewColumn('Perfil', 'ADMIN'),
      _ViewColumn('Sucursal', 'Todas'),
      _ViewColumn('Estado', 'Habilitado'),
    ],
    'Perfiles y permisos' => const [
      _ViewColumn('Perfil', 'ADMIN'),
      _ViewColumn('Descripción', 'Administración completa'),
      _ViewColumn('Usuarios', '1'),
      _ViewColumn('Estado', 'Habilitado'),
    ],
    'Bitácora y auditoría' => const [
      _ViewColumn('Fecha', '05/12/2026'),
      _ViewColumn('Usuario', 'admin@empresa.com'),
      _ViewColumn('Módulo', 'Configuración'),
      _ViewColumn('Acción', 'Actualizó registro'),
      _ViewColumn('Resultado', 'Exitoso'),
    ],
    'Documentos' => const [
      _ViewColumn('Empleado', 'María Pérez'),
      _ViewColumn('Documento', 'Cédula'),
      _ViewColumn('Tipo', 'Identidad'),
      _ViewColumn('Vence', 'No vence'),
      _ViewColumn('Estado', 'Vigente'),
    ],
    'Reportes' => const [
      _ViewColumn('Reporte', 'Listado de empleados'),
      _ViewColumn('Descripción', 'Datos laborales y de contacto'),
      _ViewColumn('Formato', 'PDF / Excel / CSV'),
    ],
    'Configuración' => const [
      _ViewColumn('Configuración', 'Datos de la empresa'),
      _ViewColumn('Valor', 'Nombre de la empresa'),
      _ViewColumn('Estado', 'Guardado'),
    ],
    'Mi perfil' => const [
      _ViewColumn('Nombre', 'Nombre Usuario'),
      _ViewColumn('Correo', 'usuario@empresa.com'),
      _ViewColumn('Perfil', 'ADMIN'),
      _ViewColumn('Estado 2FA', 'Activo'),
    ],
    'Cuentas y seguridad' => const [
      _ViewColumn('Acción', 'Verificación en dos pasos'),
      _ViewColumn('Estado', 'Activo'),
      _ViewColumn('Acción 2', 'Cambiar contraseña'),
    ],
    _ => const [
      _ViewColumn('Elemento', 'Registro de ejemplo'),
      _ViewColumn('Descripción', 'Vista móvil disponible'),
      _ViewColumn('Estado', 'Activo'),
    ],
  };

  List<_ViewRow> get _rows => switch (widget.view) {
    'Mensajes' => const [
      _ViewRow(['María Pérez', 'Cambio de turno', '05/12/2026', 'Nuevo']),
      _ViewRow([
        'José Rodríguez',
        'Consulta de vacaciones',
        '04/12/2026',
        'Leído',
      ]),
    ],
    'Notificaciones' => const [
      _ViewRow([
        'Solicitud',
        'Solicitud pendiente de aprobación',
        '05/12/2026',
        'Sin leer',
      ]),
      _ViewRow([
        'Asistencia',
        'Se registró una tardanza',
        '05/12/2026',
        'Leída',
      ]),
    ],
    'Cargos' => const [
      _ViewRow(['CG-01', 'Cocinera', 'Cocina', r'$ 320', 'Activo']),
      _ViewRow(['CG-02', 'Parrillero', 'Cocina', r'$ 360', 'Activo']),
      _ViewRow(['CG-03', 'Mesonero', 'Salón', r'$ 300', 'Activo']),
      _ViewRow(['CG-04', 'Cajera', 'Administración', r'$ 330', 'Activo']),
      _ViewRow(['CG-05', 'Chofer', 'Logística', r'$ 340', 'Sin ocupar']),
    ],
    'Sucursales' => const [
      _ViewRow([
        'S-01',
        'Sucursal principal',
        'San Carlos',
        '0000-000-0000',
        'Activo',
      ]),
      _ViewRow([
        'S-02',
        'Sucursal central',
        'San Carlos',
        '0000-000-0000',
        'Activo',
      ]),
    ],
    'Contratos' => const [
      _ViewRow([
        'C-001',
        'María Pérez',
        'Indeterminado',
        '10/03/2024',
        'Vigente',
      ]),
      _ViewRow([
        'C-002',
        'José Rodríguez',
        'Determinado',
        '01/06/2026',
        'Por vencer',
      ]),
      _ViewRow([
        'C-003',
        'Ana Gómez',
        'Indeterminado',
        '15/01/2025',
        'Vigente',
      ]),
      _ViewRow(['C-004', 'Luis Torres', 'Por obra', '01/09/2026', 'Vigente']),
      _ViewRow([
        'C-005',
        'Carla Mendoza',
        'Determinado',
        '01/01/2026',
        'Vencido',
      ]),
    ],
    'Horarios y turnos' => const [
      _ViewRow(['Mañana', '07:00', '15:00', '60 min', 'Lun–Sáb']),
      _ViewRow(['Tarde', '15:00', '23:00', '60 min', 'Lun–Sáb']),
      _ViewRow(['Noche', '23:00', '07:00', '60 min', 'Lun–Vie']),
    ],
    'Marcaciones' => const [
      _ViewRow(['05/12/2026', 'María Pérez', 'Mañana', '06:58', 'A tiempo']),
      _ViewRow(['05/12/2026', 'José Rodríguez', 'Tarde', '15:12', 'Tardanza']),
      _ViewRow(['05/12/2026', 'Ana Gómez', 'Mañana', '07:00', 'A tiempo']),
      _ViewRow(['05/12/2026', 'Luis Torres', 'Mañana', '—', 'Ausente']),
    ],
    'Ausencias' => const [
      _ViewRow(['Luis Torres', 'Enfermedad', '05/12/2026', '06/12/2026', 'Sí']),
      _ViewRow([
        'Carla Mendoza',
        'Sin aviso',
        '01/12/2026',
        '01/12/2026',
        'No',
      ]),
      _ViewRow([
        'Pedro Silva',
        'Trámite personal',
        '28/11/2026',
        '28/11/2026',
        'Sí',
      ]),
    ],
    'Solicitudes' => const [
      _ViewRow([
        'S-210',
        'María Pérez',
        'Vacaciones',
        '10/12/2026',
        'Pendiente',
      ]),
      _ViewRow([
        'S-209',
        'José Rodríguez',
        'Permiso médico',
        '08/12/2026',
        'Aprobado',
      ]),
      _ViewRow([
        'S-208',
        'Ana Gómez',
        'Cambio de turno',
        '07/12/2026',
        'Pendiente',
      ]),
    ],
    'Historial de permisos' => const [
      _ViewRow([
        '05/12/2026',
        'admin@empresa.com',
        'Vacaciones',
        'Otorgado',
        'Solicitud aprobada',
      ]),
      _ViewRow([
        '06/12/2026',
        'rrhh@empresa.com',
        'Nómina',
        'Ejecutado',
        'Período procesado',
      ]),
      _ViewRow([
        '07/12/2026',
        'supervisor@empresa.com',
        'Empleados',
        'Actualizado',
        'Cargo cambiado',
      ]),
    ],
    'Usuarios' => const [
      _ViewRow(['admin', 'Nombre Usuario', 'ADMIN', 'Todas', 'Habilitado']),
      _ViewRow(['rrhh01', 'Ana Gómez', 'RRHH', 'Principal', 'Habilitado']),
      _ViewRow([
        'super01',
        'Pedro Silva',
        'SUPERVISOR',
        'Principal',
        'Habilitado',
      ]),
      _ViewRow([
        'temp01',
        'Usuario temporal',
        'CONSULTA',
        'Centro',
        'Deshabilitado',
      ]),
    ],
    'Perfiles y permisos' => const [
      _ViewRow(['ADMIN', 'Administración completa', '1', 'Habilitado']),
      _ViewRow(['RRHH', 'Análisis de RRHH', '1', 'Habilitado']),
      _ViewRow(['SUPERVISOR', 'Supervisión de área', '1', 'Habilitado']),
      _ViewRow(['CONSULTA', 'Solo lectura', '1', 'Deshabilitado']),
    ],
    'Bitácora y auditoría' => const [
      _ViewRow([
        '05/12/2026 11:19',
        'admin@empresa.com',
        'Configuración',
        'Actualizó registro',
        'Exitoso',
      ]),
      _ViewRow([
        '05/12/2026 11:05',
        'rrhh@empresa.com',
        'Empleados',
        'Editó empleado',
        'Exitoso',
      ]),
      _ViewRow([
        '05/12/2026 10:56',
        'supervisor@empresa.com',
        'Asistencia',
        'Registró marcación',
        'Exitoso',
      ]),
    ],
    'Documentos' => const [
      _ViewRow(['María Pérez', 'Cédula', 'Identidad', 'No vence', 'Vigente']),
      _ViewRow([
        'José Rodríguez',
        'Contrato',
        'Laboral',
        '31/12/2026',
        'Por vencer',
      ]),
      _ViewRow(['Ana Gómez', 'Carnet', 'Interno', '12/06/2027', 'Vigente']),
    ],
    'Reportes' => const [
      _ViewRow([
        'Listado de empleados',
        'Datos laborales y de contacto',
        'PDF / Excel / CSV',
      ]),
      _ViewRow([
        'Asistencia mensual',
        'Horas, tardanzas y ausencias',
        'PDF / Excel / CSV',
      ]),
      _ViewRow([
        'Resumen de nómina',
        'Asignaciones y deducciones',
        'PDF / Excel / CSV',
      ]),
      _ViewRow([
        'Vacaciones y permisos',
        'Saldos y solicitudes',
        'PDF / Excel / CSV',
      ]),
    ],
    'Configuración' => const [
      _ViewRow(['Datos de la empresa', 'Nombre de la empresa', 'Guardado']),
      _ViewRow(['Sucursal principal', 'Sucursal principal', 'Guardado']),
      _ViewRow(['Moneda', 'USD', 'Guardado']),
    ],
    'Mi perfil' => const [
      _ViewRow(['Nombre Usuario', 'usuario@empresa.com', 'ADMIN', 'Activo']),
    ],
    'Cuentas y seguridad' => const [
      _ViewRow(['Verificación en dos pasos', 'Activo', 'Google Authenticator']),
      _ViewRow(['Contraseña', 'Vigente', 'Cambiar']),
      _ViewRow(['Sesiones', '1 activa', 'Cerrar todas']),
    ],
    _ => const [
      _ViewRow(['Registro de ejemplo', 'Vista móvil disponible', 'Activo']),
    ],
  };

  Future<void> _openAction([List<String>? values]) async {
    final formValues = await showDialog<List<String>>(
      context: context,
      builder: (_) => _SimpleFormDialog(
        title: 'Nuevo $_title'.replaceAll('Historial de ', ''),
        fields: _formFields,
      ),
    );
    if (formValues == null || !mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('$_title actualizado localmente')));
  }

  List<String> get _formFields => switch (widget.view) {
    'Cargos' => const [
      'Código',
      'Cargo',
      'Departamento',
      'Sueldo base',
      'Estado',
    ],
    'Sucursales' => const [
      'Código',
      'Sucursal',
      'Ciudad',
      'Teléfono',
      'Estado',
    ],
    'Contratos' => const [
      'Número',
      'Empleado',
      'Tipo',
      'Inicio',
      'Vencimiento',
    ],
    'Horarios y turnos' => const [
      'Turno',
      'Entrada',
      'Salida',
      'Descanso',
      'Días',
    ],
    'Marcaciones' => const ['Fecha', 'Empleado', 'Turno', 'Entrada', 'Salida'],
    'Ausencias' => const [
      'Empleado',
      'Motivo',
      'Desde',
      'Hasta',
      'Justificada',
    ],
    'Solicitudes' => const ['Empleado', 'Tipo', 'Desde', 'Hasta', 'Motivo'],
    'Usuarios' => const ['Usuario', 'Nombre', 'Perfil', 'Sucursal', 'Estado'],
    'Perfiles y permisos' => const ['Perfil', 'Descripción', 'Estado'],
    'Documentos' => const [
      'Empleado',
      'Documento',
      'Tipo',
      'Fecha de vencimiento',
      'Notas',
    ],
    'Mi perfil' => const ['Nombre', 'Apellido', 'Correo', 'Teléfono'],
    'Configuración' => const ['Nombre de empresa', 'Sucursal', 'Moneda'],
    _ => const ['Nombre', 'Descripción', 'Estado'],
  };

  bool get _canCreate => !const [
    'Reportes',
    'Bitácora y auditoría',
    'Historial de permisos',
    'Mi perfil',
    'Cuentas y seguridad',
  ].contains(widget.view);

  @override
  Widget build(BuildContext context) {
    final query = _search.text.toLowerCase();
    final rows = _rows.where((row) {
      return query.isEmpty ||
          row.values.join(' ').toLowerCase().contains(query);
    }).toList();
    final isCompact = MediaQuery.sizeOf(context).width < 700;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Inicio / $_title',
          style: TextStyle(color: Colors.blueGrey.shade600, fontSize: 12),
        ),
        const SizedBox(height: 8),
        if (isCompact)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_title, style: Theme.of(context).textTheme.headlineSmall),
              if (_canCreate) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _openAction,
                    icon: const Icon(Icons.add),
                    label: Text(_createLabel),
                  ),
                ),
              ],
            ],
          )
        else
          Row(
            children: [
              Expanded(
                child: Text(
                  _title,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              if (_canCreate)
                FilledButton.icon(
                  onPressed: _openAction,
                  icon: const Icon(Icons.add),
                  label: Text(_createLabel),
                ),
            ],
          ),
        const SizedBox(height: 14),
        Card(
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    hintText: 'Buscar...',
                    prefixIcon: Icon(Icons.search),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                if (isCompact)
                  Column(
                    children: [
                      for (final row in rows)
                        _MobileRow(columns: _columns, row: row),
                    ],
                  )
                else
                  _DesktopTable(columns: _columns, rows: rows),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String get _createLabel => switch (widget.view) {
    'Cargos' => 'Nuevo cargo',
    'Sucursales' => 'Nueva sucursal',
    'Contratos' => 'Nuevo contrato',
    'Horarios y turnos' => 'Nuevo turno',
    'Marcaciones' => 'Registrar marcación',
    'Ausencias' => 'Registrar ausencia',
    'Solicitudes' => 'Nueva solicitud',
    'Usuarios' => 'Nuevo usuario',
    'Perfiles y permisos' => 'Nuevo perfil',
    'Documentos' => 'Subir documento',
    'Configuración' => 'Guardar configuración',
    _ => 'Nuevo registro',
  };
}

class _MobileRow extends StatelessWidget {
  const _MobileRow({required this.columns, required this.row});

  final List<_ViewColumn> columns;
  final _ViewRow row;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: Color(0xFFE5E8EC)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            for (var index = 0; index < row.values.length; index++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 110,
                      child: Text(
                        '${columns[index].label}:',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        row.values[index],
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _DesktopTable extends StatelessWidget {
  const _DesktopTable({required this.columns, required this.rows});

  final List<_ViewColumn> columns;
  final List<_ViewRow> rows;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          color: const Color(0xFFF0F2F5),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
          child: Row(
            children: [
              for (final column in columns)
                Expanded(
                  child: Text(
                    '${column.label}  ↑',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ),
              const SizedBox(width: 92, child: Text('Acciones')),
            ],
          ),
        ),
        for (final row in rows)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Color(0xFFE5E8EC))),
            ),
            child: Row(
              children: [
                for (final value in row.values)
                  Expanded(
                    child: Text(value, style: const TextStyle(fontSize: 12)),
                  ),
                SizedBox(
                  width: 92,
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Ver',
                        onPressed: () {},
                        icon: const Icon(Icons.visibility_outlined, size: 17),
                      ),
                      IconButton(
                        tooltip: 'Editar',
                        onPressed: () {},
                        icon: const Icon(Icons.edit_outlined, size: 17),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _SimpleFormDialog extends StatefulWidget {
  const _SimpleFormDialog({required this.title, required this.fields});

  final String title;
  final List<String> fields;

  @override
  State<_SimpleFormDialog> createState() => _SimpleFormDialogState();
}

class _SimpleFormDialogState extends State<_SimpleFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final List<TextEditingController> _controllers = List.generate(
    widget.fields.length,
    (_) => TextEditingController(),
  );

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var index = 0; index < widget.fields.length; index++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: TextFormField(
                      controller: _controllers[index],
                      decoration: InputDecoration(
                        labelText: widget.fields[index],
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Campo obligatorio.'
                          : null,
                    ),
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
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.pop(
              context,
              _controllers.map((controller) => controller.text.trim()).toList(),
            );
          },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

class _ViewColumn {
  const _ViewColumn(this.label, this.example);

  final String label;
  final String example;
}

class _ViewRow {
  const _ViewRow(this.values);

  final List<String> values;
}
