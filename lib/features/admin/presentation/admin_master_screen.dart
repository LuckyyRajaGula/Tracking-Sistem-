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

class AdminMasterScreen extends ConsumerStatefulWidget {
  const AdminMasterScreen({super.key});

  @override
  ConsumerState<AdminMasterScreen> createState() => _AdminMasterScreenState();
}

class _AdminMasterScreenState extends ConsumerState<AdminMasterScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, Object?>> _users = const <Map<String, Object?>>[];
  List<Map<String, Object?>> _outlets = const <Map<String, Object?>>[];
  List<Map<String, Object?>> _products = const <Map<String, Object?>>[];
  List<Map<String, Object?>> _divisions = const <Map<String, Object?>>[];
  List<Map<String, Object?>> _clusters = const <Map<String, Object?>>[];

  late final TextEditingController _userSearchCtrl;
  late final TextEditingController _outletSearchCtrl;
  late final TextEditingController _productSearchCtrl;
  late final TextEditingController _divisionSearchCtrl;
  String _userQuery = '';
  String _outletQuery = '';
  String _productQuery = '';
  String _divisionQuery = '';

  @override
  void initState() {
    super.initState();
    _userSearchCtrl = TextEditingController();
    _outletSearchCtrl = TextEditingController();
    _productSearchCtrl = TextEditingController();
    _divisionSearchCtrl = TextEditingController();
    _load();
  }

  @override
  void dispose() {
    _userSearchCtrl.dispose();
    _outletSearchCtrl.dispose();
    _productSearchCtrl.dispose();
    _divisionSearchCtrl.dispose();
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
        repo.getUsers(),
        repo.getOutlets(),
        repo.getProducts(),
        repo.getDivisions().catchError((_) => const <Map<String, Object?>>[]),
        repo.getClusters().catchError((_) => const <Map<String, Object?>>[]),
      ]);
      if (mounted) {
        setState(() {
          _users = res[0];
          _outlets = res[1];
          _products = res[2];
          _divisions = res[3];
          _clusters = res[4];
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

  Future<void> _createUserDialog() async {
    final TextEditingController nameCtrl = TextEditingController();
    final TextEditingController emailCtrl = TextEditingController();
    final TextEditingController passCtrl = TextEditingController();
    final TextEditingController codeCtrl = TextEditingController();
    String role = 'SALES';

    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext dCtx, StateSetter setDState) => AlertDialog(
          title: const Text('Tambah Pengguna Baru'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nama Lengkap')),
                const SizedBox(height: 8),
                TextField(controller: emailCtrl, decoration: const InputDecoration(labelText: 'Email')),
                const SizedBox(height: 8),
                TextField(
                  controller: passCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Password (min. 6 karakter)'),
                ),
                const SizedBox(height: 8),
                TextField(controller: codeCtrl, decoration: const InputDecoration(labelText: 'Kode Staf (Opsional)')),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: role,
                  decoration: const InputDecoration(labelText: 'Role'),
                  items: const <String>['SALES', 'SUPERVISOR', 'ADMIN', 'KEPALA_GUDANG', 'SUPIR']
                      .map((String r) => DropdownMenuItem<String>(value: r, child: Text(r)))
                      .toList(),
                  onChanged: (String? v) {
                    if (v != null) setDState(() => role = v);
                  },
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
        await ref.read(adminRepositoryProvider).createUser(<String, Object?>{
          'name': nameCtrl.text.trim(),
          'email': emailCtrl.text.trim(),
          'password': passCtrl.text,
          'role': role,
          if (codeCtrl.text.trim().isNotEmpty) 'staffCode': codeCtrl.text.trim(),
        });
        await _load();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    nameCtrl.dispose();
    emailCtrl.dispose();
    passCtrl.dispose();
    codeCtrl.dispose();
  }

  Future<void> _resetPasswordDialog(Map<String, Object?> user) async {
    final TextEditingController passCtrl = TextEditingController();
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text('Reset Password: ${readString(user, 'name')}'),
        content: TextField(
          controller: passCtrl,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Password Baru (min. 6 karakter)'),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
          ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Simpan')),
        ],
      ),
    );
    if (ok == true && passCtrl.text.length >= 6) {
      try {
        await ref.read(adminRepositoryProvider).resetUserPassword(readString(user, 'id'), passCtrl.text);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Password pengguna berhasil diperbarui.')),
          );
        }
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    passCtrl.dispose();
  }

  Future<void> _outletFormDialog({Map<String, Object?>? existing}) async {
    final bool isEdit = existing != null;
    final TextEditingController nameCtrl = TextEditingController(text: readString(existing ?? const <String, Object?>{}, 'name'));
    final TextEditingController addrCtrl = TextEditingController(text: readString(existing ?? const <String, Object?>{}, 'address'));
    final TextEditingController ownerCtrl = TextEditingController(text: readString(existing ?? const <String, Object?>{}, 'ownerName'));
    final TextEditingController phoneCtrl = TextEditingController(text: readString(existing ?? const <String, Object?>{}, 'phone'));
    final TextEditingController reasonCtrl = TextEditingController();
    String clusterId = readString(existing ?? const <String, Object?>{}, 'clusterId').isNotEmpty
        ? readString(existing!, 'clusterId')
        : (_clusters.isNotEmpty ? readString(_clusters.first, 'id') : '');

    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext dCtx, StateSetter setDState) => AlertDialog(
          title: Text(isEdit ? 'Ubah Data Outlet' : 'Tambah Outlet Baru'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nama Outlet')),
                const SizedBox(height: 8),
                TextField(controller: addrCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Alamat')),
                const SizedBox(height: 8),
                TextField(controller: ownerCtrl, decoration: const InputDecoration(labelText: 'Pemilik')),
                const SizedBox(height: 8),
                TextField(controller: phoneCtrl, decoration: const InputDecoration(labelText: 'Telepon')),
                const SizedBox(height: 8),
                if (_clusters.isNotEmpty)
                  DropdownButtonFormField<String>(
                    initialValue: _clusters.any((Map<String, Object?> c) => readString(c, 'id') == clusterId)
                        ? clusterId
                        : readString(_clusters.first, 'id'),
                    decoration: const InputDecoration(labelText: 'Cluster'),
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
                if (isEdit) ...<Widget>[
                  const SizedBox(height: 8),
                  TextField(
                    controller: reasonCtrl,
                    decoration: const InputDecoration(labelText: 'Alasan perubahan (min. 10 karakter)'),
                  ),
                ],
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
        final AdminRepository repo = ref.read(adminRepositoryProvider);
        if (isEdit) {
          await repo.updateOutlet(readString(existing, 'id'), <String, Object?>{
            'updatedAt': readString(existing, 'updatedAt'),
            'reason': reasonCtrl.text.trim(),
            'name': nameCtrl.text.trim(),
            'address': addrCtrl.text.trim(),
            'ownerName': ownerCtrl.text.trim(),
            'phone': phoneCtrl.text.trim(),
            if (clusterId.isNotEmpty) 'clusterId': clusterId,
          });
        } else {
          await repo.createOutlet(<String, Object?>{
            'name': nameCtrl.text.trim(),
            'address': addrCtrl.text.trim(),
            if (clusterId.isNotEmpty) 'clusterId': clusterId,
            'ownerName': ownerCtrl.text.trim(),
            'phone': phoneCtrl.text.trim(),
          });
        }
        await _load();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    nameCtrl.dispose();
    addrCtrl.dispose();
    ownerCtrl.dispose();
    phoneCtrl.dispose();
    reasonCtrl.dispose();
  }

  Future<void> _productFormDialog({Map<String, Object?>? existing}) async {
    final bool isEdit = existing != null;
    final TextEditingController nameCtrl = TextEditingController(text: readString(existing ?? const <String, Object?>{}, 'name'));
    final TextEditingController skuCtrl = TextEditingController(text: readString(existing ?? const <String, Object?>{}, 'sku'));
    final TextEditingController codeCtrl = TextEditingController(text: readString(existing ?? const <String, Object?>{}, 'code'));
    final TextEditingController priceCtrl = TextEditingController(
      text: '${readDoubleOrNull(existing ?? const <String, Object?>{}, 'price')?.round() ?? 0}',
    );
    final TextEditingController stockCtrl = TextEditingController(
      text: '${readInt(existing ?? const <String, Object?>{}, 'stock')}',
    );
    final TextEditingController unitCtrl = TextEditingController(
      text: readString(existing ?? const <String, Object?>{}, 'unit', fallback: 'pak'),
    );

    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(isEdit ? 'Edit Produk' : 'Tambah Produk Baru'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nama Produk')),
              const SizedBox(height: 8),
              TextField(controller: skuCtrl, decoration: const InputDecoration(labelText: 'SKU')),
              const SizedBox(height: 8),
              TextField(controller: codeCtrl, decoration: const InputDecoration(labelText: 'Kode Produk')),
              const SizedBox(height: 8),
              TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Harga (Rp)')),
              const SizedBox(height: 8),
              TextField(controller: stockCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Stok')),
              const SizedBox(height: 8),
              TextField(controller: unitCtrl, decoration: const InputDecoration(labelText: 'Satuan')),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
          ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Simpan')),
        ],
      ),
    );
    if (ok == true) {
      try {
        final AdminRepository repo = ref.read(adminRepositoryProvider);
        final String unit = unitCtrl.text.trim().isEmpty ? 'pak' : unitCtrl.text.trim();
        final Map<String, Object?> payload = <String, Object?>{
          'name': nameCtrl.text.trim(),
          if (skuCtrl.text.trim().isNotEmpty) 'sku': skuCtrl.text.trim(),
          if (codeCtrl.text.trim().isNotEmpty) 'code': codeCtrl.text.trim(),
          'price': double.tryParse(priceCtrl.text.trim()) ?? 0,
          'stock': int.tryParse(stockCtrl.text.trim()) ?? 0,
          'unit': unit,
          'baseUnit': unit,
          'unitsPerUnit': 1,
        };
        if (isEdit) {
          await repo.updateProduct(readString(existing, 'id'), payload);
        } else {
          await repo.createProduct(payload);
        }
        await _load();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    nameCtrl.dispose();
    skuCtrl.dispose();
    codeCtrl.dispose();
    priceCtrl.dispose();
    stockCtrl.dispose();
    unitCtrl.dispose();
  }

  Future<void> _createDivisionDialog() async {
    final TextEditingController nameCtrl = TextEditingController();
    final TextEditingController codeCtrl = TextEditingController();
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Tambah Divisi'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(controller: codeCtrl, decoration: const InputDecoration(labelText: 'Kode Divisi')),
            const SizedBox(height: 8),
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nama Divisi')),
          ],
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
          ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Simpan')),
        ],
      ),
    );
    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      try {
        await ref.read(adminRepositoryProvider).createDivision(<String, Object?>{
          'name': nameCtrl.text.trim(),
          if (codeCtrl.text.trim().isNotEmpty) 'code': codeCtrl.text.trim(),
        });
        await _load();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    nameCtrl.dispose();
    codeCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingStateView();
    if (_error != null) return ErrorStateView(message: _error!, onRetry: _load);

    return DefaultTabController(
      length: 4,
      child: Column(
        children: <Widget>[
          TabBar(
            isScrollable: true,
            tabs: <Tab>[
              Tab(text: 'Pengguna (${_users.length})'),
              Tab(text: 'Outlet (${_outlets.length})'),
              Tab(text: 'Produk (${_products.length})'),
              Tab(text: 'Divisi (${_divisions.length})'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: <Widget>[
                _buildSearchableTab(
                  allItems: _users,
                  controller: _userSearchCtrl,
                  query: _userQuery,
                  onQueryChanged: (String v) => setState(() => _userQuery = v),
                  hintText: 'Cari nama, email, atau role...',
                  unitLabel: 'pengguna',
                  emptyTitle: 'Belum ada pengguna',
                  actionLabel: 'Tambah User',
                  onAction: _createUserDialog,
                  searchableFields: (Map<String, Object?> u) => <String>[
                    readString(u, 'name'),
                    readString(u, 'email'),
                    readString(u, 'role'),
                    readString(u, 'staffCode'),
                  ],
                  builder: (Map<String, Object?> u) => AppCard(
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(readString(u, 'name'), style: const TextStyle(fontWeight: FontWeight.w700)),
                              Text(readString(u, 'email'), style: const TextStyle(fontSize: 12, color: AppTheme.onSurfaceVariant)),
                            ],
                          ),
                        ),
                        StatusBadge(label: readString(u, 'role'), tone: BadgeTone.primary),
                        IconButton(
                          tooltip: 'Reset Password',
                          icon: const Icon(Icons.key_outlined, size: 18),
                          onPressed: () => _resetPasswordDialog(u),
                        ),
                      ],
                    ),
                  ),
                ),
                _buildSearchableTab(
                  allItems: _outlets,
                  controller: _outletSearchCtrl,
                  query: _outletQuery,
                  onQueryChanged: (String v) => setState(() => _outletQuery = v),
                  hintText: 'Cari nama outlet, kode, alamat, atau cluster...',
                  unitLabel: 'outlet',
                  emptyTitle: 'Belum ada master outlet',
                  actionLabel: 'Tambah Outlet',
                  onAction: () => _outletFormDialog(),
                  searchableFields: (Map<String, Object?> o) {
                    final Map<String, Object?> cluster = asJsonMap(o['cluster']);
                    return <String>[
                      readString(o, 'name'),
                      readString(o, 'outletCode'),
                      readString(o, 'address'),
                      readString(o, 'ownerName'),
                      readString(cluster, 'name'),
                    ];
                  },
                  builder: (Map<String, Object?> o) {
                    final String outletCode = readString(o, 'outletCode');
                    final Map<String, Object?> cluster = asJsonMap(o['cluster']);
                    final String clusterName = readString(cluster, 'name');
                    return AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Expanded(
                                child: Text(readString(o, 'name'), style: const TextStyle(fontWeight: FontWeight.w700)),
                              ),
                              if (clusterName.isNotEmpty) ...<Widget>[
                                const SizedBox(width: 8),
                                StatusBadge(label: clusterName, tone: BadgeTone.neutral),
                              ],
                              IconButton(
                                tooltip: 'Edit Outlet',
                                icon: const Icon(Icons.edit_outlined, size: 18),
                                onPressed: () => _outletFormDialog(existing: o),
                              ),
                            ],
                          ),
                          if (outletCode.isNotEmpty) ...<Widget>[
                            const SizedBox(height: 2),
                            Text(
                              outletCode,
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.primary),
                            ),
                          ],
                          const SizedBox(height: 3),
                          Text(
                            readString(o, 'address', fallback: '-'),
                            style: const TextStyle(fontSize: 12, color: AppTheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                _buildSearchableTab(
                  allItems: _products,
                  controller: _productSearchCtrl,
                  query: _productQuery,
                  onQueryChanged: (String v) => setState(() => _productQuery = v),
                  hintText: 'Cari nama produk, SKU, atau kode...',
                  unitLabel: 'produk',
                  emptyTitle: 'Belum ada produk',
                  actionLabel: 'Tambah Produk',
                  onAction: () => _productFormDialog(),
                  searchableFields: (Map<String, Object?> p) => <String>[
                    readString(p, 'name'),
                    readString(p, 'sku'),
                    readString(p, 'code'),
                  ],
                  builder: (Map<String, Object?> p) {
                    final String sku = readString(p, 'sku', fallback: '-');
                    final int stock = readInt(p, 'stock');
                    return AppCard(
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(readString(p, 'name'), style: const TextStyle(fontWeight: FontWeight.w700)),
                                Text('$sku • Stok: $stock', style: const TextStyle(fontSize: 12, color: AppTheme.onSurfaceVariant)),
                              ],
                            ),
                          ),
                          Text(
                            AppFormatters.rupiah(readDoubleOrNull(p, 'price') ?? 0),
                            style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.primary),
                          ),
                          IconButton(
                            tooltip: 'Edit Produk',
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            onPressed: () => _productFormDialog(existing: p),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                _buildSearchableTab(
                  allItems: _divisions,
                  controller: _divisionSearchCtrl,
                  query: _divisionQuery,
                  onQueryChanged: (String v) => setState(() => _divisionQuery = v),
                  hintText: 'Cari kode atau nama divisi...',
                  unitLabel: 'divisi',
                  emptyTitle: 'Belum ada master divisi',
                  actionLabel: 'Tambah Divisi',
                  onAction: _createDivisionDialog,
                  searchableFields: (Map<String, Object?> d) => <String>[
                    readString(d, 'name'),
                    readString(d, 'code'),
                  ],
                  builder: (Map<String, Object?> d) {
                    final bool active = readBool(d, 'isActive', fallback: true);
                    return AppCard(
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(readString(d, 'name'), style: const TextStyle(fontWeight: FontWeight.w700)),
                                Text(readString(d, 'code', fallback: '-'), style: const TextStyle(fontSize: 12, color: AppTheme.onSurfaceVariant)),
                              ],
                            ),
                          ),
                          Switch(
                            value: active,
                            onChanged: (bool v) async {
                              await ref.read(adminRepositoryProvider).updateDivision(
                                    readString(d, 'id'),
                                    <String, Object?>{'isActive': v},
                                  );
                              await _load();
                            },
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchableTab({
    required List<Map<String, Object?>> allItems,
    required TextEditingController controller,
    required String query,
    required ValueChanged<String> onQueryChanged,
    required String hintText,
    required String unitLabel,
    required String emptyTitle,
    required String actionLabel,
    required VoidCallback onAction,
    required Iterable<String> Function(Map<String, Object?> item) searchableFields,
    required Widget Function(Map<String, Object?> item) builder,
  }) {
    final List<Map<String, Object?>> filtered = query.trim().isEmpty
        ? allItems
        : allItems
            .where((Map<String, Object?> item) => matchesSearchQuery(query, searchableFields(item)))
            .toList();

    final String? countLabel = query.trim().isNotEmpty
        ? 'Menampilkan ${filtered.length} dari ${allItems.length} $unitLabel'
        : null;

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: AppSearchBar(
                  controller: controller,
                  hintText: hintText,
                  countLabel: countLabel,
                  onChanged: onQueryChanged,
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: actionLabel,
                onPressed: onAction,
                icon: const Icon(Icons.add),
              ),
            ],
          ),
        ),
        Expanded(
          child: allItems.isEmpty
              ? EmptyStateView(title: emptyTitle)
              : filtered.isEmpty
                  ? const EmptyStateView(
                      icon: Icons.search_off,
                      title: 'Data tidak ditemukan',
                      subtitle: 'Coba kata kunci lain atau hapus pencarian.',
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (BuildContext ctx, int idx) => builder(filtered[idx]),
                      ),
                    ),
        ),
      ],
    );
  }
}
