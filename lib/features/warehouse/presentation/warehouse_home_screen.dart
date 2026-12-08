import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/json_helpers.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/state_views.dart';
import '../../common/presentation/shift_attendance_card.dart';
import '../data/warehouse_repository.dart';

class WarehouseHomeScreen extends ConsumerStatefulWidget {
  const WarehouseHomeScreen({super.key});

  @override
  ConsumerState<WarehouseHomeScreen> createState() => _WarehouseHomeScreenState();
}

class _WarehouseHomeScreenState extends ConsumerState<WarehouseHomeScreen> {
  bool _loading = true;
  String? _error;
  int _packingCount = 0;
  int _routeCount = 0;
  int _openIssues = 0;
  int _vehicleCount = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final WarehouseRepository repo = ref.read(warehouseRepositoryProvider);
      final List<Object> res = await Future.wait(<Future<Object>>[
        repo.getPackingLists(),
        repo.getRoutes(),
        repo.getIssues(),
        repo.getVehicles(),
      ]);
      final List<Map<String, Object?>> issues = res[2] as List<Map<String, Object?>>;
      if (mounted) {
        setState(() {
          _packingCount = (res[0] as List<Map<String, Object?>>).length;
          _routeCount = (res[1] as List<Map<String, Object?>>).length;
          _openIssues = issues
              .where((Map<String, Object?> i) => readString(i, 'status').toUpperCase() == 'OPEN')
              .length;
          _vehicleCount = (res[3] as List<Map<String, Object?>>).length;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingStateView(message: 'Memuat Workspace Gudang...');
    if (_error != null) return ErrorStateView(message: _error!, onRetry: _load);

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: <Widget>[
          ShiftAttendanceCard(onShiftChanged: _load),
          const SizedBox(height: 12),
          const SectionHeader(
            title: 'Workspace Kepala Gudang',
            subtitle: 'Kontrol muatan dari Admin, penyusunan trip, retur, dan armada.',
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.55,
            children: <Widget>[
              _WhMetric(
                label: 'Muatan Dirilis',
                value: '$_packingCount',
                color: AppTheme.primary,
                onTap: () => context.go('/warehouse/packing'),
              ),
              _WhMetric(
                label: 'Trip Pengiriman',
                value: '$_routeCount',
                color: AppTheme.brandNavy,
                onTap: () => context.go('/warehouse/routes'),
              ),
              _WhMetric(
                label: 'Kendala / Retur Terbuka',
                value: '$_openIssues',
                color: AppTheme.warning,
                onTap: () => context.go('/warehouse/issues'),
              ),
              _WhMetric(
                label: 'Armada Terdaftar',
                value: '$_vehicleCount',
                color: AppTheme.success,
                onTap: () => context.go('/warehouse/vehicles'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const SectionHeader(
            title: 'Alur Kerja Gudang',
            subtitle: 'Susun perjalanan, verifikasi PICK/CHECK/LOAD, & tangani retur.',
          ),
          const SizedBox(height: 10),
          _WhQuickCard(
            icon: Icons.report_problem_outlined,
            title: 'Kendala Pengiriman & Retur',
            subtitle: 'Klaim, catat tindak lanjut, dan selesaikan kendala serah terima.',
            onTap: () => context.go('/warehouse/issues'),
          ),
          const SizedBox(height: 8),
          _WhQuickCard(
            icon: Icons.build_outlined,
            title: 'Kelayakan Armada & Servis',
            subtitle: 'Perbarui kondisi truk dan catat riwayat servis berkala.',
            onTap: () => context.go('/warehouse/vehicles'),
          ),
          const SizedBox(height: 8),
          _WhQuickCard(
            icon: Icons.assignment_late_outlined,
            title: 'Perlu Tindakan Gudang',
            subtitle: 'Lihat antrean muatan, trip belum ditutup, dan kendala prioritas.',
            onTap: () => context.go('/warehouse/attention'),
          ),
        ],
      ),
    );
  }
}

class _WhMetric extends StatelessWidget {
  const _WhMetric({
    required this.label,
    required this.value,
    required this.color,
    required this.onTap,
  });

  final String label;
  final String value;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: color)),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}

class _WhQuickCard extends StatelessWidget {
  const _WhQuickCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: AppCard(
        child: Row(
          children: <Widget>[
            Icon(icon, color: AppTheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(subtitle, style: const TextStyle(fontSize: 12, color: AppTheme.onSurfaceVariant)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppTheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}
