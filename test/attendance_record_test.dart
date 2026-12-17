import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/services/attendance_record.dart';
import 'package:flutter_application_1/services/local_attendance_store.dart';

void main() {
  group('availableAttendanceTypes', () {
    final today = DateTime(2026, 12, 12, 9);

    test('starts with entry and follows the break/exit sequence', () {
      expect(
        availableAttendanceTypes(const [], today),
        [AttendanceType.entry],
      );

      final entry = _record(AttendanceType.entry, today);
      expect(
        availableAttendanceTypes([entry], today),
        [AttendanceType.breakStart, AttendanceType.exit],
      );

      final breakStart = _record(
        AttendanceType.breakStart,
        today.add(const Duration(hours: 2)),
      );
      expect(
        availableAttendanceTypes([entry, breakStart], today),
        [AttendanceType.breakEnd],
      );

      final breakEnd = _record(
        AttendanceType.breakEnd,
        today.add(const Duration(hours: 3)),
      );
      expect(
        availableAttendanceTypes([entry, breakStart, breakEnd], today),
        [AttendanceType.breakStart, AttendanceType.exit],
      );

      final exit = _record(
        AttendanceType.exit,
        today.add(const Duration(hours: 8)),
      );
      expect(
        availableAttendanceTypes(
          [entry, breakStart, breakEnd, exit],
          today,
        ),
        isEmpty,
      );
    });

    test('ignores events from other local dates', () {
      final yesterday = _record(
        AttendanceType.entry,
        today.subtract(const Duration(days: 1)),
      );
      expect(
        availableAttendanceTypes([yesterday], today),
        [AttendanceType.entry],
      );
    });
  });

  test('secure store persists records and skips unrelated secure values', () async {
    final storage = _MemoryKeyValueStore();
    final store = LocalAttendanceStore(storage: storage);
    final record = _record(
      AttendanceType.entry,
      DateTime.utc(2026, 12, 12, 13),
    );

    await storage.write(key: 'another.service.token', value: 'secret');
    await store.saveRecord(record);

    expect((await store.getRecords()).single.eventId, record.eventId);
    expect(
      storage.values.keys.where((key) => key.contains('local_attendance')),
      hasLength(1),
    );
  });
}

AttendanceRecord _record(AttendanceType type, DateTime timestamp) =>
    AttendanceRecord(
      eventId: '${type.value}-${timestamp.microsecondsSinceEpoch}',
      type: type,
      deviceTimestamp: timestamp.toUtc(),
      locationCapturedAt: timestamp.toUtc(),
      latitude: 10.1,
      longitude: -66.9,
      accuracyMeters: 8,
      signedPayload: '{}',
      signature: 'signature',
      publicKey: 'public-key',
    );

class _MemoryKeyValueStore implements AttendanceKeyValueStore {
  final Map<String, String> values = {};

  @override
  Future<Map<String, String>> readAll() async => Map.of(values);

  @override
  Future<void> write({required String key, required String value}) async {
    values[key] = value;
  }
}
