import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/json_helpers.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/state_views.dart';
import '../../common/presentation/shift_attendance_card.dart';
import '../data/supervisor_repository.dart';

class SupervisorHomeScreen extends ConsumerStatefulWidget {
  const SupervisorHomeScreen({super.key});

  @override
  ConsumerState<SupervisorHomeScreen> createState() => _SupervisorHomeScreenState();
}

class _SupervisorHomeScreenState extends ConsumerState<SupervisorHomeScreen> {
  bool _loading = true;
  String? _error;
  int _pendingOrders = 0;
  int _pendingNoo = 0;
  int _pendingRouteChanges = 0;
  int _pendingUnlocks = 0;
  int _pendingOffPjp = 0;
  int _activeTeamCount = 0;
  int _clusterCount = 0;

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
      final SupervisorRepository repo = ref.read(supervisorRepositoryProvider);
      final List<List<Map<String, Object?>>> results = await Future.wait(<Future<List<Map<String, Object?>>>>[
        repo.getOrders(),
        repo.getNooRegistrations(),
        repo.getRouteChanges(),
        repo.getUnlockRequests(),
        repo.getOffPjpList(),
        repo.getLiveLocations(),
        repo.getClusters(),
      ]);

      if (mounted) {
        setState(() {
          _pendingOrders = results[0]
              .where((Map<String, Object?> e) => readString(e, 'status').toUpperCase() == 'PENDING_APPROVAL')
              .length;
          _pendingNoo = results[1]
              .where((Map<String, Object?> e) =>
                  readString(e, 'registrationStatus', fallback: readString(e, 'status')).toUpperCase() == 'SUBMITTED')
              .length;
          _pendingRouteChanges = results[2]
              .where((Map<String, Object?> e) => readString(e, 'status').toUpperCase() == 'PENDING_APPROVAL')
              .length;
          _pendingUnlocks = results[3]
              .where((Map<String, Object?> e) => readString(e, 'status').toUpperCase() == 'PENDING_APPROVAL')
              .length;
          _pendingOffPjp = results[4]
              .where((Map<String, Object?> e) => readString(e, 'status').toUpperCase() == 'PENDING')
              .length;
          _activeTeamCount = results[5].length;
          _clusterCount = results[6].length;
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
    if (_loading) return const LoadingStateView(message: 'Memuat Command Center...');
    if (_error != null) return ErrorStateView(message: _error!, onRetry: _load);

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: <Widget>[
          ShiftAttendanceCard(onShiftChanged: _load),
          const SizedBox(height: 12),
          const SectionHeader(
            title: 'Command Center Supervisor',
            subtitle: 'Antrean keputusan tim, supervisi lapangan, dan monitoring.',
          ),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.55,
            children: <Widget>[
              _KpiTile(
                label: 'Order & NOO Menunggu',
                value: '$_pendingOrders / $_pendingNoo',
                color: AppTheme.primary,
                onTap: () => context.go('/supervisor/approvals'),
              ),
              _KpiTile(
                label: 'Kendala Rute & Unlock',
                value: '$_pendingRouteChanges / $_pendingUnlocks',
                color: AppTheme.warning,
                onTap: () => context.go('/supervisor/approvals'),
              ),
              _KpiTile(
                label: 'Off-PJP Menunggu',
                value: '$_pendingOffPjp',
                color: AppTheme.error,
                onTap: () => context.go('/supervisor/approvals'),
              ),
              _KpiTile(
                label: 'Tim GPS / Klaster',
                value: '$_activeTeamCount / $_clusterCount',
                color: AppTheme.success,
                onTap: () => context.go('/supervisor/team'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const SectionHeader(
            title: 'Modul Operasional Supervisor',
            subtitle: 'Akses cepat seluruh alur kerja sesuai versi web.',
          ),
          const SizedBox(height: 10),
          _ModuleTile(
            icon: Icons.fact_check_outlined,
            title: 'Supervisi & Audit Lapangan',
            subtitle: 'Catat audit gerai, checklist POSM, dan tinjau tindak lanjut sales.',
            onTap: () => context.go('/supervisor/field'),
          ),
          const SizedBox(height: 8),
          _ModuleTile(
            icon: Icons.store_mall_directory_outlined,
            title: 'Validasi & Tugas Outlet',
            subtitle: 'Buka tinjauan lokasi outlet dan tugaskan pemeriksaan ke sales.',
            onTap: () => context.go('/supervisor/validation'),
          ),
          const SizedBox(height: 8),
          _ModuleTile(
            icon: Icons.assignment_late_outlined,
            title: 'Perlu Tindakan',
            subtitle: 'Pantau tenggat, pengecualian presensi, dan eskalasi tim.',
            onTap: () => context.go('/supervisor/attention'),
          ),
          const SizedBox(height: 8),
          _ModuleTile(
            icon: Icons.bar_chart_outlined,
            title: 'Rekap & Daily Call Tim',
            subtitle: 'Lihat realisasi kunjungan, omzet, dan absensi harian tim.',
            onTap: () => context.go('/supervisor/reports'),
          ),
        ],
      ),
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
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

class _ModuleTile extends StatelessWidget {
  const _ModuleTile({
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
