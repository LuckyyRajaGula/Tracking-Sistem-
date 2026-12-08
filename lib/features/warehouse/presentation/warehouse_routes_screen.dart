import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/json_helpers.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_search_bar.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/status_badge.dart';
import '../data/warehouse_repository.dart';

class WarehouseRoutesScreen extends ConsumerStatefulWidget {
  const WarehouseRoutesScreen({super.key});

  @override
  ConsumerState<WarehouseRoutesScreen> createState() => _WarehouseRoutesScreenState();
}

class _WarehouseRoutesScreenState extends ConsumerState<WarehouseRoutesScreen> {
  bool _loading = true;
  String? _error;
  String _query = '';
  late final TextEditingController _searchCtrl;
  List<Map<String, Object?>> _routes = const <Map<String, Object?>>[];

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
      final List<Map<String, Object?>> list =
          await ref.read(warehouseRepositoryProvider).getRoutes();
      if (mounted) {
        setState(() {
          _routes = list;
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

  Future<void> _openCreateTripDialog() async {
    final WarehouseRepository repo = ref.read(warehouseRepositoryProvider);
    List<Map<String, Object?>> vehicles = const <Map<String, Object?>>[];
    List<Map<String, Object?>> drivers = const <Map<String, Object?>>[];
    List<Map<String, Object?>> packings = const <Map<String, Object?>>[];
    try {
      final List<List<Map<String, Object?>>> loaded = await Future.wait(<Future<List<Map<String, Object?>>>>[
        repo.getVehicles(),
        repo.getDeliveryDrivers(),
        repo.getPackingLists(remainingOnly: true),
      ]);
      vehicles = loaded[0].where((Map<String, Object?> v) => readBool(v, 'isActive', fallback: true)).toList();
      drivers = loaded[1];
      packings = loaded[2];
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      return;
    }

    if (!mounted) return;
    if (vehicles.isEmpty || drivers.isEmpty || packings.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pastikan ada armada aktif, driver, dan packing list RELEASED yang belum habis.'),
        ),
      );
      return;
    }

    String vehicleId = readString(vehicles.first, 'id');
    String driverId = readString(drivers.first, 'id');
    final Set<String> selectedPackingIds = <String>{readString(packings.first, 'id')};
    final TextEditingController notesCtrl = TextEditingController();
    final TextEditingController overrideCtrl = TextEditingController();

    final DateTime nowWib = DateTime.now().toUtc().add(const Duration(hours: 7));
    final String todayKey =
        '${nowWib.year}-${nowWib.month.toString().padLeft(2, '0')}-${nowWib.day.toString().padLeft(2, '0')}';

    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext dCtx, StateSetter setDState) => AlertDialog(
          title: const Text('Susun Trip Pengiriman Baru'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                DropdownButtonFormField<String>(
                  initialValue: vehicleId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Pilih Armada'),
                  items: vehicles
                      .map(
                        (Map<String, Object?> v) => DropdownMenuItem<String>(
                          value: readString(v, 'id'),
                          child: Text(
                            '${readString(v, 'code')} • ${readString(v, 'name')} (${readInt(v, 'maxCartons')} ktn)',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (String? v) {
                    if (v != null) setDState(() => vehicleId = v);
                  },
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: driverId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Pilih Supir'),
                  items: drivers
                      .map(
                        (Map<String, Object?> d) => DropdownMenuItem<String>(
                          value: readString(d, 'id'),
                          child: Text(readString(d, 'name'), overflow: TextOverflow.ellipsis),
                        ),
                      )
                      .toList(),
                  onChanged: (String? v) {
                    if (v != null) setDState(() => driverId = v);
                  },
                ),
                const SizedBox(height: 10),
                const Text('Pilih Muatan Packing:', style: TextStyle(fontWeight: FontWeight.w700)),
                ...packings.map((Map<String, Object?> p) {
                  final String pId = readString(p, 'id');
                  final Map<String, Object?> outlet = asJsonMap(p['outlet']);
                  final int rem = readInt(p, 'remainingCartons', fallback: readInt(p, 'totalCartons'));
                  return CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: selectedPackingIds.contains(pId),
                    title: Text('${readString(p, 'code')} ($rem ktn)'),
                    subtitle: Text(readString(outlet, 'name', fallback: 'Manifest')),
                    onChanged: (bool? v) {
                      setDState(() {
                        if (v == true) {
                          selectedPackingIds.add(pId);
                        } else if (selectedPackingIds.length > 1) {
                          selectedPackingIds.remove(pId);
                        }
                      });
                    },
                  );
                }),
                const SizedBox(height: 8),
                TextField(controller: notesCtrl, decoration: const InputDecoration(labelText: 'Catatan Perjalanan')),
                const SizedBox(height: 8),
                TextField(
                  controller: overrideCtrl,
                  decoration: const InputDecoration(labelText: 'Alasan Override Kapasitas (jika perlu)'),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
            ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Buat Trip')),
          ],
        ),
      ),
    );

    if (ok == true) {
      try {
        int seq = 1;
        final List<Map<String, Object?>> stops = <Map<String, Object?>>[];
        for (final Map<String, Object?> p in packings) {
          final String pId = readString(p, 'id');
          if (!selectedPackingIds.contains(pId)) continue;
          final int cartons = readInt(p, 'remainingCartons', fallback: readInt(p, 'totalCartons'));
          final List<Map<String, Object?>> pItems = asJsonList(p['items']);
          final List<Map<String, Object?>> pInvoices = asJsonList(p['invoices']);
          stops.add(<String, Object?>{
            'packingListId': pId,
            'outletId': readString(p, 'outletId'),
            'sequence': seq++,
            'allocatedCartons': cartons > 0 ? cartons : 1,
            'allocatedItems': pItems
                .map(
                  (Map<String, Object?> i) => <String, Object?>{
                    'lineId': readString(i, 'lineId', fallback: readString(i, 'id')),
                    'quantity': readInt(i, 'quantity', fallback: 1),
                  },
                )
                .toList(),
            'allocatedInvoices': pInvoices
                .map(
                  (Map<String, Object?> inv) => <String, Object?>{
                    'invoiceId': readString(inv, 'id'),
                    'cartons': readInt(inv, 'totalCartons', fallback: cartons),
                  },
                )
                .toList(),
          });
        }

        await repo.createRoute(<String, Object?>{
          'date': todayKey,
          'vehicleId': vehicleId,
          'driverId': driverId,
          if (notesCtrl.text.trim().isNotEmpty) 'notes': notesCtrl.text.trim(),
          if (overrideCtrl.text.trim().isNotEmpty) 'capacityOverrideReason': overrideCtrl.text.trim(),
          'stops': stops,
        });
        await _load();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    notesCtrl.dispose();
    overrideCtrl.dispose();
  }

  String? _nextPrepStage(Map<String, Object?> route) {
    final Map<String, Object?> prep = asJsonMap(route['preparation']);
    for (final String stage in const <String>['PICK', 'CHECK', 'LOAD']) {
      if (prep[stage] == null) return stage;
    }
    return null;
  }

  Future<void> _completePrepStage(Map<String, Object?> route, String stage) async {
    final List<Map<String, Object?>> stops = asJsonList(route['stops']);
    final Map<String, int> quantities = <String, int>{};
    for (final Map<String, Object?> s in stops) {
      final String stopId = readString(s, 'id');
      for (final Map<String, Object?> line in asJsonList(s['allocatedItems'])) {
        final String lineId = readString(line, 'lineId');
        if (lineId.isNotEmpty) {
          quantities['$stopId:$lineId'] = readInt(line, 'quantity', fallback: 1);
        }
      }
    }

    try {
      await ref.read(warehouseRepositoryProvider).runRouteAction(
        readString(route, 'id'),
        <String, Object?>{
          'action': stage,
          'stage': stage,
          'confirmedAsPlanned': true,
          'cartons': readInt(route, 'totalCartons', fallback: 1),
          'quantities': quantities,
          'note': 'Tahap $stage selesai oleh Kepala Gudang.',
        },
      );
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Tahap persiapan $stage tercatat.')),
        );
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _closeTripDialog(Map<String, Object?> route) async {
    final Map<String, Object?> vehicle = asJsonMap(route['vehicle']);
    final TextEditingController odoCtrl = TextEditingController(
      text: '${readInt(route, 'odometerEnd', fallback: readInt(vehicle, 'totalKm'))}',
    );
    final TextEditingController noteCtrl = TextEditingController(text: 'Dokumen faktur & POD lengkap.');
    bool docsReturned = true;

    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext dCtx, StateSetter setDState) => AlertDialog(
          title: Text('Tutup Trip ${readString(route, 'code')}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(
                controller: odoCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Odometer Akhir (km)'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(labelText: 'Catatan Penutupan'),
              ),
              SwitchListTile(
                dense: true,
                title: const Text('Dokumen Faktur & POD Kembali'),
                value: docsReturned,
                onChanged: (bool v) => setDState(() => docsReturned = v),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
            ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Tutup Trip')),
          ],
        ),
      ),
    );
    if (ok == true) {
      try {
        await ref.read(warehouseRepositoryProvider).runRouteAction(
          readString(route, 'id'),
          <String, Object?>{
            'action': 'CLOSE',
            'odometer': int.tryParse(odoCtrl.text.trim()) ?? 0,
            'documentsReturned': docsReturned,
            'note': noteCtrl.text.trim(),
          },
        );
        await _load();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    odoCtrl.dispose();
    noteCtrl.dispose();
  }

  Future<void> _receiveReturnDialog(Map<String, Object?> stop) async {
    final int rejCartons = readInt(stop, 'rejectedCartons', fallback: 1);
    final TextEditingController recCtrl = TextEditingController(text: '$rejCartons');
    final TextEditingController reuseCtrl = TextEditingController(text: '$rejCartons');
    final TextEditingController noteCtrl = TextEditingController(text: 'Barang retur diterima gudang.');
    final List<Map<String, Object?>> rejectedItems = asJsonList(stop['rejectedItems']);

    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Terima Barang Retur di Gudang'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(
              controller: recCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Karton Diterima Kembali'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: reuseCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Karton Layak Jual Ulang'),
            ),
            const SizedBox(height: 8),
            TextField(controller: noteCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Catatan Gudang')),
          ],
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
          ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Terima Retur')),
        ],
      ),
    );
    if (ok == true) {
      try {
        final int rec = int.tryParse(recCtrl.text.trim()) ?? rejCartons;
        final int reuse = int.tryParse(reuseCtrl.text.trim()) ?? 0;
        await ref.read(warehouseRepositoryProvider).receiveStopReturn(
          readString(stop, 'id'),
          <String, Object?>{
            'receivedCartons': rec,
            'reusableCartons': reuse,
            'note': noteCtrl.text.trim(),
            'items': rejectedItems
                .map(
                  (Map<String, Object?> i) => <String, Object?>{
                    'lineId': readString(i, 'lineId'),
                    'received': readInt(i, 'quantity', fallback: 1),
                    'reusable': reuse > 0 ? readInt(i, 'quantity', fallback: 1) : 0,
                  },
                )
                .toList(),
          },
        );
        await _load();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    recCtrl.dispose();
    reuseCtrl.dispose();
    noteCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingStateView();
    if (_error != null) return ErrorStateView(message: _error!, onRetry: _load);

    final List<Map<String, Object?>> filtered = _routes.where((Map<String, Object?> r) {
      final Map<String, Object?> vehicle = asJsonMap(r['vehicle']);
      final Map<String, Object?> driver = asJsonMap(r['driver']);
      return matchesSearchQuery(_query, <String>[
        readString(r, 'code'),
        readString(r, 'status'),
        readString(vehicle, 'code'),
        readString(vehicle, 'name'),
        readString(driver, 'name'),
      ]);
    }).toList();

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
          child: Column(
            children: <Widget>[
              SectionHeader(
                title: 'Perjalanan Pengiriman (${_routes.length})',
                subtitle: 'Susun trip, verifikasi PICK/CHECK/LOAD, & tutup perjalanan.',
                trailing: AppButton(
                  label: 'Buat Trip',
                  icon: Icons.add_road,
                  onPressed: _openCreateTripDialog,
                ),
              ),
              const SizedBox(height: 8),
              AppSearchBar(
                controller: _searchCtrl,
                hintText: 'Cari kode trip, supir, atau armada...',
                onChanged: (String v) => setState(() => _query = v),
              ),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? const EmptyStateView(title: 'Belum ada rute pengiriman')
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (BuildContext ctx, int idx) {
                      final Map<String, Object?> r = filtered[idx];
                      final String routeId = readString(r, 'id');
                      final String status = readString(r, 'status', fallback: 'READY');
                      final Map<String, Object?> vehicle = asJsonMap(r['vehicle']);
                      final Map<String, Object?> driver = asJsonMap(r['driver']);
                      final List<Map<String, Object?>> stops = asJsonList(r['stops']);
                      final String? nextStage = status == 'DRAFT' ? _nextPrepStage(r) : null;
                      final bool onHold = readBool(r, 'onHold');
                      final bool canClose =
                          r['returnedAt'] != null && r['closedAt'] == null;

                      return AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(readString(r, 'code', fallback: routeId), style: const TextStyle(fontWeight: FontWeight.w700)),
                                ),
                                StatusBadge.fromStatus(onHold ? 'ON_HOLD' : status),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Supir: ${readString(driver, 'name', fallback: '-')} • Armada: ${readString(vehicle, 'code', fallback: readString(vehicle, 'name', fallback: '-'))}',
                              style: const TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: <Widget>[
                                if (nextStage != null)
                                  ElevatedButton(
                                    onPressed: () => _completePrepStage(r, nextStage),
                                    child: Text('Selesaikan Tahap $nextStage'),
                                  ),
                                if (status == 'DRAFT')
                                  OutlinedButton(
                                    onPressed: () async {
                                      try {
                                        await ref.read(warehouseRepositoryProvider).deleteRoute(routeId);
                                        await _load();
                                      } catch (e) {
                                        if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(e.toString())));
                                      }
                                    },
                                    child: const Text('Hapus Draft'),
                                  ),
                                if (status == 'READY' || status == 'IN_TRANSIT')
                                  OutlinedButton(
                                    onPressed: () async {
                                      try {
                                        await ref.read(warehouseRepositoryProvider).runRouteAction(
                                          routeId,
                                          <String, Object?>{'action': onHold ? 'RESUME' : 'HOLD'},
                                        );
                                        await _load();
                                      } catch (e) {
                                        if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(e.toString())));
                                      }
                                    },
                                    child: Text(onHold ? 'Lanjutkan Trip' : 'Tahan (Hold)'),
                                  ),
                                if (canClose)
                                  ElevatedButton(
                                    onPressed: () => _closeTripDialog(r),
                                    child: const Text('Tutup Trip (Close)'),
                                  ),
                              ],
                            ),
                            for (final Map<String, Object?> s in stops)
                              if ((readString(s, 'status') == 'PARTIAL_REJECT' || readString(s, 'status') == 'REJECTED') &&
                                  s['returnReceivedAt'] == null) ...<Widget>[
                                const SizedBox(height: 8),
                                OutlinedButton.icon(
                                  onPressed: () => _receiveReturnDialog(s),
                                  icon: const Icon(Icons.assignment_return_outlined, size: 16),
                                  label: Text(
                                    'Terima Retur: ${readString(asJsonMap(s['outlet']), 'name', fallback: 'Stop')}',
                                  ),
                                ),
                              ],
                          ],
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}
