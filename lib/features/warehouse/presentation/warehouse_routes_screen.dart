import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/json_helpers.dart';
import '../../../core/widgets/app_card.dart';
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
  List<Map<String, Object?>> _routes = const <Map<String, Object?>>[];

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

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingStateView();
    if (_error != null) return ErrorStateView(message: _error!, onRetry: _load);

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: <Widget>[
          const SectionHeader(title: 'Monitor Rute Pengiriman'),
          const SizedBox(height: 10),
          if (_routes.isEmpty)
            const EmptyStateView(title: 'Belum ada rute pengiriman')
          else
            ..._routes.map((Map<String, Object?> r) {
              final Map<String, Object?> vehicle = asJsonMap(r['vehicle']);
              final Map<String, Object?> driver = asJsonMap(r['driver']);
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
                              readString(r, 'code', fallback: readString(r, 'id')),
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          StatusBadge.fromStatus(readString(r, 'status', fallback: 'READY')),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Supir: ${readString(driver, 'name', fallback: '-')} â€¢ Armada: ${readString(vehicle, 'plateNumber', fallback: readString(vehicle, 'name', fallback: '-'))}',
                        style: const TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant),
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
