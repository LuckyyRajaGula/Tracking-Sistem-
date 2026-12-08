/// User roles synchronized with `Sales-Tracking-System/client/src/constants/roles.js`
/// and `server/src/middlewares/auth.middleware.js`.
enum UserRole {
  sales('SALES', 'Sales Field', '/sales'),
  supervisor('SUPERVISOR', 'Supervisor', '/supervisor'),
  admin('ADMIN', 'Admin', '/admin'),
  kepalaGudang('KEPALA_GUDANG', 'Kepala Gudang', '/warehouse'),
  supir('SUPIR', 'Supir', '/driver');

  const UserRole(this.apiValue, this.label, this.homeRoute);

  final String apiValue;
  final String label;
  final String homeRoute;

  static UserRole? tryParse(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final String normalized = raw.trim().toUpperCase();
    for (final UserRole role in UserRole.values) {
      if (role.apiValue == normalized) return role;
    }
    return null;
  }
}
