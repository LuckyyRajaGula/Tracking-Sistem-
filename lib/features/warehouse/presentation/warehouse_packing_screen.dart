import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/json_helpers.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_search_bar.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/status_badge.dart';
import '../data/warehouse_repository.dart';

class WarehousePackingScreen extends ConsumerStatefulWidget {
  const WarehousePackingScreen({super.key});

  @override
  ConsumerState<WarehousePackingScreen> createState() => _WarehousePackingScreenState();
}

class _WarehousePackingScreenState extends ConsumerState<WarehousePackingScreen> {
  bool _loading = true;
  String? _error;
  String _query = '';
  late final TextEditingController _searchCtrl;
  List<Map<String, Object?>> _items = const <Map<String, Object?>>[];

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
          await ref.read(warehouseRepositoryProvider).getPackingLists();
      if (mounted) {
        setState(() {
          _items = list;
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

    final List<Map<String, Object?>> filtered = _items.where((Map<String, Object?> item) {
      final Map<String, Object?> outlet = asJsonMap(item['outlet']);
      return matchesSearchQuery(_query, <String>[
        readString(item, 'code'),
        readString(outlet, 'name'),
        readString(item, 'documentKind'),
      ]);
    }).toList();

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
          child: Column(
            children: <Widget>[
              const SectionHeader(
                title: 'Muatan dari Admin',
                subtitle: 'Hanya dokumen RELEASED yang siap dialokasikan ke trip armada.',
              ),
              const SizedBox(height: 8),
              AppSearchBar(
                controller: _searchCtrl,
                hintText: 'Cari kode packing atau nama outlet...',
                countLabel: _query.trim().isNotEmpty
                    ? 'Menampilkan ${filtered.length} dari ${_items.length} dokumen'
                    : null,
                onChanged: (String v) => setState(() => _query = v),
              ),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? const EmptyStateView(title: 'Belum ada muatan dirilis dari Admin')
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (BuildContext ctx, int idx) {
                      final Map<String, Object?> item = filtered[idx];
                      final String id = readString(item, 'id');
                      final String status = readString(item, 'status', fallback: 'RELEASED');
                      final Map<String, Object?> outlet = asJsonMap(item['outlet']);
                      final int totalCartons = readInt(item, 'totalCartons');
                      final int remainingCartons = readInt(item, 'remainingCartons', fallback: totalCartons);
                      final List<Map<String, Object?>> items = asJsonList(item['items']);

                      return AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    readString(item, 'code', fallback: id),
                                    style: const TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                ),
                                StatusBadge.fromStatus(status),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${readString(outlet, 'name', fallback: 'Manifest')} • Sisa: $remainingCartons / $totalCartons karton',
                              style: const TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant),
                            ),
                            if (items.isNotEmpty) ...<Widget>[
                              const SizedBox(height: 4),
                              Text(
                                '${items.length} baris SKU • ${readString(item, 'notes', fallback: '-')}',
                                style: const TextStyle(fontSize: 12, color: AppTheme.onSurfaceVariant),
                              ),
                            ],
                            if (remainingCartons > 0) ...<Widget>[
                              const SizedBox(height: 10),
                              ElevatedButton.icon(
                                onPressed: () => context.go('/warehouse/routes'),
                                icon: const Icon(Icons.local_shipping_outlined, size: 16),
                                label: const Text('Alokasikan ke Trip'),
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
