import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/json_helpers.dart';
import '../../../core/widgets/app_card.dart';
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
        repo.getUsers(),
        repo.getOutlets(),
        repo.getProducts(),
      ]);
      if (mounted) {
        setState(() {
          _users = res[0];
          _outlets = res[1];
          _products = res[2];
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

    return DefaultTabController(
      length: 3,
      child: Column(
        children: <Widget>[
          const TabBar(
            tabs: <Tab>[
              Tab(text: 'Pengguna'),
              Tab(text: 'Outlet'),
              Tab(text: 'Produk'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: <Widget>[
                _buildList(
                  _users,
                  'Belum ada pengguna',
                  (Map<String, Object?> u) => AppCard(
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
                      ],
                    ),
                  ),
                ),
                _buildList(
                  _outlets,
                  'Belum ada master outlet',
                  (Map<String, Object?> o) => AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(readString(o, 'name'), style: const TextStyle(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 3),
                        Text(readString(o, 'address', fallback: '-'), style: const TextStyle(fontSize: 12, color: AppTheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
                ),
                _buildList(
                  _products,
                  'Belum ada produk',
                  (Map<String, Object?> p) => AppCard(
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(readString(p, 'name'), style: const TextStyle(fontWeight: FontWeight.w700)),
                              Text(readString(p, 'sku', fallback: '-'), style: const TextStyle(fontSize: 12, color: AppTheme.onSurfaceVariant)),
                            ],
                          ),
                        ),
                        Text(
                          AppFormatters.rupiah(readDoubleOrNull(p, 'price') ?? 0),
                          style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.primary),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildList(
    List<Map<String, Object?>> items,
    String emptyTitle,
    Widget Function(Map<String, Object?> item) builder,
  ) {
    if (items.isEmpty) return EmptyStateView(title: emptyTitle);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(14),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (BuildContext ctx, int idx) => builder(items[idx]),
      ),
    );
  }
}
