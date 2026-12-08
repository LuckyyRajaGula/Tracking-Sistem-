import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/json_helpers.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_search_bar.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/status_badge.dart';
import '../data/admin_repository.dart';

class AdminPackingScreen extends ConsumerStatefulWidget {
  const AdminPackingScreen({super.key});

  @override
  ConsumerState<AdminPackingScreen> createState() => _AdminPackingScreenState();
}

class _AdminPackingScreenState extends ConsumerState<AdminPackingScreen> {
  bool _loading = true;
  String? _error;
  String _query = '';
  late final TextEditingController _searchCtrl;
  List<Map<String, Object?>> _packings = const <Map<String, Object?>>[];
  List<Map<String, Object?>> _routes = const <Map<String, Object?>>[];
  List<Map<String, Object?>> _issues = const <Map<String, Object?>>[];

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
      final List<Object> res = await Future.wait(<Future<Object>>[
        repo.getPackingLists(),
        repo.getDeliveryOperations(),
        repo.getDeliveryIssues(),
      ]);
      final Map<String, Object?> ops = res[1] as Map<String, Object?>;
      if (mounted) {
        setState(() {
          _packings = res[0] as List<Map<String, Object?>>;
          _routes = asJsonList(ops['routes']);
          _issues = res[2] as List<Map<String, Object?>>;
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

  Future<void> _openCreatePackingDialog() async {
    final AdminRepository repo = ref.read(adminRepositoryProvider);
    List<Map<String, Object?>> candidates = const <Map<String, Object?>>[];
    try {
      candidates = await repo.getPackingCandidates();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      return;
    }
    if (!mounted) return;
    if (candidates.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak ada order APPROVED yang siap dibuatkan packing list.')),
      );
      return;
    }

    String selectedOrderId = readString(candidates.first, 'id');
    final TextEditingController cartonsCtrl = TextEditingController(text: '4');
    final TextEditingController notesCtrl = TextEditingController();
    bool releaseImmediately = true;

    final List<SearchablePickerOption> orderOptions = candidates.map((Map<String, Object?> o) {
      final Map<String, Object?> snap = asJsonMap(o['customerSnapshot']);
      final String outletName = readString(snap, 'name', fallback: 'Outlet');
      final num val = readDoubleOrNull(o, 'totalValue') ?? 0;
      return SearchablePickerOption(
        id: readString(o, 'id'),
        title: '${readString(o, 'code')} • $outletName',
        subtitle: AppFormatters.rupiah(val),
      );
    }).toList();

    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext dCtx, StateSetter setDState) => AlertDialog(
          title: const Text('Buat Packing List dari Order'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                InkWell(
                  onTap: () async {
                    final SearchablePickerOption? picked = await showSearchablePickerSheet(
                      context: dCtx,
                      title: 'Pilih Order Approved',
                      searchHint: 'Cari kode order atau outlet...',
                      options: orderOptions,
                      selectedId: selectedOrderId,
                    );
                    if (picked != null) setDState(() => selectedOrderId = picked.id);
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(labelText: 'Order Disetujui', suffixIcon: Icon(Icons.search)),
                    child: Text(
                      orderOptions.firstWhere((SearchablePickerOption o) => o.id == selectedOrderId).title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: cartonsCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Jumlah Karton'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: notesCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Catatan Gudang (Opsional)'),
                ),
                SwitchListTile(
                  dense: true,
                  title: const Text('Langsung Rilis ke Gudang'),
                  value: releaseImmediately,
                  onChanged: (bool v) => setDState(() => releaseImmediately = v),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
            ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Simpan')),
          ],
        ),
      ),
    );

    if (ok == true) {
      try {
        final Map<String, Object?> ord = candidates.firstWhere(
          (Map<String, Object?> c) => readString(c, 'id') == selectedOrderId,
        );
        final int cartons = int.tryParse(cartonsCtrl.text.trim()) ?? 1;
        final List<Map<String, Object?>> ordItems = asJsonList(ord['items']);
        final Map<String, Object?> snap = asJsonMap(ord['customerSnapshot']);
        final Map<String, Object?> stop = asJsonMap(ord['pjpStop']);
        final String outletId = readString(ord, 'outletId', fallback: readString(stop, 'outletId', fallback: readString(snap, 'outletId')));
        final List<Map<String, Object?>> packingItems = ordItems
            .map(
              (Map<String, Object?> i) => <String, Object?>{
                'lineId': readString(i, 'id'),
                'sourceOrderItemId': readString(i, 'id'),
                'productId': readString(i, 'productId'),
                'sku': readString(i, 'productSku'),
                'name': readString(i, 'productName'),
                'unit': readString(i, 'unit', fallback: 'pak'),
                'quantity': readInt(i, 'quantity', fallback: 1),
              },
            )
            .toList();
        final List<Map<String, Object?>> invItems = ordItems
            .map(
              (Map<String, Object?> i) => <String, Object?>{
                'lineId': readString(i, 'id'),
                'quantity': readInt(i, 'quantity', fallback: 1),
                'unitPrice': readDoubleOrNull(i, 'unitPrice') ?? 0,
              },
            )
            .toList();

        await repo.createPackingList(<String, Object?>{
          'outletId': outletId,
          'sourceOrderId': selectedOrderId,
          'sourceOrderIds': <String>[selectedOrderId],
          'totalCartons': cartons > 0 ? cartons : 1,
          'totalWeight': (cartons > 0 ? cartons : 1) * 5,
          'notes': notesCtrl.text.trim(),
          'overrideReason': '-',
          'releaseAfterSave': releaseImmediately,
          'items': packingItems,
          'invoices': <Map<String, Object?>>[
            <String, Object?>{
              'sourceOrderIds': <String>[selectedOrderId],
              'totalCartons': cartons > 0 ? cartons : 1,
              'totalAmount': readDoubleOrNull(ord, 'totalValue') ?? 0,
              'items': invItems,
            },
          ],
        });
        await _load();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    cartonsCtrl.dispose();
    notesCtrl.dispose();
  }

  Future<void> _resolveIssue(Map<String, Object?> issue) async {
    final TextEditingController ctrl = TextEditingController();
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Selesaikan Kendala Pengiriman'),
        content: TextField(controller: ctrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Keputusan / Resolusi')),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
          ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Selesaikan')),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      try {
        await ref.read(adminRepositoryProvider).resolveDeliveryIssue(readString(issue, 'id'), ctrl.text);
        await _load();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    ctrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingStateView(message: 'Memuat data packing & pengiriman...');
    if (_error != null) return ErrorStateView(message: _error!, onRetry: _load);

    final List<Map<String, Object?>> filteredPackings = _packings.where((Map<String, Object?> p) {
      final Map<String, Object?> outlet = asJsonMap(p['outlet']);
      return matchesSearchQuery(_query, <String>[
        readString(p, 'code'),
        readString(outlet, 'name'),
        readString(p, 'status'),
      ]);
    }).toList();

    return DefaultTabController(
      length: 3,
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
            child: Column(
              children: <Widget>[
                SectionHeader(
                  title: 'Packing & Monitor Kirim',
                  trailing: AppButton(
                    label: 'Buat Packing',
                    icon: Icons.add_box_outlined,
                    onPressed: _openCreatePackingDialog,
                  ),
                ),
                const SizedBox(height: 8),
                AppSearchBar(
                  controller: _searchCtrl,
                  hintText: 'Cari kode packing atau nama outlet...',
                  onChanged: (String v) => setState(() => _query = v),
                ),
              ],
            ),
          ),
          TabBar(
            tabs: <Tab>[
              Tab(text: 'Packing (${filteredPackings.length})'),
              Tab(text: 'Trip (${_routes.length})'),
              Tab(text: 'Kendala (${_issues.length})'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: <Widget>[
                RefreshIndicator(
                  onRefresh: _load,
                  child: filteredPackings.isEmpty
                      ? const EmptyStateView(title: 'Belum ada packing list')
                      : ListView.separated(
                          padding: const EdgeInsets.all(14),
                          itemCount: filteredPackings.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (BuildContext ctx, int idx) {
                            final Map<String, Object?> item = filteredPackings[idx];
                            final String id = readString(item, 'id');
                            final String status = readString(item, 'status', fallback: 'DRAFT');
                            final Map<String, Object?> outlet = asJsonMap(item['outlet']);
                            return AppCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Row(
                                    children: <Widget>[
                                      Expanded(
                                        child: Text(readString(item, 'code', fallback: id), style: const TextStyle(fontWeight: FontWeight.w700)),
                                      ),
                                      StatusBadge.fromStatus(status),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${readString(outlet, 'name', fallback: 'Manifest')} • ${readInt(item, 'totalCartons')} karton',
                                    style: const TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant),
                                  ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 8,
                                    children: <Widget>[
                                      if (status == 'DRAFT') ...<Widget>[
                                        ElevatedButton(
                                          onPressed: () async {
                                            await ref.read(adminRepositoryProvider).changePackingStatus(id, 'RELEASE');
                                            await _load();
                                          },
                                          child: const Text('Rilis ke Gudang'),
                                        ),
                                        OutlinedButton(
                                          onPressed: () async {
                                            await ref.read(adminRepositoryProvider).deletePackingList(id);
                                            await _load();
                                          },
                                          child: const Text('Hapus'),
                                        ),
                                      ] else if (status == 'RELEASED')
                                        OutlinedButton(
                                          onPressed: () async {
                                            try {
                                              await ref.read(adminRepositoryProvider).changePackingStatus(id, 'RECALL');
                                              await _load();
                                            } catch (e) {
                                              if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(e.toString())));
                                            }
                                          },
                                          child: const Text('Tarik Kembali (Recall)'),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
                RefreshIndicator(
                  onRefresh: _load,
                  child: _routes.isEmpty
                      ? const EmptyStateView(title: 'Belum ada trip pengiriman')
                      : ListView.separated(
                          padding: const EdgeInsets.all(14),
                          itemCount: _routes.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (BuildContext ctx, int idx) {
                            final Map<String, Object?> r = _routes[idx];
                            final Map<String, Object?> vehicle = asJsonMap(r['vehicle']);
                            final Map<String, Object?> driver = asJsonMap(r['driver']);
                            return AppCard(
                              child: Row(
                                children: <Widget>[
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(readString(r, 'code'), style: const TextStyle(fontWeight: FontWeight.w700)),
                                        Text(
                                          '${readString(driver, 'name', fallback: '-')} • ${readString(vehicle, 'code', fallback: '-')}',
                                          style: const TextStyle(fontSize: 12, color: AppTheme.onSurfaceVariant),
                                        ),
                                      ],
                                    ),
                                  ),
                                  StatusBadge.fromStatus(readString(r, 'status', fallback: 'READY')),
                                ],
                              ),
                            );
                          },
                        ),
                ),
                RefreshIndicator(
                  onRefresh: _load,
                  child: _issues.isEmpty
                      ? const EmptyStateView(title: 'Tidak ada kendala pengiriman')
                      : ListView.separated(
                          padding: const EdgeInsets.all(14),
                          itemCount: _issues.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (BuildContext ctx, int idx) {
                            final Map<String, Object?> issue = _issues[idx];
                            final String status = readString(issue, 'status', fallback: 'OPEN');
                            return AppCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Row(
                                    children: <Widget>[
                                      Expanded(
                                        child: Text(readString(issue, 'title'), style: const TextStyle(fontWeight: FontWeight.w700)),
                                      ),
                                      StatusBadge.fromStatus(status),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(readString(issue, 'reason', fallback: '-'), style: const TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant)),
                                  if (status == 'OPEN') ...<Widget>[
                                    const SizedBox(height: 8),
                                    ElevatedButton(
                                      onPressed: () => _resolveIssue(issue),
                                      child: const Text('Selesaikan Kendala'),
                                    ),
                                  ],
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
