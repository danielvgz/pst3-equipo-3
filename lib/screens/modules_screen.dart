import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class ModulesScreen extends StatelessWidget {
  const ModulesScreen({required this.moduleIndex, super.key});

  final int moduleIndex;

  @override
  Widget build(BuildContext context) {
    return switch (moduleIndex) {
      2 => const OrganizationScreen(),
      3 => const AttendanceScreen(),
      4 => const PayrollScreen(),
      5 => const LeaveScreen(),
      6 => const RecruitmentScreen(),
      7 => const DevelopmentScreen(),
      8 => const ReportsScreen(),
      9 => const SettingsScreen(),
      _ => const Center(child: Text('Módulo no disponible')),
    };
  }
}

class OrganizationScreen extends StatefulWidget {
  const OrganizationScreen({super.key});

  @override
  State<OrganizationScreen> createState() => _OrganizationScreenState();
}

class _OrganizationScreenState extends State<OrganizationScreen> {
  final _departments = [
    _Department('Cocina', 'María Pérez', 42, Icons.restaurant),
    _Department('Salón', 'José Rodríguez', 38, Icons.room_service),
    _Department('Administración', 'Ana Gómez', 28, Icons.business_center),
    _Department('Logística', 'Luis Torres', 20, Icons.local_shipping),
  ];

  Future<void> _addDepartment() async {
    final values = await _showForm(context, 'Nuevo departamento', [
      'Nombre',
      'Responsable',
    ]);
    if (values == null || !mounted) return;
    setState(() {
      _departments.add(_Department(values[0], values[1], 0, Icons.apartment));
    });
  }

