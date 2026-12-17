enum AttendanceType {
  entry('entrada', 'Entrada'),
  breakStart('inicio_descanso', 'Inicio de descanso'),
  breakEnd('fin_descanso', 'Fin de descanso'),
  exit('salida', 'Salida');

  const AttendanceType(this.value, this.label);

  final String value;
  final String label;

  static AttendanceType fromValue(String value) => switch (value) {
    'entrada' => AttendanceType.entry,
    'inicio_descanso' => AttendanceType.breakStart,
    'fin_descanso' => AttendanceType.breakEnd,
    'salida' => AttendanceType.exit,
    _ => throw const FormatException('Tipo de marcación local inválido.'),
  };
}

class AttendanceRecord {
  const AttendanceRecord({
    required this.eventId,
    required this.type,
    required this.deviceTimestamp,
    required this.locationCapturedAt,
    required this.latitude,
    required this.longitude,
    required this.accuracyMeters,
    required this.signedPayload,
    required this.signature,
    required this.publicKey,
  });

  final String eventId;
  final AttendanceType type;
  final DateTime deviceTimestamp;
  final DateTime locationCapturedAt;
  final double latitude;
  final double longitude;
  final double accuracyMeters;
  final String signedPayload;
  final String signature;
  final String publicKey;

  Map<String, Object> toJson() => {
    'eventId': eventId,
    'type': type.value,
    'deviceTimestamp': deviceTimestamp.toUtc().toIso8601String(),
    'locationCapturedAt': locationCapturedAt.toUtc().toIso8601String(),
    'latitude': latitude,
    'longitude': longitude,
    'accuracyMeters': accuracyMeters,
    'signedPayload': signedPayload,
    'signature': signature,
    'publicKey': publicKey,
  };

  factory AttendanceRecord.fromJson(Map<String, Object?> value) {
    final eventId = value['eventId'];
    final type = value['type'];
    final deviceTimestamp = value['deviceTimestamp'];
    final locationCapturedAt = value['locationCapturedAt'];
    final latitude = value['latitude'];
    final longitude = value['longitude'];
    final accuracyMeters = value['accuracyMeters'];
    final signedPayload = value['signedPayload'];
    final signature = value['signature'];
    final publicKey = value['publicKey'];

    if (eventId is! String ||
        type is! String ||
        deviceTimestamp is! String ||
        locationCapturedAt is! String ||
        latitude is! num ||
        longitude is! num ||
        accuracyMeters is! num ||
        signedPayload is! String ||
        signature is! String ||
        publicKey is! String) {
      throw const FormatException('Registro local de marcación inválido.');
    }

    final parsedDeviceTimestamp = DateTime.parse(deviceTimestamp).toUtc();
    final parsedLocationCapturedAt = DateTime.parse(
      locationCapturedAt,
    ).toUtc();
    final parsedLatitude = latitude.toDouble();
    final parsedLongitude = longitude.toDouble();
    final parsedAccuracy = accuracyMeters.toDouble();
    if (eventId.isEmpty ||
        signedPayload.isEmpty ||
        signature.isEmpty ||
        publicKey.isEmpty ||
        !parsedLatitude.isFinite ||
        parsedLatitude < -90 ||
        parsedLatitude > 90 ||
        !parsedLongitude.isFinite ||
        parsedLongitude < -180 ||
        parsedLongitude > 180 ||
        !parsedAccuracy.isFinite ||
        parsedAccuracy < 0) {
      throw const FormatException('Registro local de marcación inválido.');
    }

    return AttendanceRecord(
      eventId: eventId,
      type: AttendanceType.fromValue(type),
      deviceTimestamp: parsedDeviceTimestamp,
      locationCapturedAt: parsedLocationCapturedAt,
      latitude: parsedLatitude,
      longitude: parsedLongitude,
      accuracyMeters: parsedAccuracy,
      signedPayload: signedPayload,
      signature: signature,
      publicKey: publicKey,
    );
  }
}

List<AttendanceType> availableAttendanceTypes(
  Iterable<AttendanceRecord> records,
  DateTime now,
) {
  final localNow = now.toLocal();
  final todayRecords =
      records
          .where((record) {
            final localDate = record.deviceTimestamp.toLocal();
            return localDate.year == localNow.year &&
                localDate.month == localNow.month &&
                localDate.day == localNow.day;
          })
          .toList()
        ..sort(
          (left, right) =>
              left.deviceTimestamp.compareTo(right.deviceTimestamp),
        );

  if (todayRecords.isEmpty) return const [AttendanceType.entry];

  return switch (todayRecords.last.type) {
    AttendanceType.entry => const [
      AttendanceType.breakStart,
      AttendanceType.exit,
    ],
    AttendanceType.breakStart => const [AttendanceType.breakEnd],
    AttendanceType.breakEnd => const [
      AttendanceType.breakStart,
      AttendanceType.exit,
    ],
    AttendanceType.exit => const [],
  };
}
