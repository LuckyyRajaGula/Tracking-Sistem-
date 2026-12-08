import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/json_helpers.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/state_views.dart';
import '../data/supervisor_repository.dart';

class SupervisorHomeScreen extends ConsumerStatefulWidget {
  const SupervisorHomeScreen({super.key});

  @override
  ConsumerState<SupervisorHomeScreen> createState() => _SupervisorHomeScreenState();
}

class _SupervisorHomeScreenState extends ConsumerState<SupervisorHomeScreen> {
  bool _loading = true;
  String? _error;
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
        repo.getRouteChanges(),
        repo.getUnlockRequests(),
        repo.getOffPjpList(),
        repo.getLiveLocations(),
        repo.getClusters(),
      ]);

      if (mounted) {
        setState(() {
          _pendingRouteChanges = results[0]
              .where((Map<String, Object?> e) => readString(e, 'status').toUpperCase() == 'PENDING')
              .length;
          _pendingUnlocks = results[1]
              .where((Map<String, Object?> e) => readString(e, 'status').toUpperCase() == 'PENDING')
              .length;
          _pendingOffPjp = results[2]
              .where((Map<String, Object?> e) => readString(e, 'status').toUpperCase() == 'PENDING')
              .length;
          _activeTeamCount = results[3].length;
          _clusterCount = results[4].length;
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
          const SectionHeader(
            title: 'Command Center Supervisor',
            subtitle: 'Pantau persetujuan lapangan, tim GPS, dan klaster PJP.',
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
              _KpiTile(label: 'Toko Tutup Pending', value: '$_pendingRouteChanges', color: AppTheme.warning),
              _KpiTile(label: 'Permohonan Unlock', value: '$_pendingUnlocks', color: AppTheme.primary),
              _KpiTile(label: 'Validasi Off-PJP', value: '$_pendingOffPjp', color: AppTheme.error),
              _KpiTile(label: 'Tim GPS / Klaster', value: '$_activeTeamCount / $_clusterCount', color: AppTheme.success),
            ],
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
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Text(
            value,
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: color),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
