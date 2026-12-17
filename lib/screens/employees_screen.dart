import 'package:material_ui/material_ui.dart';

class EmployeesScreen extends StatefulWidget {
  const EmployeesScreen({super.key});

  @override
  State<EmployeesScreen> createState() => _EmployeesScreenState();
}

class _EmployeesScreenState extends State<EmployeesScreen> {
  final _searchController = TextEditingController();
  String _department = 'Todos los departamentos';
  String _status = 'Todos los estados';

  final List<_Employee> _employees = [
    _Employee('E-100', 'María Pérez', 'Cocinera', 'Cocina', '10/03/2024'),
    _Employee('E-101', 'José Rodríguez', 'Mesonero', 'Salón', '11/03/2024'),
    _Employee('E-102', 'Ana Gómez', 'Cajera', 'Administración', '12/03/2024'),
    _Employee('E-103', 'Luis Torres', 'Chofer', 'Logística', '13/03/2024'),
    _Employee(
      'E-104',
      'Carla Mendoza',
      'Parrillera',
      'Cocina',
      '14/03/2024',
      status: 'Vacaciones',
    ),
  ];

  static const _departments = [
    'Todos los departamentos',
    'Cocina',
    'Salón',
    'Administración',
    'Logística',
  ];
  static const _statuses = [
    'Todos los estados',
    'Activo',
    'Vacaciones',
    'Inactivo',
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<_Employee> get _filteredEmployees {
    final query = _searchController.text.trim().toLowerCase();
    return _employees.where((employee) {
      final matchesQuery =
          query.isEmpty ||
          employee.name.toLowerCase().contains(query) ||
          employee.code.toLowerCase().contains(query);
      final matchesDepartment =
          _department == _departments.first ||
          employee.department == _department;
      final matchesStatus =
          _status == _statuses.first || employee.status == _status;
      return matchesQuery && matchesDepartment && matchesStatus;
    }).toList();
  }

  Future<void> _editEmployee([_Employee? employee]) async {
    final result = await showDialog<_Employee>(
      context: context,
      builder: (_) => _EmployeeDialog(employee: employee),
    );
    if (result == null || !mounted) return;
    setState(() {
      if (employee == null) {
        _employees.add(result);
      } else {
        final index = _employees.indexOf(employee);
        _employees[index] = result;
      }
    });
  }

  Future<void> _viewEmployee(_Employee employee) {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(employee.name),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Código: ${employee.code}'),
            Text('Cargo: ${employee.position}'),
            Text('Departamento: ${employee.department}'),
            Text('Ingreso: ${employee.startDate}'),
            Text('Estado: ${employee.status}'),
          ],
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

  Future<void> _deleteEmployee(_Employee employee) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar empleado'),
        content: Text('¿Desea eliminar a ${employee.name}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      setState(() => _employees.remove(employee));
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 700;
        final employees = _filteredEmployees;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Inicio / Empleados / Fichas de empleados',
              style: TextStyle(color: Colors.blueGrey.shade600, fontSize: 13),
            ),
            const SizedBox(height: 8),
            if (wide)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Fichas de empleados',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: _editEmployee,
                    icon: const Icon(Icons.add),
                    label: const Text('Nuevo empleado'),
                  ),
                ],
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Fichas de empleados',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _editEmployee,
                      icon: const Icon(Icons.add),
                      label: const Text('Nuevo empleado'),
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 16),
            Card(
              color: Colors.white,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    if (wide)
                      Row(
                        children: [
                          Expanded(child: _searchField()),
                          const SizedBox(width: 10),
                          SizedBox(width: 190, child: _departmentFilter()),
                          const SizedBox(width: 10),
                          SizedBox(width: 165, child: _statusFilter()),
                        ],
                      )
                    else ...[
                      _searchField(),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: _departmentFilter()),
                          const SizedBox(width: 8),
                          Expanded(child: _statusFilter()),
                        ],
                      ),
                    ],
                    const SizedBox(height: 16),
                    if (wide)
                      _employeeTable(employees)
                    else
                      _employeeCards(employees),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _searchField() {
    return TextField(
      controller: _searchController,
      decoration: const InputDecoration(
        hintText: 'Buscar por nombre o código...',
        prefixIcon: Icon(Icons.search),
        isDense: true,
      ),
      onChanged: (_) => setState(() {}),
    );
  }

  Widget _departmentFilter() {
    return DropdownButtonFormField<String>(
      initialValue: _department,
      isExpanded: true,
      decoration: const InputDecoration(isDense: true),
      items: _departments
          .map(
            (item) => DropdownMenuItem(
              value: item,
              child: Text(item, overflow: TextOverflow.ellipsis),
            ),
          )
          .toList(),
      onChanged: (value) =>
          setState(() => _department = value ?? _departments.first),
    );
  }

  Widget _statusFilter() {
    return DropdownButtonFormField<String>(
      initialValue: _status,
      isExpanded: true,
      decoration: const InputDecoration(isDense: true),
      items: _statuses
          .map(
            (item) => DropdownMenuItem(
              value: item,
              child: Text(item, overflow: TextOverflow.ellipsis),
            ),
          )
          .toList(),
      onChanged: (value) => setState(() => _status = value ?? _statuses.first),
    );
  }

  Widget _employeeTable(List<_Employee> employees) {
    const headings = [
      'Código',
      'Nombre',
      'Cargo',
      'Departamento',
      'Ingreso',
      'Estado',
      'Acciones',
    ];
    return Column(
      children: [
        Container(
          color: const Color(0xFFF0F2F5),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          child: Row(
            children: [
              for (final heading in headings)
                Expanded(
                  flex: heading == 'Acciones' ? 4 : 3,
                  child: Text(
                    heading,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (employees.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text('No se encontraron empleados.'),
          ),
        for (final employee in employees)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Color(0xFFE5E8EC))),
            ),
            child: Row(
              children: [
                _cell(employee.code),
                _cell(employee.name),
                _cell(employee.position),
                _cell(employee.department),
                _cell(employee.startDate),
                Expanded(
                  flex: 3,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _StatusPill(status: employee.status),
                  ),
                ),
                Expanded(
                  flex: 4,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _actionButton(
                        Icons.visibility_outlined,
                        'Ver',
                        () => _viewEmployee(employee),
                      ),
                      _actionButton(
                        Icons.edit_outlined,
                        'Editar',
                        () => _editEmployee(employee),
                      ),
                      _actionButton(
                        Icons.delete_outline,
                        'Eliminar',
                        () => _deleteEmployee(employee),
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

  Widget _cell(String text) => Expanded(
    flex: 3,
    child: Text(
      text,
      style: const TextStyle(fontSize: 12),
      overflow: TextOverflow.ellipsis,
    ),
  );

  Widget _actionButton(IconData icon, String label, VoidCallback onPressed) {
    return IconButton(
      tooltip: label,
      visualDensity: VisualDensity.compact,
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
    );
  }

  Widget _employeeCards(List<_Employee> employees) {
    if (employees.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Text('No se encontraron empleados.'),
      );
    }
    return Column(
      children: [
        for (final employee in employees)
          Card(
            elevation: 0,
            margin: const EdgeInsets.only(bottom: 10),
            shape: RoundedRectangleBorder(
              side: const BorderSide(color: Color(0xFFE5E8EC)),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          employee.name,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      _StatusPill(status: employee.status),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text('${employee.code} · ${employee.position}'),
                  Text(
                    '${employee.department} · Ingreso ${employee.startDate}',
                  ),
                  const Divider(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      _actionButton(
                        Icons.visibility_outlined,
                        'Ver',
                        () => _viewEmployee(employee),
                      ),
                      _actionButton(
                        Icons.edit_outlined,
                        'Editar',
                        () => _editEmployee(employee),
                      ),
                      _actionButton(
                        Icons.delete_outline,
                        'Eliminar',
                        () => _deleteEmployee(employee),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      'Activo' => const Color(0xFF2CB67D),
      'Vacaciones' => const Color(0xFFF4A62A),
      _ => const Color(0xFF7C8794),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Text(status, style: TextStyle(color: color, fontSize: 11)),
      ),
    );
  }
}

class _Employee {
  const _Employee(
    this.code,
    this.name,
    this.position,
    this.department,
    this.startDate, {
    this.status = 'Activo',
  });

  final String code;
  final String name;
  final String position;
  final String department;
  final String startDate;
  final String status;
}

class _EmployeeDialog extends StatefulWidget {
  const _EmployeeDialog({this.employee});

  final _Employee? employee;

  @override
  State<_EmployeeDialog> createState() => _EmployeeDialogState();
}

class _EmployeeDialogState extends State<_EmployeeDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _codeController = TextEditingController(
    text: widget.employee?.code,
  );
  late final _nameController = TextEditingController(
    text: widget.employee?.name,
  );
  late final _positionController = TextEditingController(
    text: widget.employee?.position,
  );
  late final _dateController = TextEditingController(
    text: widget.employee?.startDate,
  );
  late String _department = widget.employee?.department ?? 'Cocina';
  late String _status = widget.employee?.status ?? 'Activo';

  @override
  void dispose() {
    _codeController.dispose();
    _nameController.dispose();
    _positionController.dispose();
    _dateController.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      _Employee(
        _codeController.text.trim(),
        _nameController.text.trim(),
        _positionController.text.trim(),
        _department,
        _dateController.text.trim(),
        status: _status,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.employee == null ? 'Nuevo empleado' : 'Editar empleado',
      ),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _textField(_codeController, 'Código'),
                _textField(_nameController, 'Nombre completo'),
                _textField(_positionController, 'Cargo'),
                _textField(_dateController, 'Fecha de ingreso'),
                DropdownButtonFormField<String>(
                  initialValue: _department,
                  decoration: const InputDecoration(labelText: 'Departamento'),
                  items:
                      const ['Cocina', 'Salón', 'Administración', 'Logística']
                          .map(
                            (item) => DropdownMenuItem(
                              value: item,
                              child: Text(item),
                            ),
                          )
                          .toList(),
                  onChanged: (value) =>
                      setState(() => _department = value ?? _department),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: _status,
                  decoration: const InputDecoration(labelText: 'Estado'),
                  items: const ['Activo', 'Vacaciones', 'Inactivo']
                      .map(
                        (item) =>
                            DropdownMenuItem(value: item, child: Text(item)),
                      )
                      .toList(),
                  onChanged: (value) =>
                      setState(() => _status = value ?? _status),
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

  Widget _textField(TextEditingController controller, String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        decoration: InputDecoration(labelText: label),
        validator: (value) =>
            value == null || value.trim().isEmpty ? 'Campo obligatorio.' : null,
      ),
    );
  }
}
