import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/json_helpers.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/state_views.dart';
import '../data/admin_repository.dart';

class AdminReportsScreen extends ConsumerStatefulWidget {
  const AdminReportsScreen({super.key});

  @override
  ConsumerState<AdminReportsScreen> createState() => _AdminReportsScreenState();
}

class _AdminReportsScreenState extends ConsumerState<AdminReportsScreen> {
  bool _loading = true;
  String? _error;
  Map<String, Object?> _dashboard = const <String, Object?>{};
  List<Map<String, Object?>> _dailyCalls = const <Map<String, Object?>>[];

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
      final List<Object> res = await Future.wait(<Future<Object>>[
        repo.getDashboardReport(),
        repo.getDailyCalls(),
      ]);
      if (mounted) {
        setState(() {
          _dashboard = res[0] as Map<String, Object?>;
          _dailyCalls = res[1] as List<Map<String, Object?>>;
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
    if (_loading) return const LoadingStateView();
    if (_error != null) return ErrorStateView(message: _error!, onRetry: _load);

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: <Widget>[
          const SectionHeader(title: 'Ringkasan Laporan & Daily Call'),
          const SizedBox(height: 10),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text('Metrik Dashboard Distribusi', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text(
                  _dashboard.isEmpty
                      ? 'Tidak ada data agregat.'
                      : _dashboard.entries.take(6).map((MapEntry<String, Object?> e) => '${e.key}: ${e.value}').join('\n'),
                  style: const TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const SectionHeader(title: 'Daily Call Monitor'),
          const SizedBox(height: 8),
          if (_dailyCalls.isEmpty)
            const EmptyStateView(title: 'Belum ada data Daily Call hari ini')
          else
            ..._dailyCalls.map((Map<String, Object?> call) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppCard(
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(readString(call, 'salesName', fallback: readString(call, 'name', fallback: 'Sales'))),
                    subtitle: Text(
                      'Kunjungan: ${readInt(call, 'visitedCount')} / ${readInt(call, 'plannedCount')}',
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
