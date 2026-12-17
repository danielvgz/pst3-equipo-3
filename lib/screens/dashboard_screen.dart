import 'package:material_ui/material_ui.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 760;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Inicio / Tablero',
              style: TextStyle(color: Colors.blueGrey.shade600, fontSize: 13),
            ),
            const SizedBox(height: 8),
            Text('Tablero', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 16),
            GridView.count(
              crossAxisCount: constraints.maxWidth >= 1050
                  ? 4
                  : constraints.maxWidth >= 500
                  ? 2
                  : 1,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: constraints.maxWidth < 500 ? 3.1 : 2.15,
              children: const [
                _SummaryCard(
                  label: 'Empleados activos',
                  value: '128',
                  note: '▲ 4 este mes',
                  icon: Icons.groups,
                  color: Color(0xFF079BE5),
                ),
                _SummaryCard(
                  label: 'Asistencia de hoy',
                  value: '94%',
                  note: '▼ 2% vs ayer',
                  icon: Icons.access_time_filled,
                  color: Color(0xFF2CB67D),
                ),
                _SummaryCard(
                  label: 'Vacaciones pendientes',
                  value: '7',
                  note: 'por aprobar',
                  icon: Icons.beach_access,
                  color: Color(0xFFF4A62A),
                ),
                _SummaryCard(
                  label: 'Nómina del mes',
                  value: '\$ 48.350',
                  note: 'quincena 2 abierta',
                  icon: Icons.payments,
                  color: Color(0xFF8057E8),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (wide)
              const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _AttendanceCard()),
                  SizedBox(width: 12),
                  Expanded(child: _DepartmentsCard()),
                ],
              )
            else ...[
              const _AttendanceCard(),
              const SizedBox(height: 12),
              const _DepartmentsCard(),
            ],
            const SizedBox(height: 12),
            if (wide)
              const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 2, child: _RequestsCard()),
                  SizedBox(width: 12),
                  Expanded(child: _BirthdaysCard()),
                ],
              )
            else ...[
              const _RequestsCard(),
              const SizedBox(height: 12),
              const _BirthdaysCard(),
            ],
          ],
        );
      },
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.label,
    required this.value,
    required this.note,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final String note;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: color,
              foregroundColor: Colors.white,
              child: Icon(icon, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(
                    value,
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  Text(
                    note,
                    style: TextStyle(
                      color: Colors.blueGrey.shade600,
                      fontSize: 11,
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

class _AttendanceCard extends StatelessWidget {
  const _AttendanceCard();

  static const _days = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
  static const _values = [92, 96, 90, 94, 88, 70, 40];

  @override
  Widget build(BuildContext context) {
    return _Panel(
      title: 'Asistencia de la semana',
      child: SizedBox(
        height: 190,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var index = 0; index < _days.length; index++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        '${_values[index]}%',
                        style: const TextStyle(fontSize: 10),
                      ),
                      const SizedBox(height: 6),
                      Flexible(
                        child: FractionallySizedBox(
                          heightFactor: _values[index] / 100,
                          alignment: Alignment.bottomCenter,
                          child: Container(
                            width: 34,
                            decoration: const BoxDecoration(
                              color: Color(0xFF079BE5),
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(4),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(_days[index], style: const TextStyle(fontSize: 11)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _DepartmentsCard extends StatelessWidget {
  const _DepartmentsCard();

  static const _departments = [
    ('Cocina', 45, Color(0xFF079BE5)),
    ('Salón', 30, Color(0xFF2CB67D)),
    ('Administración', 15, Color(0xFFF4A62A)),
    ('Logística', 10, Color(0xFF8057E8)),
  ];

  @override
  Widget build(BuildContext context) {
    return _Panel(
      title: 'Empleados por departamento',
      child: Column(
        children: [
          for (final department in _departments)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                children: [
                  SizedBox(
                    width: 112,
                    child: Text(department.$1, overflow: TextOverflow.ellipsis),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: department.$2 / 100,
                        minHeight: 12,
                        color: department.$3,
                        backgroundColor: const Color(0xFFE9EDF2),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 48,
                    child: Text(
                      ' ${department.$2}%',
                      textAlign: TextAlign.right,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          const Text(
            '128 empleados',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _RequestsCard extends StatelessWidget {
  const _RequestsCard();

  static const _requests = [
    ('María Pérez', 'Vacaciones', '10/12/26', 'Pendiente'),
    ('José Rodríguez', 'Permiso médico', '08/12/26', 'Aprobado'),
    ('Ana Gómez', 'Cambio de turno', '07/12/26', 'Pendiente'),
    ('Luis Torres', 'Permiso personal', '06/12/26', 'Rechazado'),
  ];

  @override
  Widget build(BuildContext context) {
    return _Panel(
      title: 'Solicitudes recientes',
      child: Column(
        children: [
          const _RequestRow(
            employee: 'Empleado',
            type: 'Tipo',
            date: 'Fecha',
            status: 'Estado',
            header: true,
          ),
          for (final request in _requests)
            _RequestRow(
              employee: request.$1,
              type: request.$2,
              date: request.$3,
              status: request.$4,
            ),
        ],
      ),
    );
  }
}

class _RequestRow extends StatelessWidget {
  const _RequestRow({
    required this.employee,
    required this.type,
    required this.date,
    required this.status,
    this.header = false,
  });

  final String employee;
  final String type;
  final String date;
  final String status;
  final bool header;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      'Aprobado' => const Color(0xFF2CB67D),
      'Rechazado' => const Color(0xFFE85D5D),
      _ => const Color(0xFFF4A62A),
    };
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: header ? const Color(0xFFF0F2F5) : null,
        border: const Border(bottom: BorderSide(color: Color(0xFFE5E8EC))),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(
              employee,
              style: TextStyle(
                fontSize: 12,
                fontWeight: header ? FontWeight.w600 : null,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              type,
              style: TextStyle(
                fontSize: 12,
                fontWeight: header ? FontWeight.w600 : null,
              ),
            ),
          ),
          if (MediaQuery.sizeOf(context).width > 460)
            Expanded(
              child: Text(
                date,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: header ? FontWeight.w600 : null,
                ),
              ),
            ),
          Expanded(
            flex: 2,
            child: Align(
              alignment: Alignment.centerLeft,
              child: header
                  ? Text(
                      status,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    )
                  : DecoratedBox(
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        child: Text(
                          status,
                          style: TextStyle(color: color, fontSize: 10),
                        ),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BirthdaysCard extends StatelessWidget {
  const _BirthdaysCard();

  static const _birthdays = [
    ('MP', 'María Pérez', '9 de diciembre'),
    ('JR', 'José Rodríguez', '14 de diciembre'),
    ('AG', 'Ana Gómez', '21 de diciembre'),
  ];

  @override
  Widget build(BuildContext context) {
    return _Panel(
      title: 'Próximos cumpleaños',
      child: Column(
        children: [
          for (final birthday in _birthdays)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor: const Color(0xFF079BE5),
                foregroundColor: Colors.white,
                child: Text(birthday.$1, style: const TextStyle(fontSize: 12)),
              ),
              title: Text(birthday.$2, style: const TextStyle(fontSize: 13)),
              subtitle: Text(birthday.$3, style: const TextStyle(fontSize: 11)),
            ),
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 18),
            child,
          ],
        ),
      ),
    );
  }
}
