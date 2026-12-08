import '../../../core/constants/roles.dart';
import '../../../core/utils/json_helpers.dart';

class AuthUser {
  const AuthUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.roleCode,
    required this.roleLabel,
    required this.clusterId,
    required this.permissions,
  });

  final String id;
  final String name;
  final String email;
  final UserRole role;
  final String roleCode;
  final String roleLabel;
  final String? clusterId;
  final Map<String, bool> permissions;

  bool hasPermission(String key) => permissions[key] == true;

  factory AuthUser.fromJson(Map<String, Object?> map) {
    final UserRole? parsedRole = UserRole.tryParse(readString(map, 'role'));
    if (parsedRole == null) {
      throw const FormatException('Role pengguna tidak dikenali');
    }

    final Map<String, Object?> rawPerms = asJsonMap(map['permissions']);
    final Map<String, bool> parsedPerms = <String, bool>{};
    for (final MapEntry<String, Object?> entry in rawPerms.entries) {
      if (entry.value is bool) {
        parsedPerms[entry.key] = entry.value as bool;
      }
    }

    final String rawCluster = readString(map, 'clusterId');
    return AuthUser(
      id: readString(map, 'id'),
      name: readString(map, 'name'),
      email: readString(map, 'email'),
      role: parsedRole,
      roleCode: readString(map, 'roleCode', fallback: parsedRole.apiValue),
      roleLabel: readString(map, 'roleLabel', fallback: parsedRole.label),
      clusterId: rawCluster.isEmpty ? null : rawCluster,
      permissions: Map<String, bool>.unmodifiable(parsedPerms),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'name': name,
        'email': email,
        'role': role.apiValue,
        'roleCode': roleCode,
        'roleLabel': roleLabel,
        'clusterId': clusterId,
        'permissions': permissions,
      };
}
