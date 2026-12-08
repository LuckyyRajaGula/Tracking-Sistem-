import 'package:flutter_test/flutter_test.dart';
import 'package:st_flutter/core/constants/roles.dart';
import 'package:st_flutter/core/router/app_router.dart';
import 'package:st_flutter/features/auth/domain/auth_user.dart';
import 'package:st_flutter/features/auth/presentation/auth_controller.dart';

AuthUser _userFor(UserRole role) => AuthUser(
      id: 'u-1',
      name: 'Tester',
      email: 'tester@sinaranugrah.id',
      role: role,
      roleCode: role.apiValue,
      roleLabel: role.label,
      clusterId: null,
      permissions: const <String, bool>{},
    );

void main() {
  group('RBAC Router Guard', () {
    test('unauthenticated user is redirected to /login from protected routes', () {
      const AuthState state = AuthState(status: AuthStatus.unauthenticated);
      expect(resolveAuthorizedRedirect(authState: state, location: '/sales'), '/login');
      expect(resolveAuthorizedRedirect(authState: state, location: '/admin'), '/login');
      expect(resolveAuthorizedRedirect(authState: state, location: '/login'), isNull);
    });

    test('blocks cross-role deep link access and redirects to own home workspace', () {
      final AuthState salesAuth = AuthState(
        status: AuthStatus.authenticated,
        user: _userFor(UserRole.sales),
      );
      expect(resolveAuthorizedRedirect(authState: salesAuth, location: '/admin'), '/sales');
      expect(resolveAuthorizedRedirect(authState: salesAuth, location: '/supervisor/approvals'), '/sales');
      expect(resolveAuthorizedRedirect(authState: salesAuth, location: '/warehouse'), '/sales');
      expect(resolveAuthorizedRedirect(authState: salesAuth, location: '/driver'), '/sales');
      expect(resolveAuthorizedRedirect(authState: salesAuth, location: '/sales/orders'), isNull);
      expect(resolveAuthorizedRedirect(authState: salesAuth, location: '/notifications'), isNull);
    });

    test('redirects authenticated user away from /login to their role workspace', () {
      final AuthState driverAuth = AuthState(
        status: AuthStatus.authenticated,
        user: _userFor(UserRole.supir),
      );
      expect(resolveAuthorizedRedirect(authState: driverAuth, location: '/login'), '/driver');
      expect(resolveAuthorizedRedirect(authState: driverAuth, location: '/driver'), isNull);
    });
  });
}
