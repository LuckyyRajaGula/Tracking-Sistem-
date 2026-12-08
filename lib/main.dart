import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'core/config/app_config.dart';
import 'core/router/app_router.dart';
import 'core/security/session_timeout_guard.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/presentation/auth_controller.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  AppConfig.validateRuntimeSecurity();
  runApp(const ProviderScope(child: StFlutterApp()));
}

class StFlutterApp extends ConsumerWidget {
  const StFlutterApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AuthState authState = ref.watch(authControllerProvider);
    final GoRouter router = ref.watch(appRouterProvider);

    return SessionTimeoutGuard(
      isAuthenticated: authState.isAuthenticated,
      onSessionTimeout: () => ref.read(authControllerProvider.notifier).handleSessionExpired(),
      child: MaterialApp.router(
        title: 'Sinar Anugrah Sales',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        routerConfig: router,
      ),
    );
  }
}
