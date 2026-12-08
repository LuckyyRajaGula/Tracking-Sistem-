import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/json_helpers.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_search_bar.dart';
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
  List<Map<String, Object?>> _orders = const <Map<String, Object?>>[];
  List<Map<String, Object?>> _noos = const <Map<String, Object?>>[];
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
        repo.getOrders(),
        repo.getNooRegistrations(),
        repo.getRouteChanges(),
        repo.getUnlockRequests(),
        repo.getOffPjpList(),
      ]);
      if (mounted) {
        setState(() {
          _orders = res[0];
          _noos = res[1];
          _routeChanges = res[2];
          _unlocks = res[3];
          _offPjps = res[4];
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

  Future<String?> _promptReason(String title, String label, {int minLength = 3}) async {
    final TextEditingController ctrl = TextEditingController();
    final String? res = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          decoration: InputDecoration(labelText: label),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Batal')),
          ElevatedButton(
            onPressed: () {
              if (ctrl.text.trim().length < minLength) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  SnackBar(content: Text('Isi minimal $minLength karakter.')),
                );
                return;
              }
              Navigator.of(ctx).pop(ctrl.text.trim());
            },
            child: const Text('Kirim'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    return res;
  }

  Future<void> _rerouteDialog(String routeChangeId) async {
    try {
      final SupervisorRepository repo = ref.read(supervisorRepositoryProvider);
      final List<Map<String, Object?>> replacements = await repo.getReplacementOutlets(routeChangeId);
      if (!mounted) return;
      if (replacements.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tidak ada outlet pengganti yang tersedia.')),
        );
        return;
      }
      final SearchablePickerOption? picked = await showSearchablePickerSheet(
        context: context,
        title: 'Pilih Outlet Pengganti (Reroute)',
        searchHint: 'Cari outlet pengganti...',
        options: replacements
            .map(
              (Map<String, Object?> o) => SearchablePickerOption(
                id: readString(o, 'id'),
                title: readString(o, 'name'),
                subtitle: readString(o, 'address'),
                trailing: readString(o, 'outletCode'),
              ),
            )
            .toList(),
      );
      if (picked != null) {
        await _runAction(
          () => repo.rerouteRouteChange(routeChangeId, picked.id, 'Dialihkan oleh Supervisor.'),
          'Rute berhasil dialihkan ke ${picked.title}.',
        );
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _revisitDialog(String routeChangeId) async {
    final DateTime tomorrow = DateTime.now().add(const Duration(days: 1));
    final String defaultDate =
        '${tomorrow.year}-${tomorrow.month.toString().padLeft(2, '0')}-${tomorrow.day.toString().padLeft(2, '0')}';
    final TextEditingController dateCtrl = TextEditingController(text: defaultDate);
    final TextEditingController timeCtrl = TextEditingController(text: '10:00');
    final TextEditingController reasonCtrl = TextEditingController(text: 'Jadwal ulang kunjungan toko.');

    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Jadwalkan Kunjungan Ulang (Revisit)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(controller: dateCtrl, decoration: const InputDecoration(labelText: 'Tanggal (YYYY-MM-DD)')),
            const SizedBox(height: 8),
            TextField(controller: timeCtrl, decoration: const InputDecoration(labelText: 'Jam (HH:mm)')),
            const SizedBox(height: 8),
            TextField(
              controller: reasonCtrl,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Alasan revisit (min. 5 karakter)'),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
          ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Jadwalkan')),
        ],
      ),
    );
    if (ok == true && reasonCtrl.text.trim().length >= 5) {
      await _runAction(
        () => ref
            .read(supervisorRepositoryProvider)
            .revisitRouteChange(routeChangeId, dateCtrl.text, timeCtrl.text, reasonCtrl.text),
        'Kunjungan ulang berhasil dijadwalkan.',
      );
    }
    dateCtrl.dispose();
    timeCtrl.dispose();
    reasonCtrl.dispose();
  }

  String _resolveOutletName(Map<String, Object?> o) {
    final String snap = readString(asJsonMap(o['customerSnapshot']), 'name');
    if (snap.isNotEmpty) return snap;
    return readString(asJsonMap(asJsonMap(o['pjpStop'])['outlet']), 'name', fallback: 'Outlet');
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingStateView();
    if (_error != null) return ErrorStateView(message: _error!, onRetry: _load);

    return DefaultTabController(
      length: 5,
      child: Column(
        children: <Widget>[
          TabBar(
            isScrollable: true,
            tabs: <Tab>[
              Tab(text: 'Order (${_orders.length})'),
              Tab(text: 'NOO (${_noos.length})'),
              Tab(text: 'Toko Tutup (${_routeChanges.length})'),
              Tab(text: 'Unlock GPS (${_unlocks.length})'),
              Tab(text: 'Off-PJP (${_offPjps.length})'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: <Widget>[
                _buildOrderList(),
                _buildNooList(),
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

  Widget _buildOrderList() {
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
          final String status = readString(o, 'status', fallback: 'PENDING_APPROVAL');
          final num total = readDoubleOrNull(o, 'totalValue') ?? readDoubleOrNull(o, 'totalAmount') ?? 0;
          final String salesName = readString(asJsonMap(o['createdByUser']), 'name');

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
                  '${_resolveOutletName(o)}${salesName.isNotEmpty ? ' • $salesName' : ''} • ${AppFormatters.rupiah(total)}',
                  style: const TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant),
                ),
                if (status == 'PENDING_APPROVAL') ...<Widget>[
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      ElevatedButton(
                        onPressed: () => _runAction(
                          () => ref.read(supervisorRepositoryProvider).approveOrder(id),
                          'Order disetujui.',
                        ),
                        child: const Text('Setujui'),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () async {
                          final String? r = await _promptReason('Tolak Order', 'Alasan penolakan order');
                          if (r != null) {
                            await _runAction(
                              () => ref.read(supervisorRepositoryProvider).rejectOrder(id, r),
                              'Order ditolak.',
                            );
                          }
                        },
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

  Widget _buildNooList() {
    if (_noos.isEmpty) return const EmptyStateView(title: 'Tidak ada pengajuan NOO');
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(14),
        itemCount: _noos.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (BuildContext ctx, int idx) {
          final Map<String, Object?> item = _noos[idx];
          final String id = readString(item, 'id');
          final String regStatus = readString(
            item,
            'registrationStatus',
            fallback: readString(item, 'status', fallback: 'SUBMITTED'),
          );
          return AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(readString(item, 'name', fallback: 'NOO'), style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    StatusBadge.fromStatus(regStatus),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${readString(item, 'channel', fallback: '-')} • ${readString(item, 'address', fallback: '-')}',
                  style: const TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant),
                ),
                if (regStatus == 'SUBMITTED') ...<Widget>[
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      ElevatedButton(
                        onPressed: () => _runAction(
                          () => ref.read(supervisorRepositoryProvider).approveNoo(id),
                          'NOO disetujui Supervisor (diteruskan ke Admin).',
                        ),
                        child: const Text('Setujui SPV'),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () async {
                          final String? r = await _promptReason('Tolak NOO', 'Alasan penolakan (min. 3 kar)');
                          if (r != null) {
                            await _runAction(
                              () => ref.read(supervisorRepositoryProvider).rejectNoo(id, r),
                              'Pengajuan NOO ditolak.',
                            );
                          }
                        },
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
          final String status = readString(item, 'status', fallback: 'PENDING_APPROVAL');
          final Map<String, Object?> outlet = asJsonMap(asJsonMap(item['pjpStop'])['outlet']);
          return AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        readString(outlet, 'name', fallback: 'Kendala Rute'),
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
                if (status == 'PENDING_APPROVAL') ...<Widget>[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      ElevatedButton(
                        onPressed: () => _runAction(
                          () => ref.read(supervisorRepositoryProvider).skipRouteChange(id),
                          'Kunjungan disetujui skip.',
                        ),
                        child: const Text('Skip'),
                      ),
                      OutlinedButton(
                        onPressed: () => _rerouteDialog(id),
                        child: const Text('Reroute'),
                      ),
                      OutlinedButton(
                        onPressed: () => _revisitDialog(id),
                        child: const Text('Revisit'),
                      ),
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
    if (_unlocks.isEmpty) return const EmptyStateView(title: 'Tidak ada permohonan unlock');
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(14),
        itemCount: _unlocks.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (BuildContext ctx, int idx) {
          final Map<String, Object?> item = _unlocks[idx];
          final String id = readString(item, 'id');
          final String status = readString(item, 'status', fallback: 'PENDING_APPROVAL');
          final Map<String, Object?> outlet = asJsonMap(item['outlet']);
          return AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(readString(outlet, 'name', fallback: 'Outlet'), style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    StatusBadge.fromStatus(status),
                  ],
                ),
                const SizedBox(height: 4),
                Text(readString(item, 'reason', fallback: '-'), style: const TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant)),
                if (status == 'PENDING_APPROVAL') ...<Widget>[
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
    if (_offPjps.isEmpty) return const EmptyStateView(title: 'Tidak ada kunjungan Off-PJP');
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
                      child: Text(readString(item, 'outletName', fallback: 'Kunjungan Off-PJP'), style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    StatusBadge.fromStatus(status),
                  ],
                ),
                const SizedBox(height: 4),
                Text(readString(item, 'reason', fallback: '-'), style: const TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant)),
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
                        onPressed: () async {
                          final String? note = await _promptReason('Tolak Off-PJP', 'Catatan penolakan');
                          if (note != null) {
                            await _runAction(
                              () => ref.read(supervisorRepositoryProvider).validateOffPjp(id, false, note: note),
                              'Kunjungan Off-PJP ditolak.',
                            );
                          }
                        },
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
