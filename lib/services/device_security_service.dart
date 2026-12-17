import 'package:flutter/services.dart';

class DeviceKeyInfo {
  const DeviceKeyInfo({required this.publicKey, required this.fingerprint});

  final String publicKey;
  final String fingerprint;

  factory DeviceKeyInfo.fromMap(Map<Object?, Object?> value) {
    final publicKey = value['publicKey'];
    final fingerprint = value['fingerprint'];
    if (publicKey is! String || fingerprint is! String) {
      throw const FormatException(
        'Respuesta inválida del Keystore de Android.',
      );
    }
    return DeviceKeyInfo(publicKey: publicKey, fingerprint: fingerprint);
  }
}

class DeviceSignature {
  const DeviceSignature({required this.signature, required this.publicKey});

  final String signature;
  final String publicKey;

  factory DeviceSignature.fromMap(Map<Object?, Object?> value) {
    final signature = value['signature'];
    final publicKey = value['publicKey'];
    if (signature is! String || publicKey is! String) {
      throw const FormatException('Respuesta de firma inválida.');
    }
    return DeviceSignature(signature: signature, publicKey: publicKey);
  }
}

class DeviceSecurityService {
  static const _channel = MethodChannel('rrhh/device_security');

  Future<bool> isStrongBiometricAvailable() async {
    return await _channel.invokeMethod<bool>('isBiometricAvailable') ?? false;
  }

  Future<DeviceKeyInfo?> getPublicKey() async {
    final value = await _channel.invokeMethod<Object?>('getPublicKey');
    if (value == null) return null;
    if (value is! Map<Object?, Object?>) {
      throw const FormatException(
        'Respuesta inválida del Keystore de Android.',
      );
    }
    return DeviceKeyInfo.fromMap(value);
  }

  Future<DeviceKeyInfo> enrollDevice() async {
    final value = await _channel.invokeMethod<Object?>('enrollDevice');
    if (value is! Map<Object?, Object?>) {
      throw const FormatException('No se pudo completar el enrolamiento.');
    }
    return DeviceKeyInfo.fromMap(value);
  }

  Future<DeviceSignature> signPayload(String payload) async {
    final value = await _channel.invokeMethod<Object?>('signPayload', {
      'payload': payload,
    });
    if (value is! Map<Object?, Object?>) {
      throw const FormatException('No se pudo firmar la marcación.');
    }
    return DeviceSignature.fromMap(value);
  }
}
