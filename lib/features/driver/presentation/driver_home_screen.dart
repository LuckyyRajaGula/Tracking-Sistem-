import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/security/input_validators.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/json_helpers.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/status_badge.dart';
import '../data/driver_repository.dart';
import 'driver_stop_action_sheet.dart';

class DriverHomeScreen extends ConsumerStatefulWidget {
  const DriverHomeScreen({super.key});

  @override
  ConsumerState<DriverHomeScreen> createState() => _DriverHomeScreenState();
}

class _DriverHomeScreenState extends ConsumerState<DriverHomeScreen> {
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
      final List<Map<String, Object?>> list = await ref.read(driverRepositoryProvider).getMyRoutes();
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

  Future<void> _navigateToStop(double? lat, double? lng) async {
    if (lat == null || lng == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Koordinat tujuan belum tersedia.')),
      );
      return;
    }
    final Uri? uri = InputValidators.buildGoogleMapsDirectionsUri(lat, lng);
    if (uri == null || !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tidak dapat membuka aplikasi peta navigasi.')),
        );
      }
    }
  }

  Future<void> _openActionSheet(String stopId, String outletName) async {
    final bool? done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => DriverStopActionSheet(stopId: stopId, outletName: outletName),
    );
    if (done == true) {
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Status serah terima pengiriman tersimpan.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingStateView(message: 'Memuat tugas pengiriman...');
    if (_error != null) return ErrorStateView(message: _error!, onRetry: _load);

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: <Widget>[
          const SectionHeader(
            title: 'Tugas Pengiriman Supir',
            subtitle: 'Navigasi aman HTTPS-only & bukti foto serah terima.',
          ),
          const SizedBox(height: 12),
          if (_routes.isEmpty)
            const EmptyStateView(title: 'Belum ada rute pengiriman aktif')
          else
            ..._routes.map((Map<String, Object?> route) {
              final List<Map<String, Object?>> stops = asJsonList(route['stops']);
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              readString(route, 'code', fallback: readString(route, 'id')),
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                            ),
                          ),
                          StatusBadge.fromStatus(readString(route, 'status', fallback: 'READY')),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (stops.isEmpty)
                        const Text('Belum ada titik stop.', style: TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant))
                      else
                        ...stops.map((Map<String, Object?> stop) {
                          final Map<String, Object?> outlet = asJsonMap(stop['outlet']);
                          final String stopId = readString(stop, 'id');
                          final String outletName = readString(outlet, 'name', fallback: 'Outlet');
                          final String status = readString(stop, 'status', fallback: 'PENDING');
                          final double? lat = readDoubleOrNull(outlet, 'latitude');
                          final double? lng = readDoubleOrNull(outlet, 'longitude');
                          final bool isFinal = status == 'DELIVERED' || status == 'REJECTED';

                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceContainer,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: Text(
                                        '${readInt(stop, 'sequence', fallback: 1)}. $outletName',
                                        style: const TextStyle(fontWeight: FontWeight.w600),
                                      ),
                                    ),
                                    StatusBadge.fromStatus(status),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  readString(outlet, 'address', fallback: '-'),
                                  style: const TextStyle(fontSize: 12, color: AppTheme.onSurfaceVariant),
                                ),
                                if (!isFinal) ...<Widget>[
                                  const SizedBox(height: 8),
                                  Row(
                                    children: <Widget>[
                                      OutlinedButton.icon(
                                        onPressed: () => _navigateToStop(lat, lng),
                                        icon: const Icon(Icons.directions_outlined, size: 16),
                                        label: const Text('Navigasi'),
                                      ),
                                      const SizedBox(width: 8),
                                      ElevatedButton.icon(
                                        onPressed: () => _openActionSheet(stopId, outletName),
                                        icon: const Icon(Icons.assignment_turned_in_outlined, size: 16),
                                        label: const Text('Serah Terima'),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          );
                        }),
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
