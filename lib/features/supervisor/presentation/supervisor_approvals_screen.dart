import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/json_helpers.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/status_badge.dart';
import '../data/supervisor_repository.dart';

class SupervisorApprovalsScreen extends ConsumerStatefulWidget {
  const SupervisorApprovalsScreen({super.key});

  @override
  ConsumerState<SupervisorApprovalsScreen> createState() => _SupervisorApprovalsScreenState();
}

class _SupervisorApprovalsScreenState extends ConsumerState<SupervisorApprovalsScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, Object?>> _routeChanges = const <Map<String, Object?>>[];
  List<Map<String, Object?>> _unlocks = const <Map<String, Object?>>[];
  List<Map<String, Object?>> _offPjps = const <Map<String, Object?>>[];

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
      final List<List<Map<String, Object?>>> res = await Future.wait(<Future<List<Map<String, Object?>>>>[
        repo.getRouteChanges(),
        repo.getUnlockRequests(),
        repo.getOffPjpList(),
      ]);
      if (mounted) {
        setState(() {
          _routeChanges = res[0];
          _unlocks = res[1];
          _offPjps = res[2];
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

  Future<void> _runAction(Future<void> Function() action, String okMessage) async {
    try {
      await action();
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(okMessage)));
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
      length: 3,
      child: Column(
        children: <Widget>[
          const TabBar(
            tabs: <Tab>[
              Tab(text: 'Toko Tutup'),
              Tab(text: 'Unlock GPS'),
              Tab(text: 'Off-PJP'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: <Widget>[
                _buildRouteChangeList(),
                _buildUnlockList(),
                _buildOffPjpList(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRouteChangeList() {
    if (_routeChanges.isEmpty) {
      return const EmptyStateView(title: 'Tidak ada laporan kendala rute');
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(14),
        itemCount: _routeChanges.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (BuildContext ctx, int idx) {
          final Map<String, Object?> item = _routeChanges[idx];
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
                        readString(item, 'reason', fallback: 'Kendala Rute'),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    StatusBadge.fromStatus(status),
                  ],
                ),
                if (status == 'PENDING') ...<Widget>[
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      ElevatedButton(
                        onPressed: () => _runAction(
                          () => ref.read(supervisorRepositoryProvider).skipRouteChange(id),
                          'Kunjungan disetujui skip.',
                        ),
                        child: const Text('Setujui Skip'),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () => _runAction(
                          () => ref.read(supervisorRepositoryProvider).rejectRouteChange(id),
                          'Laporan ditolak.',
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

  Widget _buildUnlockList() {
    if (_unlocks.isEmpty) {
      return const EmptyStateView(title: 'Tidak ada permohonan unlock');
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(14),
        itemCount: _unlocks.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (BuildContext ctx, int idx) {
          final Map<String, Object?> item = _unlocks[idx];
          final String id = readString(item, 'id');
          final String status = readString(item, 'status', fallback: 'PENDING');
          final Map<String, Object?> outlet = asJsonMap(item['outlet']);
          return AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        readString(outlet, 'name', fallback: 'Outlet'),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    StatusBadge.fromStatus(status),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  readString(item, 'reason', fallback: '-'),
                  style: const TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant),
                ),
                if (status == 'PENDING') ...<Widget>[
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      ElevatedButton(
                        onPressed: () => _runAction(
                          () => ref.read(supervisorRepositoryProvider).handleUnlockRequest(id, true),
                          'Permohonan unlock disetujui.',
                        ),
                        child: const Text('Setujui'),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () => _runAction(
                          () => ref.read(supervisorRepositoryProvider).handleUnlockRequest(id, false),
                          'Permohonan unlock ditolak.',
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

  Widget _buildOffPjpList() {
    if (_offPjps.isEmpty) {
      return const EmptyStateView(title: 'Tidak ada kunjungan Off-PJP');
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(14),
        itemCount: _offPjps.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (BuildContext ctx, int idx) {
          final Map<String, Object?> item = _offPjps[idx];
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
                        readString(item, 'outletName', fallback: 'Kunjungan Off-PJP'),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    StatusBadge.fromStatus(status),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  readString(item, 'reason', fallback: '-'),
                  style: const TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant),
                ),
                if (status == 'PENDING') ...<Widget>[
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      ElevatedButton(
                        onPressed: () => _runAction(
                          () => ref.read(supervisorRepositoryProvider).validateOffPjp(id, true),
                          'Kunjungan Off-PJP divalidasi.',
                        ),
                        child: const Text('Validasi'),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () => _runAction(
                          () => ref.read(supervisorRepositoryProvider).validateOffPjp(
                                id,
                                false,
                                note: 'Ditolak Supervisor',
                              ),
                          'Kunjungan Off-PJP ditolak.',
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
