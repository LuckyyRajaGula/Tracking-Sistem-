import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class DeviceIntegrityReport {
  const DeviceIntegrityReport({
    required this.isRooted,
    required this.isDebuggable,
    required this.hasTestKeys,
  });

  final bool isRooted;
  final bool isDebuggable;
  final bool hasTestKeys;

  bool get isCompromised => isRooted || hasTestKeys || (kReleaseMode && isDebuggable);
}

/// Checks Android device integrity signals via native MethodChannel.
class DeviceIntegrityService {
  const DeviceIntegrityService();

  static const MethodChannel _channel = MethodChannel('id.sinaranugrah.st_flutter/device_security');

  Future<DeviceIntegrityReport> inspect() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return const DeviceIntegrityReport(
        isRooted: false,
        isDebuggable: false,
        hasTestKeys: false,
      );
    }
    try {
      final Map<Object?, Object?>? raw =
          await _channel.invokeMapMethod<Object?, Object?>('getDeviceSecuritySignals');
      if (raw == null) {
        return const DeviceIntegrityReport(
          isRooted: false,
          isDebuggable: false,
          hasTestKeys: false,
        );
      }
      return DeviceIntegrityReport(
        isRooted: raw['isRooted'] == true,
        isDebuggable: raw['isDebuggable'] == true,
        hasTestKeys: raw['hasTestKeys'] == true,
      );
    } on MissingPluginException {
      return const DeviceIntegrityReport(
        isRooted: false,
        isDebuggable: false,
        hasTestKeys: false,
      );
    } on PlatformException {
      return const DeviceIntegrityReport(
        isRooted: false,
        isDebuggable: false,
        hasTestKeys: false,
      );
    }
  }
}
