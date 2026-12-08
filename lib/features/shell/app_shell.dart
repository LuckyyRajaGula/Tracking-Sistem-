import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/config/app_config.dart';
import '../../core/constants/roles.dart';
import '../../core/theme/app_theme.dart';
import '../../features/auth/domain/auth_user.dart';
import '../../features/auth/presentation/auth_controller.dart';

class _NavItem {
  const _NavItem({required this.label, required this.icon, required this.route});
  final String label;
  final IconData icon;
  final String route;
}

class AppShell extends ConsumerWidget {
  const AppShell({
    super.key,
    required this.location,
    required this.child,
  });

  final String location;
  final Widget child;

  List<_NavItem> _tabsForRole(UserRole role) {
    return switch (role) {
      UserRole.sales => const <_NavItem>[
          _NavItem(label: 'PJP', icon: Icons.navigation_outlined, route: '/sales'),
          _NavItem(label: 'Order', icon: Icons.shopping_bag_outlined, route: '/sales/orders'),
          _NavItem(label: 'Tindak Lanjut', icon: Icons.fact_check_outlined, route: '/sales/follow-up'),
          _NavItem(label: 'NOO', icon: Icons.add_business_outlined, route: '/sales/noo'),
        ],
      UserRole.supervisor => const <_NavItem>[
          _NavItem(label: 'Beranda', icon: Icons.dashboard_outlined, route: '/supervisor'),
          _NavItem(label: 'Persetujuan', icon: Icons.fact_check_outlined, route: '/supervisor/approvals'),
          _NavItem(label: 'Lapangan', icon: Icons.assignment_turned_in_outlined, route: '/supervisor/field'),
          _NavItem(label: 'Tim GPS', icon: Icons.map_outlined, route: '/supervisor/team'),
        ],
      UserRole.admin => const <_NavItem>[
          _NavItem(label: 'Hub Admin', icon: Icons.grid_view_outlined, route: '/admin'),
          _NavItem(label: 'Approval', icon: Icons.fact_check_outlined, route: '/admin/approvals'),
          _NavItem(label: 'Packing', icon: Icons.inventory_2_outlined, route: '/admin/packing'),
          _NavItem(label: 'Laporan', icon: Icons.bar_chart_outlined, route: '/admin/reports'),
        ],
      UserRole.kepalaGudang => const <_NavItem>[
          _NavItem(label: 'Gudang', icon: Icons.warehouse_outlined, route: '/warehouse'),
          _NavItem(label: 'Muatan', icon: Icons.inventory_2_outlined, route: '/warehouse/packing'),
          _NavItem(label: 'Trip', icon: Icons.local_shipping_outlined, route: '/warehouse/routes'),
          _NavItem(label: 'Kendala', icon: Icons.report_problem_outlined, route: '/warehouse/issues'),
        ],
      UserRole.supir => const <_NavItem>[
          _NavItem(label: 'Tugas Kirim', icon: Icons.local_shipping_outlined, route: '/driver'),
          _NavItem(label: 'Kendala', icon: Icons.report_problem_outlined, route: '/driver/issues'),
        ],
    };
  }

  /// Full module list per role (mirrors the web sidebar groups).
  List<_NavItem> _drawerForRole(UserRole role) {
    return switch (role) {
      UserRole.sales => const <_NavItem>[
          _NavItem(label: 'Kunjungan Hari Ini (PJP)', icon: Icons.navigation_outlined, route: '/sales'),
          _NavItem(label: 'Order Saya', icon: Icons.shopping_bag_outlined, route: '/sales/orders'),
          _NavItem(label: 'Perlu Tindakan', icon: Icons.fact_check_outlined, route: '/sales/follow-up'),
          _NavItem(label: 'Outlet Baru (NOO)', icon: Icons.add_business_outlined, route: '/sales/noo'),
          _NavItem(label: 'Jadwal & Direktori Outlet', icon: Icons.calendar_month_outlined, route: '/sales/schedule'),
        ],
      UserRole.supervisor => const <_NavItem>[
          _NavItem(label: 'Command Center', icon: Icons.dashboard_outlined, route: '/supervisor'),
          _NavItem(label: 'Persetujuan', icon: Icons.fact_check_outlined, route: '/supervisor/approvals'),
          _NavItem(label: 'Supervisi Lapangan', icon: Icons.assignment_turned_in_outlined, route: '/supervisor/field'),
          _NavItem(label: 'Tim, GPS & PJP', icon: Icons.map_outlined, route: '/supervisor/team'),
          _NavItem(label: 'Validasi Outlet', icon: Icons.store_mall_directory_outlined, route: '/supervisor/validation'),
          _NavItem(label: 'Perlu Tindakan', icon: Icons.assignment_late_outlined, route: '/supervisor/attention'),
          _NavItem(label: 'Laporan', icon: Icons.bar_chart_outlined, route: '/supervisor/reports'),
        ],
      UserRole.admin => const <_NavItem>[
          _NavItem(label: 'Hub Admin', icon: Icons.grid_view_outlined, route: '/admin'),
          _NavItem(label: 'Order, NOO & Unlock', icon: Icons.fact_check_outlined, route: '/admin/approvals'),
          _NavItem(label: 'Packing & Pengiriman', icon: Icons.inventory_2_outlined, route: '/admin/packing'),
          _NavItem(label: 'Perlu Tindakan', icon: Icons.assignment_late_outlined, route: '/admin/attention'),
          _NavItem(label: 'Validasi Outlet', icon: Icons.store_mall_directory_outlined, route: '/admin/validation'),
          _NavItem(label: 'Armada & Servis', icon: Icons.local_shipping_outlined, route: '/admin/vehicles'),
          _NavItem(label: 'Tim, GPS & PJP', icon: Icons.map_outlined, route: '/admin/team'),
          _NavItem(label: 'Master Data', icon: Icons.storage_outlined, route: '/admin/master'),
          _NavItem(label: 'Laporan', icon: Icons.bar_chart_outlined, route: '/admin/reports'),
          _NavItem(label: 'Pengaturan Sistem', icon: Icons.settings_outlined, route: '/admin/config'),
        ],
      UserRole.kepalaGudang => const <_NavItem>[
          _NavItem(label: 'Beranda Gudang', icon: Icons.warehouse_outlined, route: '/warehouse'),
          _NavItem(label: 'Muatan dari Admin', icon: Icons.inventory_2_outlined, route: '/warehouse/packing'),
          _NavItem(label: 'Perjalanan Pengiriman', icon: Icons.local_shipping_outlined, route: '/warehouse/routes'),
          _NavItem(label: 'Kendala & Retur', icon: Icons.report_problem_outlined, route: '/warehouse/issues'),
          _NavItem(label: 'Kendaraan & Servis', icon: Icons.build_outlined, route: '/warehouse/vehicles'),
          _NavItem(label: 'Perlu Tindakan', icon: Icons.assignment_late_outlined, route: '/warehouse/attention'),
        ],
      UserRole.supir => const <_NavItem>[
          _NavItem(label: 'Trip Saya', icon: Icons.local_shipping_outlined, route: '/driver'),
          _NavItem(label: 'Kendala Pengiriman', icon: Icons.report_problem_outlined, route: '/driver/issues'),
        ],
    };
  }