  @override
  Widget build(BuildContext context) {
    return _ModuleLayout(
      title: 'Organización',
      description: 'Estructura y responsables de cada área de la empresa.',
      actionLabel: 'Nuevo departamento',
      actionIcon: Icons.add,
      onAction: _addDepartment,
      children: [
        _MetricsRow(
          items: [
            _MetricData(
              'Departamentos',
              '${_departments.length}',
              Icons.account_tree,
              const Color(0xFF079BE5),
            ),
            const _MetricData(
              'Empleados asignados',
              '128',
              Icons.groups,
              Color(0xFF2CB67D),
            ),
            const _MetricData(
              'Sedes',
              '2',
              Icons.location_city,
              Color(0xFF8057E8),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _SectionCard(
          title: 'Departamentos',
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final department in _departments)
                SizedBox(
                  width: 280,
                  child: Card(
                    elevation: 0,
                    color: const Color(0xFFF7F9FB),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: const Color(0xFFEAF7FE),
                                foregroundColor: const Color(0xFF079BE5),
                                child: Icon(department.icon),
                              ),
                              const Spacer(),
                              IconButton(
                                tooltip: 'Eliminar departamento',
                                onPressed: () => setState(
                                  () => _departments.remove(department),
                                ),
                                icon: const Icon(Icons.delete_outline),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            department.name,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 5),
                          Text('Responsable: ${department.manager}'),
                          Text('${department.employees} empleados'),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const _InfoNote(
          text: 'La estructura organizativa usa información local de demostración.',
        ),
      ],
    );
  }
}

class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  final _records = [
    _AttendanceRecord('María Pérez', '08:02', '16:05', 'A tiempo'),
    _AttendanceRecord('José Rodríguez', '08:24', '16:10', 'Tardanza'),
    _AttendanceRecord('Ana Gómez', '07:56', '16:00', 'A tiempo'),
    _AttendanceRecord('Luis Torres', '—', '—', 'Ausente'),
    _AttendanceRecord('Carla Mendoza', '08:10', '—', 'En turno'),
  ];
  String _filter = 'Todos';
  bool _checkedIn = false;

  @override
  Widget build(BuildContext context) {
    final filtered = _filter == 'Todos'
        ? _records
        : _records.where((record) => record.status == _filter).toList();
    return _ModuleLayout(
      title: 'Asistencia',
      description: 'Control de entradas, salidas e incidencias de la jornada.',
      actionLabel: _checkedIn ? 'Registrar salida' : 'Registrar entrada',
      actionIcon: _checkedIn ? Icons.logout : Icons.login,
      onAction: () {
        setState(() => _checkedIn = !_checkedIn);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _checkedIn
                  ? 'Entrada registrada a las 08:00.'
                  : 'Salida registrada a las 16:00.',
            ),
          ),
        );
      },
      children: [
        _MetricsRow(
          items: [
            const _MetricData(
              'Presentes',
              '118',
              Icons.how_to_reg,
              Color(0xFF2CB67D),
            ),
            const _MetricData(
              'Tardanzas',
              '6',
              Icons.schedule,
              Color(0xFFF4A62A),
            ),
            const _MetricData(
              'Ausentes',
              '4',
              Icons.person_off,
              Color(0xFFE85D5D),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _SectionCard(
          title: 'Registro de hoy · 08/12/2026',
          trailing: DropdownButton<String>(
            value: _filter,
            items:
                const ['Todos', 'A tiempo', 'Tardanza', 'Ausente', 'En turno']
                    .map(
                      (item) =>
                          DropdownMenuItem(value: item, child: Text(item)),
                    )
                    .toList(),
            onChanged: (value) => setState(() => _filter = value ?? 'Todos'),
          ),
          child: Column(
            children: [
              for (final record in filtered)
                _RecordRow(
                  title: record.employee,
                  subtitle: 'Entrada ${record.entry} · Salida ${record.exit}',
                  status: record.status,
                ),
              if (filtered.isEmpty)
                const Text('No hay registros para este filtro.'),
            ],
          ),
        ),
      ],
    );
  }
}

class PayrollScreen extends StatefulWidget {
  const PayrollScreen({super.key});

  @override
  State<PayrollScreen> createState() => _PayrollScreenState();
}

class _PayrollScreenState extends State<PayrollScreen> {
  final _periods = [
    _PayrollPeriod(
      '1.ª quincena · Diciembre 2026',
      '01/12/2026 – 15/12/2026',
      'En preparación',
      '\$ 24.175',
    ),
    _PayrollPeriod(
      '2.ª quincena · Noviembre 2026',
      '16/11/2026 – 30/11/2026',
      'Pagada',
      '\$ 24.175',
    ),
    _PayrollPeriod(
      '1.ª quincena · Noviembre 2026',
      '01/11/2026 – 15/11/2026',
      'Pagada',
      '\$ 23.940',
    ),
  ];

  void _process(_PayrollPeriod period) {
    setState(() => period.status = 'Procesada');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${period.name} marcada como procesada.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _ModuleLayout(
      title: 'Nómina',
      description: 'Períodos de pago, montos y estado de procesamiento.',
      actionLabel: 'Nueva nómina',
      actionIcon: Icons.add,
      onAction: () async {
        final values = await _showForm(context, 'Nueva nómina', [
          'Nombre del período',
          'Rango de fechas',
        ]);
        if (values == null || !mounted) return;
        setState(
          () => _periods.insert(
            0,
            _PayrollPeriod(values[0], values[1], 'En preparación', '\$ 0'),
          ),
        );
      },
      children: [
        const _MetricsRow(
          items: [
            _MetricData(
              'Total del período',
              '\$ 48.350',
              Icons.payments,
              Color(0xFF079BE5),
            ),
            _MetricData('Empleados', '128', Icons.groups, Color(0xFF2CB67D)),
            _MetricData(
              'Pendiente de pago',
              '1 período',
              Icons.pending_actions,
              Color(0xFFF4A62A),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _SectionCard(
          title: 'Períodos de nómina',
          child: Column(
            children: [
              for (final period in _periods)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFEAF7FE),
                    child: Icon(Icons.receipt_long, color: Color(0xFF079BE5)),
                  ),
                  title: Text(period.name),
                  subtitle: Text('${period.dateRange} · ${period.amount}'),
                  trailing: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _StatusTag(period.status),
                      PopupMenuButton<String>(
                        onSelected: (action) {
                          if (action == 'procesar') {
                            _process(period);
                          }
                          if (action == 'detalle') {
                            _showPayrollDetail(context, period);
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: 'detalle',
                            child: Text('Ver detalle'),
                          ),
                          PopupMenuItem(
                            value: 'procesar',
                            child: Text('Marcar procesada'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const _InfoNote(
          text: 'Los cálculos salariales y pagos reales requieren integración con nómina y contabilidad.',
        ),
      ],
    );
  }
}

Future<void> _showPayrollDetail(BuildContext context, _PayrollPeriod period) {
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(period.name),
      content: Text(
        'Fechas: ${period.dateRange}\nEstado: ${period.status}\nTotal estimado: ${period.amount}\n\nDetalle salarial de demostración.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cerrar'),
        ),
      ],
    ),
  );
}

class LeaveScreen extends StatefulWidget {
  const LeaveScreen({super.key});

  @override
  State<LeaveScreen> createState() => _LeaveScreenState();
}

class _LeaveScreenState extends State<LeaveScreen> {
  final _requests = [
    _LeaveRequest('María Pérez', 'Vacaciones', '10/12/2026', 'Pendiente'),
    _LeaveRequest('José Rodríguez', 'Permiso médico', '08/12/2026', 'Aprobado'),
    _LeaveRequest('Ana Gómez', 'Cambio de turno', '07/12/2026', 'Pendiente'),
    _LeaveRequest('Luis Torres', 'Permiso personal', '06/12/2026', 'Rechazado'),
  ];
  String _filter = 'Todos';

  Future<void> _newRequest() async {
    final values = await _showForm(context, 'Nueva solicitud', [
      'Nombre del empleado',
      'Tipo de solicitud',
      'Fecha',
    ]);
    if (values == null || !mounted) return;
    setState(
      () => _requests.insert(
        0,
        _LeaveRequest(values[0], values[1], values[2], 'Pendiente'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filter == 'Todos'
        ? _requests
        : _requests.where((request) => request.status == _filter).toList();
    return _ModuleLayout(
      title: 'Vacaciones y permisos',
      description: 'Solicitudes, aprobaciones y ausencias del personal.',
      actionLabel: 'Nueva solicitud',
      actionIcon: Icons.add,
      onAction: _newRequest,
      children: [
        _MetricsRow(
          items: [
            _MetricData(
              'Pendientes',
              '${_requests.where((r) => r.status == 'Pendiente').length}',
              Icons.pending_actions,
              const Color(0xFFF4A62A),
            ),
            const _MetricData(
              'Aprobadas este mes',
              '12',
              Icons.check_circle_outline,
              Color(0xFF2CB67D),
            ),
            const _MetricData(
              'Días disponibles',
              '264',
              Icons.beach_access,
              Color(0xFF079BE5),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _SectionCard(
          title: 'Solicitudes',
          trailing: DropdownButton<String>(
            value: _filter,
            items: const ['Todos', 'Pendiente', 'Aprobado', 'Rechazado']
                .map((item) => DropdownMenuItem(value: item, child: Text(item)))
                .toList(),
            onChanged: (value) => setState(() => _filter = value ?? 'Todos'),
          ),
          child: Column(
            children: [
              for (final request in filtered)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFFEAF7FE),
                    child: Text(
                      _initials(request.employee),
                      style: const TextStyle(color: Color(0xFF079BE5)),
                    ),
                  ),
                  title: Text(request.employee),
                  subtitle: Text('${request.kind} · ${request.date}'),
                  trailing: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _StatusTag(request.status),
                      if (request.status == 'Pendiente')
                        PopupMenuButton<String>(
                          tooltip: 'Resolver solicitud',
                          onSelected: (value) =>
                              setState(() => request.status = value),
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'Aprobado',
                              child: Text('Aprobar'),
                            ),
                            PopupMenuItem(
                              value: 'Rechazado',
                              child: Text('Rechazar'),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              if (filtered.isEmpty)
                const Text('No hay solicitudes para este filtro.'),
            ],
          ),
        ),
      ],
    );
  }
}

class RecruitmentScreen extends StatefulWidget {
  const RecruitmentScreen({super.key});

  @override
  State<RecruitmentScreen> createState() => _RecruitmentScreenState();
}

class _RecruitmentScreenState extends State<RecruitmentScreen> {
  final _vacancies = [
    _Vacancy('Cocinero/a', 'Cocina', 12, 'Publicada'),
    _Vacancy('Analista de nómina', 'Administración', 8, 'Publicada'),
    _Vacancy('Auxiliar de logística', 'Logística', 5, 'En revisión'),
  ];
  final _candidates = [
    _Candidate('Pedro Castillo', 'Cocinero/a', 'Entrevista'),
    _Candidate('Laura Sánchez', 'Analista de nómina', 'Evaluación'),
    _Candidate('Miguel Rojas', 'Auxiliar de logística', 'Recibida'),
  ];

  Future<void> _addVacancy() async {
    final values = await _showForm(context, 'Nueva vacante', [
      'Cargo',
      'Departamento',
    ]);
    if (values == null || !mounted) return;
    setState(
      () =>
          _vacancies.insert(0, _Vacancy(values[0], values[1], 0, 'Publicada')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _ModuleLayout(
      title: 'Reclutamiento',
      description: 'Vacantes abiertas y seguimiento de candidatos.',
      actionLabel: 'Publicar vacante',
      actionIcon: Icons.add,
      onAction: _addVacancy,
      children: [
        const _MetricsRow(
          items: [
            _MetricData(
              'Vacantes activas',
              '3',
              Icons.work_outline,
              Color(0xFF079BE5),
            ),
            _MetricData(
              'Candidatos',
              '25',
              Icons.person_search,
              Color(0xFF2CB67D),
            ),
            _MetricData(
              'Entrevistas esta semana',
              '6',
              Icons.event_available,
              Color(0xFF8057E8),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _SectionCard(
          title: 'Vacantes abiertas',
          child: Column(
            children: [
              for (final vacancy in _vacancies)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFEAF7FE),
                    child: Icon(Icons.work_outline, color: Color(0xFF079BE5)),
                  ),
                  title: Text(vacancy.title),
                  subtitle: Text(
                    '${vacancy.department} · ${vacancy.applicants} candidatos',
                  ),
                  trailing: _StatusTag(vacancy.status),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _SectionCard(
          title: 'Candidatos',
          child: Column(
            children: [
              for (final candidate in _candidates)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(child: Text(_initials(candidate.name))),
                  title: Text(candidate.name),
                  subtitle: Text(candidate.vacancy),
                  trailing: DropdownButton<String>(
                    value: candidate.stage,
                    items:
                        const [
                              'Recibida',
                              'Evaluación',
                              'Entrevista',
                              'Oferta',
                              'Descartada',
                            ]
                            .map(
                              (stage) => DropdownMenuItem(
                                value: stage,
                                child: Text(stage),
                              ),
                            )
                            .toList(),
                    onChanged: (stage) => setState(
                      () => candidate.stage = stage ?? candidate.stage,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class DevelopmentScreen extends StatefulWidget {
  const DevelopmentScreen({super.key});

  @override
  State<DevelopmentScreen> createState() => _DevelopmentScreenState();
}

class _DevelopmentScreenState extends State<DevelopmentScreen> {
  final _reviews = [
    _ReviewCycle(
      'Evaluación semestral 2026',
      '01/07/2026 – 31/12/2026',
      'En curso',
      72,
    ),
    _ReviewCycle(
      'Período de prueba · Q4',
      '01/10/2026 – 31/12/2026',
      'En curso',
      48,
    ),
  ];
  final _trainings = [
    _TrainingCourse('Seguridad y salud laboral', 'Obligatorio', 34, 42),
    _TrainingCourse('Atención al cliente', 'Servicio', 28, 38),
    _TrainingCourse('Manipulación de alimentos', 'Obligatorio', 40, 42),
  ];

  Future<void> _addReview() async {
    final values = await _showForm(context, 'Nuevo ciclo de evaluación', [
      'Nombre',
      'Fechas',
    ]);
    if (values == null || !mounted) return;
    setState(
      () => _reviews.insert(
        0,
        _ReviewCycle(values[0], values[1], 'Planificado', 0),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _ModuleLayout(
      title: 'Desempeño y capacitación',
      description: 'Ciclos de evaluación, formación y progreso del equipo.',
      actionLabel: 'Nuevo ciclo',
      actionIcon: Icons.add,
      onAction: _addReview,
      children: [
        const _MetricsRow(
          items: [
            _MetricData(
              'Evaluaciones completadas',
              '72%',
              Icons.insights,
              Color(0xFF079BE5),
            ),
            _MetricData(
              'Cursos activos',
              '3',
              Icons.school_outlined,
              Color(0xFF8057E8),
            ),
            _MetricData(
              'Participantes',
              '102',
              Icons.groups,
              Color(0xFF2CB67D),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _SectionCard(
          title: 'Ciclos de evaluación',
          child: Column(
            children: [
              for (final review in _reviews)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFEAF7FE),
                    child: Icon(Icons.insights, color: Color(0xFF079BE5)),
                  ),
                  title: Text(review.name),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${review.dates} · ${review.status}'),
                        const SizedBox(height: 6),
                        LinearProgressIndicator(value: review.progress / 100),
                      ],
                    ),
                  ),
                  trailing: Text('${review.progress}%'),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _SectionCard(
          title: 'Capacitaciones',
          child: Column(
            children: [
              for (final course in _trainings)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFF1EDFF),
                    child: Icon(Icons.menu_book, color: Color(0xFF8057E8)),
                  ),
                  title: Text(course.name),
                  subtitle: Text(
                    '${course.category} · ${course.completed}/${course.total} completados',
                  ),
                  trailing: IconButton(
                    tooltip: 'Registrar finalización',
                    onPressed: course.completed >= course.total
                        ? null
                        : () => setState(() => course.completed++),
                    icon: const Icon(Icons.add_task),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  String _report = 'Resumen de empleados';
  String _period = 'Este mes';

  Future<void> _copyReport() async {
    const csv =
        'Métrica,Valor\nEmpleados activos,128\nAsistencia promedio,94%\nVacantes abiertas,3\nSolicitudes pendientes,7';
    try {
      await Clipboard.setData(const ClipboardData(text: csv));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Resumen CSV copiado al portapapeles.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo copiar el reporte: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return _ModuleLayout(
      title: 'Reportes',
      description: 'Indicadores de personal y actividad del área de RRHH.',
      actionLabel: 'Copiar CSV',
      actionIcon: Icons.download_outlined,
      onAction: _copyReport,
      children: [
        _SectionCard(
          title: 'Parámetros del reporte',
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              SizedBox(
                width: 260,
                child: DropdownButtonFormField<String>(
                  initialValue: _report,
                  decoration: const InputDecoration(
                    labelText: 'Tipo de reporte',
                  ),
                  items:
                      const [
                            'Resumen de empleados',
                            'Asistencia',
                            'Nómina',
                            'Vacaciones y permisos',
                            'Reclutamiento',
                            'Capacitación',
                          ]
                          .map(
                            (item) => DropdownMenuItem(
                              value: item,
                              child: Text(item),
                            ),
                          )
                          .toList(),
                  onChanged: (value) =>
                      setState(() => _report = value ?? _report),
                ),
              ),
              SizedBox(
                width: 220,
                child: DropdownButtonFormField<String>(
                  initialValue: _period,
                  decoration: const InputDecoration(labelText: 'Período'),
                  items: const ['Este mes', 'Últimos 3 meses', 'Este año']
                      .map(
                        (item) =>
                            DropdownMenuItem(value: item, child: Text(item)),
                      )
                      .toList(),
                  onChanged: (value) =>
                      setState(() => _period = value ?? _period),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _MetricsRow(
          items: [
            _MetricData(
              'Empleados activos',
              '128',
              Icons.groups,
              const Color(0xFF079BE5),
            ),
            _MetricData(
              'Asistencia promedio',
              '94%',
              Icons.fact_check,
              const Color(0xFF2CB67D),
            ),
            _MetricData(
              'Vacantes abiertas',
              '3',
              Icons.work_outline,
              const Color(0xFF8057E8),
            ),
            _MetricData(
              'Solicitudes pendientes',
              '7',
              Icons.pending_actions,
              const Color(0xFFF4A62A),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _SectionCard(
          title: '$_report · $_period',
          child: Column(
            children: const [
              _ReportRow('Empleados activos', '128'),
              _ReportRow('Asistencia promedio', '94%'),
              _ReportRow('Vacantes abiertas', '3'),
              _ReportRow('Solicitudes pendientes', '7'),
            ],
          ),
        ),
      ],
    );
  }
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _companyController = TextEditingController(
    text: 'NOMBRE DE LA EMPRESA',
  );
  final _branchController = TextEditingController(text: 'Sucursal principal');
  String _currency = 'USD';
  bool _emailNotifications = true;
  bool _attendanceAlerts = true;
  bool _vacationApprovals = false;

  @override
  void dispose() {
    _companyController.dispose();
    _branchController.dispose();
    super.dispose();
  }

  void _save() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Preferencias guardadas en esta sesión.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _ModuleLayout(
      title: 'Configuración',
      description: 'Preferencias generales de la empresa y notificaciones.',
      actionLabel: 'Guardar cambios',
      actionIcon: Icons.save_outlined,
      onAction: _save,
      children: [
        _SectionCard(
          title: 'Datos de la empresa',
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              SizedBox(
                width: 340,
                child: TextField(
                  controller: _companyController,
                  decoration: const InputDecoration(
                    labelText: 'Nombre de la empresa',
                  ),
                ),
              ),
              SizedBox(
                width: 300,
                child: TextField(
                  controller: _branchController,
                  decoration: const InputDecoration(
                    labelText: 'Sucursal principal',
                  ),
                ),
              ),
              SizedBox(
                width: 180,
                child: DropdownButtonFormField<String>(
                  initialValue: _currency,
                  decoration: const InputDecoration(labelText: 'Moneda'),
                  items: const ['USD', 'EUR', 'VES', 'COP']
                      .map(
                        (item) =>
                            DropdownMenuItem(value: item, child: Text(item)),
                      )
                      .toList(),
                  onChanged: (value) =>
                      setState(() => _currency = value ?? _currency),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _SectionCard(
          title: 'Notificaciones',
          child: Column(
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Notificaciones por correo'),
                subtitle: const Text(
                  'Recibir avisos de actividad y solicitudes.',
                ),
                value: _emailNotifications,
                onChanged: (value) =>
                    setState(() => _emailNotifications = value),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Alertas de asistencia'),
                subtitle: const Text(
                  'Avisar cuando se registren tardanzas o ausencias.',
                ),
                value: _attendanceAlerts,
                onChanged: (value) => setState(() => _attendanceAlerts = value),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Aprobación de vacaciones'),
                subtitle: const Text(
                  'Solicitar aprobación de un administrador.',
                ),
                value: _vacationApprovals,
                onChanged: (value) =>
                    setState(() => _vacationApprovals = value),
              ),
            ],
          ),
        ),
        const _InfoNote(
          text: 'Las preferencias aún no se guardan en un servidor ni entre sesiones.',
        ),
      ],
    );
  }
}

class _ModuleLayout extends StatelessWidget {
  const _ModuleLayout({
    required this.title,
    required this.description,
    required this.children,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
  });

  final String title;
  final String description;
  final List<Widget> children;
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 620;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Inicio / $title',
              style: TextStyle(color: Colors.blueGrey.shade600, fontSize: 13),
            ),
            const SizedBox(height: 8),
            if (compact)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: TextStyle(color: Colors.blueGrey.shade600),
                  ),
                  if (actionLabel != null) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: onAction,
                        icon: Icon(actionIcon),
                        label: Text(actionLabel!),
                      ),
                    ),
                  ],
                ],
              )
            else
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        Text(
                          description,
                          style: TextStyle(color: Colors.blueGrey.shade600),
                        ),
                      ],
                    ),
                  ),
                  if (actionLabel != null)
                    FilledButton.icon(
                      onPressed: onAction,
                      icon: Icon(actionIcon),
                      label: Text(actionLabel!),
                    ),
                ],
              ),
            const SizedBox(height: 18),
            ...children,
          ],
        );
      },
    );
  }
}

class _MetricsRow extends StatelessWidget {
  const _MetricsRow({required this.items});

  final List<_MetricData> items;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final count = constraints.maxWidth >= 900
            ? 4
            : constraints.maxWidth >= 560
            ? 2
            : 1;
        return GridView.count(
          crossAxisCount: count,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: count == 1 ? 3.5 : 2.5,
          children: [for (final item in items) _MetricCard(item: item)],
        );
      },
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.item});

  final _MetricData item;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: item.color.withValues(alpha: 0.12),
              foregroundColor: item.color,
              child: Icon(item.icon),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    item.value,
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold),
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

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

class _RecordRow extends StatelessWidget {
  const _RecordRow({
    required this.title,
    required this.subtitle,
    required this.status,
  });

  final String title;
  final String subtitle;
  final String status;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: _StatusTag(status),
    );
  }
}

class _StatusTag extends StatelessWidget {
  const _StatusTag(this.status);

  final String status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      'Pagada' ||
      'Aprobado' ||
      'A tiempo' ||
      'Procesada' ||
      'Publicada' => const Color(0xFF2CB67D),
      'Pendiente' ||
      'En preparación' ||
      'En revisión' ||
      'Tardanza' => const Color(0xFFF4A62A),
      'Rechazado' || 'Ausente' || 'Descartada' => const Color(0xFFE85D5D),
      _ => const Color(0xFF079BE5),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        child: Text(status, style: TextStyle(color: color, fontSize: 11)),
      ),
    );
  }
}

class _ReportRow extends StatelessWidget {
  const _ReportRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      trailing: Text(
        value,
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
    );
  }
}

class _InfoNote extends StatelessWidget {
  const _InfoNote({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      child: Text(
        text,
        style: TextStyle(color: Colors.blueGrey.shade600, fontSize: 12),
      ),
    );
  }
}

class _FormDialog extends StatefulWidget {
  const _FormDialog({required this.title, required this.fields});

  final String title;
  final List<String> fields;

  @override
  State<_FormDialog> createState() => _FormDialogState();
}

class _FormDialogState extends State<_FormDialog> {
  final _key = GlobalKey<FormState>();
  late final _controllers = List.generate(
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
        width: 400,
        child: Form(
          key: _key,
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
            if (_key.currentState!.validate()) {
              Navigator.pop(
                context,
                _controllers
                    .map((controller) => controller.text.trim())
                    .toList(),
              );
            }
          },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

Future<List<String>?> _showForm(
  BuildContext context,
  String title,
  List<String> fields,
) {
  return showDialog<List<String>>(
    context: context,
    builder: (_) => _FormDialog(title: title, fields: fields),
  );
}

String _initials(String fullName) {
  final words = fullName.trim().split(RegExp(r'\s+'));
  return words
      .take(2)
      .map((word) => word.isEmpty ? '' : word[0])
      .join()
      .toUpperCase();
}

class _MetricData {
  const _MetricData(this.label, this.value, this.icon, this.color);

  final String label;
  final String value;
  final IconData icon;
  final Color color;
}

class _Department {
  const _Department(this.name, this.manager, this.employees, this.icon);

  final String name;
  final String manager;
  final int employees;
  final IconData icon;
}

class _AttendanceRecord {
  const _AttendanceRecord(this.employee, this.entry, this.exit, this.status);

  final String employee;
  final String entry;
  final String exit;
  final String status;
}

class _PayrollPeriod {
  _PayrollPeriod(this.name, this.dateRange, this.status, this.amount);

  final String name;
  final String dateRange;
  String status;
  final String amount;
}

class _LeaveRequest {
  _LeaveRequest(this.employee, this.kind, this.date, this.status);

  final String employee;
  final String kind;
  final String date;
  String status;
}

class _Vacancy {
  _Vacancy(this.title, this.department, this.applicants, this.status);

  final String title;
  final String department;
  final int applicants;
  final String status;
}

class _Candidate {
  _Candidate(this.name, this.vacancy, this.stage);

  final String name;
  final String vacancy;
  String stage;
}

class _ReviewCycle {
  _ReviewCycle(this.name, this.dates, this.status, this.progress);

  final String name;
  final String dates;
  final String status;
  final int progress;
}

class _TrainingCourse {
  _TrainingCourse(this.name, this.category, this.completed, this.total);

  final String name;
  final String category;
  int completed;
  final int total;
}
