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
    test('every role can open all of its own module routes but no other role\'s', () {
      const Map<UserRole, List<String>> own = <UserRole, List<String>>{
        UserRole.sales: <String>['/sales', '/sales/orders', '/sales/follow-up', '/sales/noo', '/sales/schedule'],
        UserRole.supervisor: <String>[
          '/supervisor',
          '/supervisor/approvals',
          '/supervisor/field',
          '/supervisor/team',
          '/supervisor/attention',
          '/supervisor/validation',
          '/supervisor/reports',
        ],
        UserRole.admin: <String>[
          '/admin',
          '/admin/approvals',
          '/admin/packing',
          '/admin/master',
          '/admin/reports',
          '/admin/attention',
          '/admin/validation',
          '/admin/vehicles',
          '/admin/team',
          '/admin/config',
        ],
        UserRole.kepalaGudang: <String>[
          '/warehouse',
          '/warehouse/packing',
          '/warehouse/routes',
          '/warehouse/issues',
          '/warehouse/vehicles',
          '/warehouse/attention',
        ],
        UserRole.supir: <String>['/driver', '/driver/issues'],
      };
      for (final MapEntry<UserRole, List<String>> entry in own.entries) {
        final AuthState auth = AuthState(
          status: AuthStatus.authenticated,
          user: _userFor(entry.key),
        );
        for (final String route in entry.value) {
          expect(resolveAuthorizedRedirect(authState: auth, location: route), isNull, reason: '$route for ${entry.key}');
        }
        for (final MapEntry<UserRole, List<String>> other in own.entries) {
          if (other.key == entry.key) continue;
          for (final String route in other.value) {
            expect(
              resolveAuthorizedRedirect(authState: auth, location: route),
              entry.key.homeRoute,
              reason: '$route must be blocked for ${entry.key}',
            );
          }
        }
      }
    });
  });
}
