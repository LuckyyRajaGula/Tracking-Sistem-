import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/security/input_validators.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/json_helpers.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_search_bar.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/status_badge.dart';
import '../data/sales_repository.dart';

class _OrderCartLine {
  _OrderCartLine({required this.product, required this.quantity});

  final Map<String, Object?> product;
  int quantity;

  String get productId => readString(product, 'id');
  String get name => readString(product, 'name', fallback: 'Produk');
  String get sku => readString(product, 'sku');
  double get unitPrice => readDoubleOrNull(product, 'price') ?? 0;
  double get subtotal => unitPrice * quantity;

  Map<String, Object?> toApiItem() {
    final String unit = readString(product, 'unit');
    final String baseUnit = readString(product, 'baseUnit');
    final int? unitsPerUnit = product['unitsPerUnit'] is num ? (product['unitsPerUnit'] as num).toInt() : null;
    return <String, Object?>{
      'productId': productId,
      'quantity': quantity,
      if (unit.isNotEmpty) 'unit': unit,
      if (baseUnit.isNotEmpty) 'baseUnit': baseUnit,
      'unitsPerUnit': ?unitsPerUnit,
      if (unitPrice > 0) 'unitPrice': unitPrice,
    };
  }
}

Future<bool> showCreateSalesOrderDialog({
  required BuildContext context,
  required WidgetRef ref,
  String? initialPjpStopId,
}) async {
  final SalesRepository repo = ref.read(salesRepositoryProvider);
  final List<Object> loaded = await Future.wait(<Future<Object>>[
    repo.getTodayPjp(),
    repo.getOutlets(),
    repo.getProducts(),
  ]);
  final Map<String, Object?> pjp = loaded[0] as Map<String, Object?>;
  final List<Map<String, Object?>> pjpStops = asJsonList(pjp['stops']);
  final List<Map<String, Object?>> outlets = loaded[1] as List<Map<String, Object?>>;
  final List<Map<String, Object?>> products = loaded[2] as List<Map<String, Object?>>;

  if (!context.mounted) return false;
  if (products.isEmpty || (pjpStops.isEmpty && outlets.isEmpty)) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Data outlet atau produk belum tersedia.')),
    );
    return false;
  }

  bool usePjpStop = pjpStops.isNotEmpty;
  String? selectedStopId = initialPjpStopId != null && pjpStops.any((Map<String, Object?> s) => readString(s, 'id') == initialPjpStopId)
      ? initialPjpStopId
      : (pjpStops.isNotEmpty ? readString(pjpStops.first, 'id') : null);
  String? selectedOutletId = outlets.isNotEmpty ? readString(outlets.first, 'id') : null;
  String paymentType = 'CASH';
  final TextEditingController reasonCtrl = TextEditingController();
  final TextEditingController qtyCtrl = TextEditingController(text: '1');
  final List<_OrderCartLine> cart = <_OrderCartLine>[
    _OrderCartLine(product: products.first, quantity: 1),
  ];

  final List<SearchablePickerOption> stopOptions = pjpStops.map((Map<String, Object?> s) {
    final Map<String, Object?> outlet = asJsonMap(s['outlet']);
    final String name = readString(outlet, 'name', fallback: 'Outlet PJP');
    final String code = readString(outlet, 'outletCode');
    final String addr = readString(outlet, 'address');
    return SearchablePickerOption(
      id: readString(s, 'id'),
      title: '${readInt(s, 'sequence', fallback: 1)}. $name',
      subtitle: addr,
      trailing: code.isNotEmpty ? code : null,
      searchText: '$name $code $addr',
    );
  }).toList();

  final List<SearchablePickerOption> outletOptions = outlets.map((Map<String, Object?> o) {
    final String name = readString(o, 'name');
    final String code = readString(o, 'outletCode');
    final String addr = readString(o, 'address');
    return SearchablePickerOption(
      id: readString(o, 'id'),
      title: name,
      subtitle: addr,
      trailing: code.isNotEmpty ? code : null,
      searchText: '$name $code $addr',
    );
  }).toList();

  final List<SearchablePickerOption> productOptions = products.map((Map<String, Object?> p) {
    final String name = readString(p, 'name');
    final String sku = readString(p, 'sku');
    final String code = readString(p, 'code');
    final double price = readDoubleOrNull(p, 'price') ?? 0;
    return SearchablePickerOption(
      id: readString(p, 'id'),
      title: name,
      subtitle: sku,
      trailing: AppFormatters.rupiah(price),
      searchText: '$name $sku $code',
    );
  }).toList();

  String findTitle(List<SearchablePickerOption> opts, String? id) {
    if (id == null) return '-';
    for (final SearchablePickerOption o in opts) {
      if (o.id == id) return o.title;
    }
    return '-';
  }

  final bool? submitted = await showDialog<bool>(
    context: context,
    builder: (BuildContext ctx) => StatefulBuilder(
      builder: (BuildContext dCtx, StateSetter setDState) {
        final double grandTotal = cart.fold<double>(0, (double s, _OrderCartLine l) => s + l.subtotal);
        return AlertDialog(
          title: const Text('Buat Pesanan Penjualan'),
          content: SizedBox(
            width: 360,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (pjpStops.isNotEmpty && outlets.isNotEmpty) ...<Widget>[
                    SegmentedButton<bool>(
                      segments: const <ButtonSegment<bool>>[
                        ButtonSegment<bool>(value: true, label: Text('Rute PJP')),
                        ButtonSegment<bool>(value: false, label: Text('Luar PJP')),
                      ],
                      selected: <bool>{usePjpStop},
                      onSelectionChanged: (Set<bool> v) {
                        setDState(() => usePjpStop = v.first);
                      },
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (usePjpStop)
                    InkWell(
                      onTap: () async {
                        final SearchablePickerOption? picked = await showSearchablePickerSheet(
                          context: dCtx,
                          title: 'Pilih Stop PJP Hari Ini',
                          searchHint: 'Cari outlet pada PJP...',
                          options: stopOptions,
                          selectedId: selectedStopId,
                        );
                        if (picked != null) setDState(() => selectedStopId = picked.id);
                      },
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Stop Kunjungan PJP',
                          suffixIcon: Icon(Icons.search),
                        ),
                        child: Text(findTitle(stopOptions, selectedStopId), maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    )
                  else ...<Widget>[
                    InkWell(
                      onTap: () async {
                        final SearchablePickerOption? picked = await showSearchablePickerSheet(
                          context: dCtx,
                          title: 'Pilih Outlet (Luar PJP)',
                          searchHint: 'Cari nama outlet, kode, atau alamat...',
                          options: outletOptions,
                          selectedId: selectedOutletId,
                        );
                        if (picked != null) setDState(() => selectedOutletId = picked.id);
                      },
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Outlet di Luar PJP',
                          suffixIcon: Icon(Icons.search),
                        ),
                        child: Text(findTitle(outletOptions, selectedOutletId), maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: reasonCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Alasan Order di Luar PJP (min. 5 karakter)',
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: paymentType,
                    decoration: const InputDecoration(labelText: 'Metode Pembayaran'),
                    items: const <DropdownMenuItem<String>>[
                      DropdownMenuItem<String>(value: 'CASH', child: Text('CASH')),
                      DropdownMenuItem<String>(value: 'TOP', child: Text('TOP (Kredit)')),
                      DropdownMenuItem<String>(value: 'TRANSFER', child: Text('TRANSFER')),
                    ],
                    onChanged: (String? v) {
                      if (v != null) setDState(() => paymentType = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      const Expanded(
                        child: Text('Daftar Item Order', style: TextStyle(fontWeight: FontWeight.w700)),
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          final SearchablePickerOption? picked = await showSearchablePickerSheet(
                            context: dCtx,
                            title: 'Tambah Produk',
                            searchHint: 'Cari nama produk atau SKU...',
                            options: productOptions,
                          );
                          if (picked == null) return;
                          final Map<String, Object?> prod = products.firstWhere(
                            (Map<String, Object?> p) => readString(p, 'id') == picked.id,
                          );
                          setDState(() {
                            final int existingIdx = cart.indexWhere((_OrderCartLine l) => l.productId == picked.id);
                            if (existingIdx >= 0) {
                              cart[existingIdx].quantity += 1;
                            } else {
                              cart.add(_OrderCartLine(product: prod, quantity: 1));
                            }
                          });
                        },
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('Tambah Produk'),
                      ),
                    ],
                  ),
                  ...cart.asMap().entries.map((MapEntry<int, _OrderCartLine> entry) {
                    final int idx = entry.key;
                    final _OrderCartLine line = entry.value;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(line.name, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                                Text(
                                  '${AppFormatters.rupiah(line.unitPrice)} × ${line.quantity} = ${AppFormatters.rupiah(line.subtotal)}',
                                  style: const TextStyle(fontSize: 11.5, color: AppTheme.primary),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.remove_circle_outline, size: 18),
                            onPressed: line.quantity > 1 ? () => setDState(() => line.quantity--) : null,
                          ),
                          Text('${line.quantity}', style: const TextStyle(fontWeight: FontWeight.w700)),
                          IconButton(
                            icon: const Icon(Icons.add_circle_outline, size: 18),
                            onPressed: () => setDState(() => line.quantity++),
                          ),
                          if (cart.length > 1)
                            IconButton(
                              icon: const Icon(Icons.delete_outline, size: 18, color: AppTheme.error),
                              onPressed: () => setDState(() => cart.removeAt(idx)),
                            ),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 6),
                  Text(
                    'Total Estimasi: ${AppFormatters.rupiah(grandTotal)}',
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.primary),
                  ),
                ],
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
            ElevatedButton(
              onPressed: () {
                if (!usePjpStop && reasonCtrl.text.trim().length < 5) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(content: Text('Alasan order luar PJP minimal 5 karakter.')),
                  );
                  return;
                }
                if (cart.isEmpty) return;
                Navigator.of(ctx).pop(true);
              },
              child: const Text('Kirim Order'),
            ),
          ],
        );
      },
    ),
  );

  bool ok = false;
  if (submitted == true) {
    try {
      await repo.createOrder(
        pjpStopId: usePjpStop ? selectedStopId : null,
        outletId: usePjpStop ? null : selectedOutletId,
        contextReason: usePjpStop ? null : InputValidators.sanitizeText(reasonCtrl.text),
        paymentType: paymentType,
        items: cart.map((_OrderCartLine l) => l.toApiItem()).toList(),
      );
      ok = true;
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Order berhasil dikirim untuk persetujuan.')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }
  reasonCtrl.dispose();
  qtyCtrl.dispose();
  return ok;
}

class SalesOrdersScreen extends ConsumerStatefulWidget {
  const SalesOrdersScreen({super.key});

  @override
  ConsumerState<SalesOrdersScreen> createState() => _SalesOrdersScreenState();
}

class _SalesOrdersScreenState extends ConsumerState<SalesOrdersScreen> {
  bool _loading = true;
  String? _error;
  String _query = '';
  String _statusFilter = 'ALL';
  late final TextEditingController _searchCtrl;
  List<Map<String, Object?>> _orders = const <Map<String, Object?>>[];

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
      final List<Map<String, Object?>> list = await ref.read(salesRepositoryProvider).getOrders();
      if (mounted) {
        setState(() {
          _orders = list;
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

  Future<void> _openCreateOrderDialog() async {
    final bool ok = await showCreateSalesOrderDialog(context: context, ref: ref);
    if (ok) await _load();
  }

  String _resolveOutletName(Map<String, Object?> order) {
    final Map<String, Object?> snapshot = asJsonMap(order['customerSnapshot']);
    final String snapName = readString(snapshot, 'name');
    if (snapName.isNotEmpty) return snapName;
    final Map<String, Object?> stop = asJsonMap(order['pjpStop']);
    final Map<String, Object?> stopOutlet = asJsonMap(stop['outlet']);
    final String stopOutletName = readString(stopOutlet, 'name');
    if (stopOutletName.isNotEmpty) return stopOutletName;
    final Map<String, Object?> directOutlet = asJsonMap(order['outlet']);
    return readString(directOutlet, 'name', fallback: 'Outlet');
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingStateView();
    if (_error != null) return ErrorStateView(message: _error!, onRetry: _load);

    final List<Map<String, Object?>> filtered = _orders.where((Map<String, Object?> o) {
      final String status = readString(o, 'status', fallback: 'PENDING_APPROVAL').toUpperCase();
      if (_statusFilter != 'ALL' && status != _statusFilter) return false;
      return matchesSearchQuery(_query, <String>[
        readString(o, 'code'),
        _resolveOutletName(o),
        readString(o, 'paymentType'),
        status,
      ]);
    }).toList();

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
          child: Column(
            children: <Widget>[
              SectionHeader(
                title: 'Daftar Order Saya (${_orders.length})',
                subtitle: 'Idempotensi UUID & validasi satuan katalog aktif.',
                trailing: AppButton(
                  label: 'Order Baru',
                  icon: Icons.add,
                  onPressed: _openCreateOrderDialog,
                ),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: const <String>['ALL', 'PENDING_APPROVAL', 'APPROVED', 'REJECTED'].map((String s) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(s == 'ALL' ? 'Semua' : s),
                        selected: _statusFilter == s,
                        onSelected: (_) => setState(() => _statusFilter = s),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 8),
              AppSearchBar(
                controller: _searchCtrl,
                hintText: 'Cari kode order atau nama outlet...',
                countLabel: _query.trim().isNotEmpty
                    ? 'Menampilkan ${filtered.length} dari ${_orders.length} order'
                    : null,
                onChanged: (String v) => setState(() => _query = v),
              ),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? const EmptyStateView(title: 'Tidak ada order yang cocok')
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (BuildContext ctx, int idx) {
                      final Map<String, Object?> order = filtered[idx];
                      final String code = readString(order, 'code', fallback: readString(order, 'id'));
                      final String status = readString(order, 'status', fallback: 'PENDING_APPROVAL');
                      final num total = readDoubleOrNull(order, 'totalValue') ??
                          readDoubleOrNull(order, 'totalAmount') ??
                          0;
                      final String payment = readString(order, 'paymentType', fallback: 'CASH');
                      final String rejectReason = readString(order, 'rejectionReason');
                      final List<Map<String, Object?>> items = asJsonList(order['items']);

                      return AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(code, style: const TextStyle(fontWeight: FontWeight.w700)),
                                ),
                                StatusBadge.fromStatus(status),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${_resolveOutletName(order)} • $payment',
                              style: const TextStyle(fontSize: 13, color: AppTheme.onSurfaceVariant),
                            ),
                            if (items.isNotEmpty) ...<Widget>[
                              const SizedBox(height: 4),
                              Text(
                                items
                                    .map((Map<String, Object?> i) => '${readString(i, 'productName')} ×${readInt(i, 'quantity')}')
                                    .join(', '),
                                style: const TextStyle(fontSize: 12, color: AppTheme.onSurfaceVariant),
                              ),
                            ],
                            if (rejectReason.isNotEmpty) ...<Widget>[
                              const SizedBox(height: 4),
                              Text(
                                'Alasan ditolak: $rejectReason',
                                style: const TextStyle(fontSize: 12, color: AppTheme.error),
                              ),
                            ],
                            const SizedBox(height: 6),
                            Text(
                              AppFormatters.rupiah(total),
                              style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.primary),
                            ),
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
