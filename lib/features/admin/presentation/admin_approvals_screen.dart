import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/json_helpers.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/status_badge.dart';
import '../data/admin_repository.dart';

class AdminApprovalsScreen extends ConsumerStatefulWidget {
  const AdminApprovalsScreen({super.key});

  @override
  ConsumerState<AdminApprovalsScreen> createState() => _AdminApprovalsScreenState();
}

class _AdminApprovalsScreenState extends ConsumerState<AdminApprovalsScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, Object?>> _orders = const <Map<String, Object?>>[];
  List<Map<String, Object?>> _noos = const <Map<String, Object?>>[];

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
      ]);
      if (mounted) {
        setState(() {
          _orders = res[0];
          _noos = res[1];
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

  Future<void> _runAction(Future<void> Function() action, String okMsg) async {
    try {
      await action();
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(okMsg)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingStateView();
    if (_error != null) return ErrorStateView(message: _error!, onRetry: _load);

    return DefaultTabController(
      length: 2,
      child: Column(
        children: <Widget>[
          const TabBar(
            tabs: <Tab>[
              Tab(text: 'Persetujuan Order'),
              Tab(text: 'Persetujuan NOO'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: <Widget>[
                _buildOrderTab(),
                _buildNooTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderTab() {
    if (_orders.isEmpty) return const EmptyStateView(title: 'Tidak ada antrean order');
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(14),
        itemCount: _orders.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (BuildContext ctx, int idx) {
          final Map<String, Object?> o = _orders[idx];
          final String id = readString(o, 'id');
          final String status = readString(o, 'status', fallback: 'PENDING');
          final Map<String, Object?> outlet = asJsonMap(o['outlet']);
          final num total = readDoubleOrNull(o, 'totalAmount') ?? 0;
          return AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        readString(o, 'code', fallback: id),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    StatusBadge.fromStatus(status),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${readString(outlet, 'name', fallback: 'Outlet')} â€¢ ${AppFormatters.rupiah(total)}',
                  style: const TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant),
                ),
                if (status == 'PENDING') ...<Widget>[
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      ElevatedButton(
                        onPressed: () => _runAction(
                          () => ref.read(adminRepositoryProvider).approveOrder(id),
                          'Order disetujui.',
                        ),
                        child: const Text('Setujui'),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () => _runAction(
                          () => ref.read(adminRepositoryProvider).rejectOrder(id, 'Ditolak Admin'),
                          'Order ditolak.',
                        ),
                        child: const Text('Tolak'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildNooTab() {
    if (_noos.isEmpty) return const EmptyStateView(title: 'Tidak ada antrean NOO');
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(14),
        itemCount: _noos.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (BuildContext ctx, int idx) {
          final Map<String, Object?> item = _noos[idx];
          final String id = readString(item, 'id');
          final String status = readString(item, 'status', fallback: 'PENDING');
          return AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        readString(item, 'name', fallback: 'NOO'),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    StatusBadge.fromStatus(status),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  readString(item, 'address', fallback: '-'),
                  style: const TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant),
                ),
                if (status.toUpperCase().contains('PENDING')) ...<Widget>[
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      ElevatedButton(
                        onPressed: () => _runAction(
                          () => ref.read(adminRepositoryProvider).approveNoo(id),
                          'NOO disetujui.',
                        ),
                        child: const Text('Setujui'),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () => _runAction(
                          () => ref.read(adminRepositoryProvider).rejectNoo(id, 'Data tidak lengkap'),
                          'NOO ditolak.',
                        ),
                        child: const Text('Tolak'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
