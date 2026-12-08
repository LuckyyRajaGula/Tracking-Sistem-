import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/json_helpers.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_search_bar.dart';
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
  String _query = '';
  late final TextEditingController _searchCtrl;
  List<Map<String, Object?>> _orders = const <Map<String, Object?>>[];
  List<Map<String, Object?>> _noos = const <Map<String, Object?>>[];
  List<Map<String, Object?>> _unlocks = const <Map<String, Object?>>[];
  List<Map<String, Object?>> _clusters = const <Map<String, Object?>>[];

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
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
        repo.getUnlockRequests(),
        repo.getClusters(),
      ]);
      if (mounted) {
        setState(() {
          _orders = res[0];
          _noos = res[1];
          _unlocks = res[2];
          _clusters = res[3];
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

  Future<String?> _promptReason(String title, String label, {int minLength = 3}) async {
    final TextEditingController ctrl = TextEditingController();
    final String? res = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(title),
        content: TextField(controller: ctrl, maxLines: 3, decoration: InputDecoration(labelText: label)),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Batal')),
          ElevatedButton(
            onPressed: () {
              if (ctrl.text.trim().length < minLength) {
                ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text('Isi minimal $minLength karakter.')));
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

  Future<void> _finalizeNooDialog(Map<String, Object?> noo) async {
    final TextEditingController codeCtrl = TextEditingController(
      text: readString(noo, 'customerCode'),
    );
    final TextEditingController noteCtrl = TextEditingController(text: 'Aktivasi pelanggan baru.');
    String? clusterId = readString(noo, 'clusterId').isNotEmpty
        ? readString(noo, 'clusterId')
        : (_clusters.isNotEmpty ? readString(_clusters.first, 'id') : null);

    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext dCtx, StateSetter setDState) => AlertDialog(
          title: const Text('Finalisasi & Aktifkan NOO'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(
                controller: codeCtrl,
                decoration: const InputDecoration(labelText: 'Kode Pelanggan (Opsional)'),
              ),
              const SizedBox(height: 8),
              if (_clusters.isNotEmpty)
                DropdownButtonFormField<String>(
                  initialValue: _clusters.any((Map<String, Object?> c) => readString(c, 'id') == clusterId)
                      ? clusterId
                      : readString(_clusters.first, 'id'),
                  decoration: const InputDecoration(labelText: 'Cluster Penugasan'),
                  items: _clusters
                      .map(
                        (Map<String, Object?> c) => DropdownMenuItem<String>(
                          value: readString(c, 'id'),
                          child: Text(readString(c, 'name'), overflow: TextOverflow.ellipsis),
                        ),
                      )
                      .toList(),
                  onChanged: (String? v) {
                    if (v != null) setDState(() => clusterId = v);
                  },
                ),
              const SizedBox(height: 8),
              TextField(controller: noteCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Catatan Admin')),
            ],
          ),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
            ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Aktifkan Outlet')),
          ],
        ),
      ),
    );
    if (ok == true) {
      await _runAction(
        () => ref.read(adminRepositoryProvider).finalizeNoo(
              readString(noo, 'id'),
              customerCode: codeCtrl.text,
              clusterId: clusterId,
              note: noteCtrl.text,
            ),
        'NOO difinalisasi menjadi Outlet aktif.',
      );
    }
    codeCtrl.dispose();
    noteCtrl.dispose();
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
      length: 3,
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
            child: AppSearchBar(
              controller: _searchCtrl,
              hintText: 'Cari kode order, outlet, atau nama NOO...',
              onChanged: (String v) => setState(() => _query = v),
            ),
          ),
          TabBar(
            tabs: <Tab>[
              Tab(text: 'Order (${_orders.length})'),
              Tab(text: 'NOO (${_noos.length})'),
              Tab(text: 'Unlock (${_unlocks.length})'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: <Widget>[
                _buildOrderTab(),
                _buildNooTab(),
                _buildUnlockTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderTab() {
    final List<Map<String, Object?>> filtered = _orders.where((Map<String, Object?> o) {
      return matchesSearchQuery(_query, <String>[
        readString(o, 'code'),
        _resolveOutletName(o),
        readString(o, 'status'),
      ]);
    }).toList();
    if (filtered.isEmpty) return const EmptyStateView(title: 'Tidak ada antrean order');
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(14),
        itemCount: filtered.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (BuildContext ctx, int idx) {
          final Map<String, Object?> o = filtered[idx];
          final String id = readString(o, 'id');
          final String status = readString(o, 'status', fallback: 'PENDING_APPROVAL');
          final num total = readDoubleOrNull(o, 'totalValue') ?? readDoubleOrNull(o, 'totalAmount') ?? 0;
          return AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(readString(o, 'code', fallback: id), style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    StatusBadge.fromStatus(status),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${_resolveOutletName(o)} • ${AppFormatters.rupiah(total)}',
                  style: const TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant),
                ),
                if (status == 'PENDING_APPROVAL') ...<Widget>[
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
                        onPressed: () async {
                          final String? r = await _promptReason('Tolak Order', 'Alasan penolakan order');
                          if (r != null) {
                            await _runAction(
                              () => ref.read(adminRepositoryProvider).rejectOrder(id, r),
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

  Widget _buildNooTab() {
    final List<Map<String, Object?>> filtered = _noos.where((Map<String, Object?> item) {
      return matchesSearchQuery(_query, <String>[
        readString(item, 'name'),
        readString(item, 'registrationCode'),
        readString(item, 'address'),
        readString(item, 'registrationStatus'),
      ]);
    }).toList();
    if (filtered.isEmpty) return const EmptyStateView(title: 'Tidak ada antrean NOO');
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(14),
        itemCount: filtered.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (BuildContext ctx, int idx) {
          final Map<String, Object?> item = filtered[idx];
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
                Text(readString(item, 'address', fallback: '-'), style: const TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant)),
                if (regStatus == 'SUBMITTED' || regStatus == 'SPV_APPROVED') ...<Widget>[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      if (regStatus == 'SUBMITTED')
                        OutlinedButton(
                          onPressed: () => _runAction(
                            () => ref.read(adminRepositoryProvider).approveNoo(id),
                            'NOO disetujui SPV/Admin.',
                          ),
                          child: const Text('Setujui Tahap SPV'),
                        ),
                      if (regStatus == 'SPV_APPROVED')
                        ElevatedButton(
                          onPressed: () => _finalizeNooDialog(item),
                          child: const Text('Finalisasi & Aktifkan'),
                        ),
                      OutlinedButton(
                        onPressed: () async {
                          final String? r = await _promptReason('Tolak NOO', 'Alasan penolakan (min. 3 kar)');
                          if (r != null) {
                            await _runAction(
                              () => ref.read(adminRepositoryProvider).rejectNoo(id, r),
                              'NOO ditolak.',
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

  Widget _buildUnlockTab() {
    final List<Map<String, Object?>> filtered = _unlocks.where((Map<String, Object?> item) {
      final Map<String, Object?> outlet = asJsonMap(item['outlet']);
      return matchesSearchQuery(_query, <String>[
        readString(outlet, 'name'),
        readString(item, 'reason'),
        readString(item, 'status'),
      ]);
    }).toList();
    if (filtered.isEmpty) return const EmptyStateView(title: 'Tidak ada permohonan unlock');
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(14),
        itemCount: filtered.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (BuildContext ctx, int idx) {
          final Map<String, Object?> item = filtered[idx];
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
                          () => ref.read(adminRepositoryProvider).handleUnlockRequest(id, true),
                          'Permohonan unlock disetujui.',
                        ),
                        child: const Text('Setujui'),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () => _runAction(
                          () => ref.read(adminRepositoryProvider).handleUnlockRequest(id, false),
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
}
