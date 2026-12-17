import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'attendance_record.dart';

abstract interface class AttendanceKeyValueStore {
  Future<Map<String, String>> readAll();
  Future<void> write({required String key, required String value});
}

class FlutterSecureAttendanceStore implements AttendanceKeyValueStore {
  const FlutterSecureAttendanceStore();

  static const _storage = FlutterSecureStorage();

  @override
  Future<Map<String, String>> readAll() => _storage.readAll();

  @override
  Future<void> write({required String key, required String value}) =>
      _storage.write(key: key, value: value);
}

class LocalAttendanceStore {
  LocalAttendanceStore({AttendanceKeyValueStore? storage})
    : _storage = storage ?? const FlutterSecureAttendanceStore();

  static const _eventPrefix = 'rrhh.local_attendance.event.';
  static const _consentKey = 'rrhh.local_attendance.biometric_consent';

  final AttendanceKeyValueStore _storage;

  Future<List<AttendanceRecord>> getRecords() async {
    final values = await _storage.readAll();
    final records = <AttendanceRecord>[];
    for (final entry in values.entries) {
      if (!entry.key.startsWith(_eventPrefix)) continue;
      final decoded = jsonDecode(entry.value);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Registro local de marcación inválido.');
      }
      records.add(AttendanceRecord.fromJson(decoded));
    }
    records.sort(
      (left, right) =>
          right.deviceTimestamp.compareTo(left.deviceTimestamp),
    );
    return records;
  }

  Future<void> saveRecord(AttendanceRecord record) => _storage.write(
    key: '$_eventPrefix${record.eventId}',
    value: jsonEncode(record.toJson()),
  );

  Future<void> saveBiometricConsent(DateTime acceptedAt) =>
      _storage.write(
        key: _consentKey,
        value: jsonEncode({
          'version': '1.0',
          'acceptedAt': acceptedAt.toUtc().toIso8601String(),
        }),
      );
}
