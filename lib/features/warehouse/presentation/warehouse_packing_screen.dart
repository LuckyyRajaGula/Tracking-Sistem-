import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/json_helpers.dart';
import '../../../core/widgets/app_card.dart';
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
  List<Map<String, Object?>> _items = const <Map<String, Object?>>[];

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

  Future<void> _release(String id) async {
    try {
      await ref.read(warehouseRepositoryProvider).changePackingStatus(id, 'RELEASE');
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Packing list dirilis.')),
        );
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

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: <Widget>[
          const SectionHeader(title: 'Daftar Packing List & Faktur'),
          const SizedBox(height: 10),
          if (_items.isEmpty)
            const EmptyStateView(title: 'Belum ada packing list')
          else
            ..._items.map((Map<String, Object?> item) {
              final String id = readString(item, 'id');
              final String status = readString(item, 'status', fallback: 'DRAFT');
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
                              readString(item, 'code', fallback: id),
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          StatusBadge.fromStatus(status),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Total Karton: ${readInt(item, 'totalCartons')}',
                        style: const TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant),
                      ),
                      if (status == 'DRAFT') ...<Widget>[
                        const SizedBox(height: 10),
                        ElevatedButton(
                          onPressed: () => _release(id),
                          child: const Text('Rilis Packing List'),
                        ),
                      ],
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
