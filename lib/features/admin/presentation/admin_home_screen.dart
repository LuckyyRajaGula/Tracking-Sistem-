import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/json_helpers.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/state_views.dart';
import '../data/admin_repository.dart';

class AdminHomeScreen extends ConsumerStatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  ConsumerState<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends ConsumerState<AdminHomeScreen> {
  bool _loading = true;
  String? _error;
  int _pendingOrders = 0;
  int _pendingNoo = 0;
  int _usersCount = 0;
  int _outletsCount = 0;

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
      final AdminRepository repo = ref.read(adminRepositoryProvider);
      final List<List<Map<String, Object?>>> res = await Future.wait(<Future<List<Map<String, Object?>>>>[
        repo.getOrders(),
        repo.getNooRegistrations(),
        repo.getUsers(),
        repo.getOutlets(),
      ]);
      if (mounted) {
        setState(() {
          _pendingOrders = res[0]
              .where((Map<String, Object?> e) => readString(e, 'status').toUpperCase() == 'PENDING')
              .length;
          _pendingNoo = res[1]
              .where((Map<String, Object?> e) => readString(e, 'status').toUpperCase().contains('PENDING'))
              .length;
          _usersCount = res[2].length;
          _outletsCount = res[3].length;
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
    if (_loading) return const LoadingStateView(message: 'Memuat Hub Admin...');
    if (_error != null) return ErrorStateView(message: _error!, onRetry: _load);

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: <Widget>[
          const SectionHeader(
            title: 'Hub Utama Admin',
            subtitle: 'Ringkasan antrean persetujuan dan master operasional.',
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
              _AdminMetric(label: 'Order Menunggu', value: '$_pendingOrders', color: AppTheme.warning),
              _AdminMetric(label: 'NOO Menunggu', value: '$_pendingNoo', color: AppTheme.primary),
              _AdminMetric(label: 'Total Pengguna', value: '$_usersCount', color: AppTheme.brandNavy),
              _AdminMetric(label: 'Master Outlet', value: '$_outletsCount', color: AppTheme.success),
            ],
          ),
        ],
      ),
    );
  }
}

class _AdminMetric extends StatelessWidget {
  const _AdminMetric({required this.label, required this.value, required this.color});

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
          Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: color)),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}
