import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../services/device_security_service.dart';
import '../services/local_attendance_store.dart';

class DeviceEnrollmentScreen extends StatefulWidget {
  const DeviceEnrollmentScreen({super.key});

  @override
  State<DeviceEnrollmentScreen> createState() => _DeviceEnrollmentScreenState();
}

class _DeviceEnrollmentScreenState extends State<DeviceEnrollmentScreen> {
  final _security = DeviceSecurityService();
  final _attendanceStore = LocalAttendanceStore();
  bool _consentGiven = false;
  bool _busy = false;
  bool _biometricAvailable = false;
  String? _error;
  DeviceKeyInfo? _keyInfo;

  @override
  void initState() {
    super.initState();
    _loadDeviceState();
  }

  Future<void> _loadDeviceState() async {
    try {
      final biometricAvailable = await _security.isStrongBiometricAvailable();
      final keyInfo = await _security.getPublicKey();
      if (!mounted) return;
      setState(() {
        _biometricAvailable = biometricAvailable;
        _keyInfo = keyInfo;
      });
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message ?? error.code);
    } on MissingPluginException {
      if (!mounted) return;
      setState(
        () =>
            _error = 'El enrolamiento seguro solo está disponible en Android.',
      );
    } on FormatException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    }
  }

  Future<void> _enroll() async {
    if (!_consentGiven) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final keyInfo = await _security.enrollDevice();
      await _attendanceStore.saveBiometricConsent(DateTime.now());
      if (!mounted) return;
      setState(() => _keyInfo = keyInfo);
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message ?? error.code);
    } on MissingPluginException {
      if (!mounted) return;
      setState(
        () =>
            _error = 'El enrolamiento seguro solo está disponible en Android.',
      );
    } on FormatException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Enrolar teléfono')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Protección biométrica',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          const Text(
            'Al enrolar este teléfono se crea una clave de firma privada dentro del Android Keystore.',
          ),
          const SizedBox(height: 16),
          const _PrivacyItem(
            icon: Icons.key_outlined,
            text: 'La clave privada no se exporta ni se envía fuera del dispositivo.',
          ),
          const _PrivacyItem(
            icon: Icons.fingerprint,
            text: 'Se exige biometría fuerte del sistema en cada firma. La app no recibe ni guarda tu huella o rostro.',
          ),
          const _PrivacyItem(
            icon: Icons.public,
            text: 'La ubicación se solicitará por separado, solo al intentar una marcación y cuando el servidor esté conectado.',
          ),
          const _PrivacyItem(
            icon: Icons.cloud_outlined,
            text: 'La clave pública y el consentimiento quedan pendientes de registro en el servidor hasta que exista la API de RRHH.',
          ),
          const SizedBox(height: 16),
          CheckboxListTile(
            value: _consentGiven,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            onChanged: _busy
                ? null
                : (value) => setState(() => _consentGiven = value ?? false),
            title: const Text(
              'He leído y acepto el uso de biometría para autorizar firmas de marcación en este teléfono.',
            ),
          ),
          if (!_biometricAvailable && _keyInfo == null) ...[
            const SizedBox(height: 8),
            const _StatusNotice(
              message: 'No se detecta biometría fuerte. Configura huella o rostro en Android para enrolar este dispositivo.',
              isError: true,
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 8),
            _StatusNotice(message: _error!, isError: true),
          ],
          if (_keyInfo case final info?) ...[
            const SizedBox(height: 8),
            const _StatusNotice(
              message: 'La clave está creada en el Keystore y el consentimiento se guardó localmente. Falta la API para registrar ambos en el servidor.',
              isError: false,
            ),
            const SizedBox(height: 8),
            SelectableText(
              'Huella de la clave pública\n${info.fingerprint}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: !_consentGiven || _busy || !_biometricAvailable
                ? null
                : _enroll,
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.phonelink_lock_outlined),
            label: Text(
              _keyInfo == null
                  ? 'Aceptar y enrolar'
                  : 'Confirmar con biometría',
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Este paso solo crea o confirma una clave en el teléfono; no inicia sesión ni registra una marcación.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.blueGrey.shade600, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _PrivacyItem extends StatelessWidget {
  const _PrivacyItem({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: const Color(0xFF079BE5)),
      title: Text(text, style: const TextStyle(fontSize: 14)),
    );
  }
}

class _StatusNotice extends StatelessWidget {
  const _StatusNotice({required this.message, required this.isError});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final color = isError ? const Color(0xFF9A5A00) : const Color(0xFF156B42);
    final background = isError
        ? const Color(0xFFFFF4E5)
        : const Color(0xFFEAF7EF);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isError ? Icons.info_outline : Icons.check_circle_outline,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(message, style: TextStyle(color: color)),
          ),
        ],
      ),
    );
  }
}