  void _showSecurityAccountSheet(BuildContext context, WidgetRef ref, AuthUser user, bool compromised) {
    showModalBottomSheet<void>(
      context: context,
      builder: (BuildContext ctx) => Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(user.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(
              '${user.email} • ${user.roleLabel}',
              style: const TextStyle(fontSize: 13, color: AppTheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                compromised ? Icons.warning_amber_rounded : Icons.verified_user_outlined,
                color: compromised ? AppTheme.warning : AppTheme.success,
              ),
              title: Text(compromised ? 'Peringatan Integritas Perangkat' : 'Keamanan Perangkat Aktif'),
              subtitle: Text(
                'TLS Pinning: ${AppConfig.tlsCertSha256Pins.isNotEmpty ? 'Aktif (${AppConfig.tlsCertSha256Pins.length} pin)' : 'System CA'} • Idle Timeout: ${AppConfig.idleTimeout.inMinutes} mnt',
                style: const TextStyle(fontSize: 12),
              ),
            ),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.error),
              onPressed: () async {
                Navigator.of(ctx).pop();
                await ref.read(authControllerProvider.notifier).logout();
              },
              icon: const Icon(Icons.logout),
              label: const Text('Keluar & Cabut Sesi'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AuthState authState = ref.watch(authControllerProvider);
    final AuthUser? user = authState.user;
    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final List<_NavItem> tabs = _tabsForRole(user.role);
    final List<_NavItem> drawerItems = _drawerForRole(user.role);
    int selectedIndex = tabs.indexWhere((_NavItem t) => t.route == location);
    final bool tabSelected = selectedIndex >= 0;
    if (selectedIndex < 0) selectedIndex = 0;

    return Scaffold(
      drawer: Drawer(
        child: SafeArea(
          child: ListView(
            children: <Widget>[
              ListTile(
                title: Text(user.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(user.roleLabel),
              ),
              const Divider(height: 1),
              ...drawerItems.map(
                (_NavItem item) => ListTile(
                  leading: Icon(
                    item.icon,
                    color: item.route == location ? AppTheme.primary : AppTheme.onSurfaceVariant,
                  ),
                  title: Text(item.label),
                  selected: item.route == location,
                  onTap: () {
                    Navigator.of(context).pop();
                    context.go(item.route);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text('Sinar Anugrah'),
            Text(
              '${user.name} (${user.roleLabel})',
              style: const TextStyle(fontSize: 11.5, color: AppTheme.onSurfaceVariant),
            ),
          ],
        ),
        actions: <Widget>[
          IconButton(
            tooltip: 'Notifikasi',
            onPressed: () => context.push('/notifications'),
            icon: const Icon(Icons.notifications_outlined),
          ),
          IconButton(
            tooltip: 'Akun & Keamanan',
            onPressed: () => _showSecurityAccountSheet(
              context,
              ref,
              user,
              authState.deviceCompromised,
            ),
            icon: const Icon(Icons.security_outlined),
          ),
        ],
      ),
      body: child,
      bottomNavigationBar: tabs.length <= 1
          ? null
          : NavigationBar(
              selectedIndex: selectedIndex,
              labelBehavior: tabSelected
                  ? NavigationDestinationLabelBehavior.alwaysShow
                  : NavigationDestinationLabelBehavior.onlyShowSelected,
              onDestinationSelected: (int index) {
                context.go(tabs[index].route);
              },
              destinations: tabs
                  .map(
                    (_NavItem t) => NavigationDestination(
                      icon: Icon(t.icon),
                      label: t.label,
                    ),
                  )
                  .toList(),
            ),
    );
  }
}
