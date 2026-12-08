import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/security/input_validators.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/json_helpers.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/status_badge.dart';
import '../data/sales_repository.dart';

class SalesOrdersScreen extends ConsumerStatefulWidget {
  const SalesOrdersScreen({super.key});

  @override
  ConsumerState<SalesOrdersScreen> createState() => _SalesOrdersScreenState();
}

class _SalesOrdersScreenState extends ConsumerState<SalesOrdersScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, Object?>> _orders = const <Map<String, Object?>>[];
  List<Map<String, Object?>> _outlets = const <Map<String, Object?>>[];
  List<Map<String, Object?>> _products = const <Map<String, Object?>>[];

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
      final SalesRepository repo = ref.read(salesRepositoryProvider);
      final List<Object> results = await Future.wait(<Future<Object>>[
        repo.getOrders(),
        repo.getOutlets(),
        repo.getProducts(),
      ]);
      if (mounted) {
        setState(() {
          _orders = results[0] as List<Map<String, Object?>>;
          _outlets = results[1] as List<Map<String, Object?>>;
          _products = results[2] as List<Map<String, Object?>>;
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
    if (_outlets.isEmpty || _products.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Data outlet atau produk belum tersedia.')),
      );
      return;
    }

    String selectedOutlet = readString(_outlets.first, 'id');
    String selectedProduct = readString(_products.first, 'id');
    String paymentType = 'CASH';
    final TextEditingController qtyCtrl = TextEditingController(text: '1');
    final GlobalKey<FormState> formKey = GlobalKey<FormState>();

    final bool? submitted = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Buat Pesanan Penjualan'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                DropdownButtonFormField<String>(
                  initialValue: selectedOutlet,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Outlet'),
                  items: _outlets
                      .map(
                        (Map<String, Object?> o) => DropdownMenuItem<String>(
                          value: readString(o, 'id'),
                          child: Text(readString(o, 'name'), overflow: TextOverflow.ellipsis),
                        ),
                      )
                      .toList(),
                  onChanged: (String? v) {
                    if (v != null) selectedOutlet = v;
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: selectedProduct,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Produk'),
                  items: _products
                      .map(
                        (Map<String, Object?> p) => DropdownMenuItem<String>(
                          value: readString(p, 'id'),
                          child: Text(readString(p, 'name'), overflow: TextOverflow.ellipsis),
                        ),
                      )
                      .toList(),
                  onChanged: (String? v) {
                    if (v != null) selectedProduct = v;
                  },
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: qtyCtrl,
                  keyboardType: TextInputType.number,
                  validator: (String? v) => InputValidators.validatePositiveInt(v, 'Jumlah Karton'),
                  decoration: const InputDecoration(labelText: 'Jumlah (Karton)'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: paymentType,
                  decoration: const InputDecoration(labelText: 'Pembayaran'),
                  items: const <DropdownMenuItem<String>>[
                    DropdownMenuItem<String>(value: 'CASH', child: Text('CASH')),
                    DropdownMenuItem<String>(value: 'TOP', child: Text('TOP (Kredit)')),
                    DropdownMenuItem<String>(value: 'TRANSFER', child: Text('TRANSFER')),
                  ],
                  onChanged: (String? v) {
                    if (v != null) paymentType = v;
                  },
                ),
              ],
            ),
          ),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState?.validate() == true) {
                Navigator.of(ctx).pop(true);
              }
            },
            child: const Text('Kirim Order'),
          ),
        ],
      ),
    );

    if (submitted == true) {
      try {
        await ref.read(salesRepositoryProvider).createOrder(
              outletId: selectedOutlet,
              productId: selectedProduct,
              quantity: int.parse(qtyCtrl.text.trim()),
              paymentType: paymentType,
            );
        await _load();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Order berhasil dikirim untuk persetujuan Admin.')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
        }
      }
    }
    qtyCtrl.dispose();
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
          SectionHeader(
            title: 'Daftar Order Saya',
            subtitle: 'Idempotensi UUID aktif pada setiap pengiriman order.',
            trailing: AppButton(
              label: 'Order Baru',
              icon: Icons.add,
              onPressed: _openCreateOrderDialog,
            ),
          ),
          const SizedBox(height: 12),
          if (_orders.isEmpty)
            const EmptyStateView(title: 'Belum ada order tercatat')
          else
            ..._orders.map((Map<String, Object?> order) {
              final Map<String, Object?> outlet = asJsonMap(order['outlet']);
              final String code = readString(order, 'code', fallback: readString(order, 'id'));
              final num total = readDoubleOrNull(order, 'totalAmount') ?? 0;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              code,
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          StatusBadge.fromStatus(readString(order, 'status', fallback: 'PENDING')),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        readString(outlet, 'name', fallback: 'Outlet'),
                        style: const TextStyle(fontSize: 13, color: AppTheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        AppFormatters.rupiah(total),
                        style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.primary),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
