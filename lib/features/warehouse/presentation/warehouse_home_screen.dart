import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/state_views.dart';
import '../data/warehouse_repository.dart';

class WarehouseHomeScreen extends ConsumerStatefulWidget {
  const WarehouseHomeScreen({super.key});

  @override
  ConsumerState<WarehouseHomeScreen> createState() => _WarehouseHomeScreenState();
}

class _WarehouseHomeScreenState extends ConsumerState<WarehouseHomeScreen> {
  bool _loading = true;
  String? _error;
  int _packingCount = 0;
  int _routeCount = 0;
  int _vehicleCount = 0;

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
      final WarehouseRepository repo = ref.read(warehouseRepositoryProvider);
      final List<Object> res = await Future.wait(<Future<Object>>[
        repo.getPackingLists(),
        repo.getRoutes(),
        repo.getVehicles(),
      ]);
      if (mounted) {
        setState(() {
          _packingCount = (res[0] as List<Map<String, Object?>>).length;
          _routeCount = (res[1] as List<Map<String, Object?>>).length;
          _vehicleCount = (res[2] as List<Map<String, Object?>>).length;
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
    if (_loading) return const LoadingStateView(message: 'Memuat Workspace Gudang...');
    if (_error != null) return ErrorStateView(message: _error!, onRetry: _load);

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: <Widget>[
          const SectionHeader(
            title: 'Workspace Kepala Gudang',
            subtitle: 'Kontrol packing list, faktur, kapasitas armada & rute kirim.',
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.55,
            children: <Widget>[
              _WhMetric(label: 'Packing List', value: '$_packingCount', color: AppTheme.primary),
              _WhMetric(label: 'Rute Pengiriman', value: '$_routeCount', color: AppTheme.brandNavy),
              _WhMetric(label: 'Armada Terdaftar', value: '$_vehicleCount', color: AppTheme.success),
            ],
          ),
        ],
      ),
    );
  }
}

class _WhMetric extends StatelessWidget {
  const _WhMetric({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: color)),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}
