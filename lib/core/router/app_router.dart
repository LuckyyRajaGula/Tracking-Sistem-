import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/admin/presentation/admin_approvals_screen.dart';
import '../../features/admin/presentation/admin_config_screen.dart';
import '../../features/admin/presentation/admin_home_screen.dart';
import '../../features/admin/presentation/admin_master_screen.dart';
import '../../features/admin/presentation/admin_packing_screen.dart';
import '../../features/admin/presentation/admin_reports_screen.dart';
import '../../features/common/presentation/attention_queue_screen.dart';
import '../../features/common/presentation/outlet_validation_screen.dart';
import '../../features/common/presentation/vehicles_screen.dart';
import '../../features/driver/presentation/driver_issues_screen.dart';
import '../../features/sales/presentation/sales_follow_up_screen.dart';
import '../../features/sales/presentation/sales_schedule_screen.dart';
import '../../features/supervisor/presentation/supervisor_field_screen.dart';
import '../../features/warehouse/presentation/warehouse_issues_screen.dart';
import '../../features/auth/domain/auth_user.dart';
import '../../features/auth/presentation/auth_controller.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/driver/presentation/driver_home_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/sales/presentation/sales_home_screen.dart';
import '../../features/sales/presentation/sales_noo_screen.dart';
import '../../features/sales/presentation/sales_orders_screen.dart';
import '../../features/shell/app_shell.dart';
import '../../features/supervisor/presentation/supervisor_approvals_screen.dart';
import '../../features/supervisor/presentation/supervisor_home_screen.dart';
import '../../features/supervisor/presentation/supervisor_team_screen.dart';
import '../../features/warehouse/presentation/warehouse_home_screen.dart';
import '../../features/warehouse/presentation/warehouse_packing_screen.dart';
import '../../features/warehouse/presentation/warehouse_routes_screen.dart';
import '../constants/roles.dart';

/// Pure RBAC redirect evaluator (also unit-tested directly).
String? resolveAuthorizedRedirect({
  required AuthState authState,
  required String location,
}) {
  final bool isLoginRoute = location == '/login';
  final bool isSplashRoute = location == '/splash';

  if (authState.status == AuthStatus.initial) {
    return isSplashRoute ? null : '/splash';
  }

  if (!authState.isAuthenticated) {
    return isLoginRoute ? null : '/login';
  }

  final AuthUser user = authState.user!;
  final String home = user.role.homeRoute;

  if (isLoginRoute || isSplashRoute || location == '/') {
    return home;
  }

  if (location == '/notifications') {
    return null;
  }

  final UserRole? requiredRole = roleForRoutePrefix(location);
  if (requiredRole != null && requiredRole != user.role) {
    return home;
  }

  return null;
}

UserRole? roleForRoutePrefix(String location) {
  if (location.startsWith('/sales')) return UserRole.sales;
  if (location.startsWith('/supervisor')) return UserRole.supervisor;
  if (location.startsWith('/admin')) return UserRole.admin;
  if (location.startsWith('/warehouse')) return UserRole.kepalaGudang;
  if (location.startsWith('/driver')) return UserRole.supir;
  return null;
}

final Provider<GoRouter> appRouterProvider = Provider<GoRouter>((Ref ref) {
  final AuthState authState = ref.watch(authControllerProvider);

  return GoRouter(
    initialLocation: '/splash',
    redirect: (BuildContext context, GoRouterState state) => resolveAuthorizedRedirect(
      authState: authState,
      location: state.matchedLocation,
    ),
    routes: <RouteBase>[
      GoRoute(
        path: '/splash',
        builder: (BuildContext context, GoRouterState state) => const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        ),
      ),
      GoRoute(
        path: '/login',
        builder: (BuildContext context, GoRouterState state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/notifications',
        builder: (BuildContext context, GoRouterState state) => const NotificationsScreen(),
      ),
      ShellRoute(
        builder: (BuildContext context, GoRouterState state, Widget child) => AppShell(
          location: state.matchedLocation,
          child: child,
        ),
        routes: <RouteBase>[
          // Sales
          GoRoute(path: '/sales', builder: (_, _) => const SalesHomeScreen()),
          GoRoute(path: '/sales/orders', builder: (_, _) => const SalesOrdersScreen()),
          GoRoute(path: '/sales/noo', builder: (_, _) => const SalesNooScreen()),
          GoRoute(path: '/sales/follow-up', builder: (_, _) => const SalesFollowUpScreen()),
          GoRoute(path: '/sales/schedule', builder: (_, _) => const SalesScheduleScreen()),

          // Supervisor
          GoRoute(path: '/supervisor', builder: (_, _) => const SupervisorHomeScreen()),
          GoRoute(path: '/supervisor/approvals', builder: (_, _) => const SupervisorApprovalsScreen()),
          GoRoute(path: '/supervisor/team', builder: (_, _) => const SupervisorTeamScreen()),
          GoRoute(path: '/supervisor/field', builder: (_, _) => const SupervisorFieldScreen()),
          GoRoute(path: '/supervisor/attention', builder: (_, _) => const AttentionQueueScreen()),
          GoRoute(path: '/supervisor/validation', builder: (_, _) => const OutletValidationScreen()),
          GoRoute(path: '/supervisor/reports', builder: (_, _) => const AdminReportsScreen()),

          // Admin
          GoRoute(path: '/admin', builder: (_, _) => const AdminHomeScreen()),
          GoRoute(path: '/admin/approvals', builder: (_, _) => const AdminApprovalsScreen()),
          GoRoute(path: '/admin/master', builder: (_, _) => const AdminMasterScreen()),
          GoRoute(path: '/admin/reports', builder: (_, _) => const AdminReportsScreen()),
          GoRoute(path: '/admin/packing', builder: (_, _) => const AdminPackingScreen()),
          GoRoute(path: '/admin/attention', builder: (_, _) => const AttentionQueueScreen()),
          GoRoute(path: '/admin/validation', builder: (_, _) => const OutletValidationScreen()),
          GoRoute(path: '/admin/vehicles', builder: (_, _) => const VehiclesScreen(canCreate: true)),
          GoRoute(path: '/admin/team', builder: (_, _) => const SupervisorTeamScreen()),
          GoRoute(path: '/admin/config', builder: (_, _) => const AdminConfigScreen()),

          // Kepala Gudang
          GoRoute(path: '/warehouse', builder: (_, _) => const WarehouseHomeScreen()),
          GoRoute(path: '/warehouse/packing', builder: (_, _) => const WarehousePackingScreen()),
          GoRoute(path: '/warehouse/routes', builder: (_, _) => const WarehouseRoutesScreen()),
          GoRoute(path: '/warehouse/issues', builder: (_, _) => const WarehouseIssuesScreen()),
          GoRoute(path: '/warehouse/vehicles', builder: (_, _) => const VehiclesScreen()),
          GoRoute(path: '/warehouse/attention', builder: (_, _) => const AttentionQueueScreen()),

          // Supir
          GoRoute(path: '/driver', builder: (_, _) => const DriverHomeScreen()),
          GoRoute(path: '/driver/issues', builder: (_, _) => const DriverIssuesScreen()),
        ],
      ),
    ],
  );
});
