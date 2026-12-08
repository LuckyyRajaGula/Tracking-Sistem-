import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:st_flutter/core/network/api_client.dart';
import 'package:st_flutter/core/security/device_integrity_service.dart';
import 'package:st_flutter/core/security/secure_storage_service.dart';
import 'package:st_flutter/features/auth/presentation/login_screen.dart';
import 'package:st_flutter/main.dart';

class _EmptyMemorySecureStorage extends FlutterSecureStorage {
  @override
  Future<void> write({
    required String key,
    required String? value,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {}

  @override
  Future<String?> read({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async =>
      null;

  @override
  Future<void> delete({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {}
}

class _CleanDeviceIntegrityService extends DeviceIntegrityService {
  const _CleanDeviceIntegrityService();

  @override
  Future<DeviceIntegrityReport> inspect() async => const DeviceIntegrityReport(
        isRooted: false,
        isDebuggable: false,
        hasTestKeys: false,
      );
}

void main() {
  testWidgets('StFlutterApp boots to LoginScreen without Riverpod initialization errors',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          secureStorageProvider.overrideWithValue(
            SecureStorageService(storage: _EmptyMemorySecureStorage()),
          ),
          deviceIntegrityProvider.overrideWithValue(
            const _CleanDeviceIntegrityService(),
          ),
        ],
        child: const StFlutterApp(),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Masuk ke Akun Operasional'), findsOneWidget);
  });
}
