import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../services/attendance_location_service.dart';
import '../services/attendance_record.dart';
import '../services/device_security_service.dart';
import '../services/local_attendance_store.dart';
import 'device_enrollment_screen.dart';

class MyAttendanceScreen extends StatefulWidget {
  const MyAttendanceScreen({
    super.key,
    this.readOnly = false,
    this.localTestMode = false,
  });

  final bool readOnly;
  final bool localTestMode;

  @override
  State<MyAttendanceScreen> createState() => _MyAttendanceScreenState();
}

class _MyAttendanceScreenState extends State<MyAttendanceScreen> {
  final _security = DeviceSecurityService();
  final _location = AttendanceLocationService();
  final _store = LocalAttendanceStore();
  DeviceKeyInfo? _keyInfo;
  List<AttendanceRecord> _records = const [];
  String? _securityError;
  bool _biometricAvailable = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadDevice();
  }

  Future<void> _loadDevice() async {
    try {
      final biometricAvailable = await _security.isStrongBiometricAvailable();
      final keyInfo = await _security.getPublicKey();
      final records = await _store.getRecords();
      if (!mounted) return;
      setState(() {
        _biometricAvailable = biometricAvailable;
        _keyInfo = keyInfo;
        _records = records;
      });
    } on PlatformException catch (error) {
      if (mounted) setState(() => _securityError = error.message ?? error.code);
    } on MissingPluginException {
      if (mounted) {
        setState(
          () => _securityError =
              'La biometría y el Keystore seguro solo están disponibles en Android.',
        );
      }
    } on FormatException catch (error) {
      if (mounted) setState(() => _securityError = error.message);
    }
  }

  Future<void> _register(AttendanceType type) async {
    if (_busy ||
        widget.readOnly ||
        !widget.localTestMode ||
        !_biometricAvailable ||
        _keyInfo == null ||
        !availableAttendanceTypes(_records, DateTime.now()).contains(type)) {
      return;
    }

    setState(() {
      _busy = true;
      _securityError = null;
    });

    try {
      final location = await _location.captureForMarking();
      final deviceTimestamp = DateTime.now().toUtc();
      final locationAge = deviceTimestamp.difference(location.capturedAt).abs();
      if (locationAge > const Duration(minutes: 2)) {
        throw const AttendanceLocationException(
          'La ubicación recibida está desactualizada. Intente de nuevo.',
        );
      }

      final eventId = _newEventId(deviceTimestamp);
      final payload = jsonEncode({
        'version': 1,
        'eventId': eventId,
        'type': type.value,
        'deviceTimestamp': deviceTimestamp.toIso8601String(),
        'location': {
          'latitude': location.latitude,
          'longitude': location.longitude,
          'accuracyMeters': location.accuracyMeters,
          'capturedAt': location.capturedAt.toIso8601String(),
        },
      });
      final signature = await _security.signPayload(payload);
      if (signature.publicKey != _keyInfo!.publicKey) {
        throw StateError(
          'La clave de firma no coincide con la clave enrolada.',
        );
      }

      final record = AttendanceRecord(
        eventId: eventId,
        type: type,
        deviceTimestamp: deviceTimestamp,
        locationCapturedAt: location.capturedAt,
        latitude: location.latitude,
        longitude: location.longitude,
        accuracyMeters: location.accuracyMeters,
        signedPayload: payload,
        signature: signature.signature,
        publicKey: signature.publicKey,
      );
      await _store.saveRecord(record);
      final records = await _store.getRecords();
      if (!mounted) return;
      setState(() => _records = records);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${type.label} guardada localmente. Pendiente de API; no se envió a PostgreSQL.',
          ),
        ),
      );
    } on AttendanceLocationException catch (error) {
      _showError(error.message);
    } on PlatformException catch (error) {
      _showError(error.message ?? error.code);
    } on MissingPluginException {
      _showError('La biometría segura no está disponible en este dispositivo.');
    } on FormatException catch (error) {
      _showError(error.message);
    } on StateError catch (error) {
      _showError(error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _newEventId(DateTime timestamp) {
    final randomPart = Random.secure().nextInt(1 << 32).toRadixString(16);
    return 'local-${timestamp.microsecondsSinceEpoch}-$randomPart';
  }

  void _showError(String message) {
    if (!mounted) return;
    setState(() => _securityError = message);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final availableTypes = availableAttendanceTypes(
      _records,
      DateTime.now(),
    );
    final canMark =
        widget.localTestMode &&
        !widget.readOnly &&
        !_busy &&
        _biometricAvailable &&
        _keyInfo != null;

    return Scaffold(
      appBar: AppBar(title: const Text('Mi marcación')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Asistencia personal',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          const Text(
            'Cada evento de prueba solicita ubicación y autorización biométrica. La clave privada permanece en el Keystore del teléfono.',
          ),
          const SizedBox(height: 16),
          _NoticeCard(
            icon: widget.localTestMode
                ? Icons.phone_android
                : Icons.cloud_off_outlined,
            title: widget.localTestMode
                ? 'Prueba local, no autenticada'
                : 'Marcaciones reales no disponibles',
            message: widget.localTestMode
                ? 'Los eventos quedan cifrados en este teléfono. No se identifica al trabajador, no se valida la geocerca y todavía no se envían a la base PostgreSQL.'
                : 'La API de RRHH no está conectada. La sesión actual no puede registrar ni sincronizar marcaciones.',
            color: const Color(0xFF9A5A00),
            background: const Color(0xFFFFF4E5),
          ),
          const SizedBox(height: 12),
          Card(
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Estado de este teléfono',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  if (_keyInfo != null)
                    Text('Clave de firma creada · ${_keyInfo!.fingerprint}')
                  else
                    const Text('Teléfono sin enrolar.'),
                  if (_biometricAvailable)
                    const Text('Biometría fuerte disponible.')
                  else
                    const Text('Biometría fuerte no disponible.'),
                  if (_securityError != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _securityError!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ],
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: widget.readOnly
                        ? null
                        : () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const DeviceEnrollmentScreen(),
                            ),
                          ),
                    icon: const Icon(Icons.fingerprint),
                    label: Text(
                      widget.readOnly
                          ? 'Enrolamiento no disponible'
                          : _keyInfo == null
                          ? 'Enrolar teléfono'
                          : 'Ver consentimiento y clave',
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Registrar marcación',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  for (final type in AttendanceType.values)
                    if (availableTypes.contains(type))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: canMark ? () => _register(type) : null,
                            icon: Icon(_iconFor(type)),
                            label: Text(type.label),
                          ),
                        ),
                      ),
                  if (_busy)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(8),
                        child: CircularProgressIndicator(),
                      ),
                    ),
                  if (!widget.localTestMode || widget.readOnly)
                    const Text(
                      'Los botones solo se habilitan en el modo de prueba local y nunca en la sesión de demostración.',
                      style: TextStyle(color: Colors.blueGrey),
                    )
                  else if (_keyInfo == null || !_biometricAvailable)
                    const Text(
                      'Enrole este teléfono y configure biometría fuerte para habilitar las pruebas.',
                      style: TextStyle(color: Colors.blueGrey),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Historial local',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  if (_records.isEmpty)
                    Text(
                      'Aún no hay eventos guardados en este teléfono.',
                      style: TextStyle(color: Colors.blueGrey.shade700),
                    )
                  else
                    for (final record in _records)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.pending_outlined),
                        title: Text(record.type.label),
                        subtitle: Text(
                          '${record.deviceTimestamp.toLocal()}\n'
                          'Pendiente de API · precisión ${record.accuracyMeters.toStringAsFixed(0)} m',
                        ),
                        isThreeLine: true,
                      ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  IconData _iconFor(AttendanceType type) => switch (type) {
    AttendanceType.entry => Icons.login,
    AttendanceType.breakStart => Icons.free_breakfast_outlined,
    AttendanceType.breakEnd => Icons.coffee_outlined,
    AttendanceType.exit => Icons.logout,
  };
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({
    required this.icon,
    required this.title,
    required this.message,
    required this.color,
    required this.background,
  });

  final IconData icon;
  final String title;
  final String message;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: background,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(color: color, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(message, style: TextStyle(color: color)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
