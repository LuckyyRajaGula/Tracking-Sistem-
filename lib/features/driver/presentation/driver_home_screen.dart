import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/network/api_client.dart';
import '../../../core/security/camera_evidence_service.dart';
import '../../../core/security/input_validators.dart';
import '../../../core/security/location_security_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/json_helpers.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/status_badge.dart';
import '../../common/presentation/shift_attendance_card.dart';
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

  Future<void> _startOrReturnRouteDialog(Map<String, Object?> route, {required bool isStart}) async {
    final Map<String, Object?> vehicle = asJsonMap(route['vehicle']);
    final TextEditingController odoCtrl = TextEditingController(
      text: '${readInt(route, isStart ? 'odometerStart' : 'odometerEnd', fallback: readInt(vehicle, 'totalKm'))}',
    );
    final TextEditingController fuelCtrl = TextEditingController();
    final TextEditingController noteCtrl = TextEditingController();
    VerifiedPosition? pos;
    String? photoUri;

    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext dCtx, StateSetter setDState) => AlertDialog(
          title: Text(isStart ? 'Berangkat Trip (${readString(route, 'code')})' : 'Tiba Kembali di Gudang'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TextField(
                  controller: odoCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: isStart ? 'Odometer Berangkat (km)' : 'Odometer Tiba (km)',
                  ),
                ),
                if (!isStart) ...<Widget>[
                  const SizedBox(height: 8),
                  TextField(
                    controller: fuelCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'BBM Terpakai (Liter, Opsional)'),
                  ),
                ],
                const SizedBox(height: 8),
                TextField(
                  controller: noteCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Catatan (Opsional)'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          try {
                            final VerifiedPosition captured =
                                await ref.read(locationSecurityProvider).captureCurrentPosition();
                            setDState(() => pos = captured);
                          } catch (e) {
                            if (dCtx.mounted) ScaffoldMessenger.of(dCtx).showSnackBar(SnackBar(content: Text(e.toString())));
                          }
                        },
                        icon: const Icon(Icons.my_location, size: 16),
                        label: Text(pos == null ? 'GPS' : 'GPS OK'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final String? uri = await CameraEvidenceService().captureCompressedPhotoDataUri();
                          if (uri != null) setDState(() => photoUri = uri);
                        },
                        icon: const Icon(Icons.camera_alt_outlined, size: 16),
                        label: Text(photoUri == null ? 'Foto Odo (Wajib)' : 'Foto OK'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
            ElevatedButton(
              onPressed: () {
                if (pos == null || photoUri == null) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(content: Text('GPS dan Foto odometer/muatan wajib diambil.')),
                  );
                  return;
                }
                Navigator.of(ctx).pop(true);
              },
              child: Text(isStart ? 'Berangkat' : 'Konfirmasi Tiba'),
            ),
          ],
        ),
      ),
    );

    if (ok == true && pos != null && photoUri != null) {
      try {
        final DriverRepository repo = ref.read(driverRepositoryProvider);
        if (isStart) {
          await repo.startRoute(
            readString(route, 'id'),
            latitude: pos!.latitude,
            longitude: pos!.longitude,
            accuracy: pos!.accuracyMeters,
            observedAt: pos!.observedAt,
            photoUrl: photoUri!,
            odometer: int.tryParse(odoCtrl.text.trim()),
            note: noteCtrl.text,
          );
        } else {
          await repo.returnRoute(
            readString(route, 'id'),
            latitude: pos!.latitude,
            longitude: pos!.longitude,
            accuracy: pos!.accuracyMeters,
            observedAt: pos!.observedAt,
            photoUrl: photoUri!,
            odometer: int.tryParse(odoCtrl.text.trim()),
            fuelLiters: double.tryParse(fuelCtrl.text.trim()),
            note: noteCtrl.text,
          );
        }
        await _load();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    odoCtrl.dispose();
    fuelCtrl.dispose();
    noteCtrl.dispose();
  }

  Future<void> _pingRouteGps(String routeId) async {
    try {
      final VerifiedPosition pos =
          await ref.read(locationSecurityProvider).captureCurrentPosition();
      await ref.read(driverRepositoryProvider).pingRouteLocation(
            routeId,
            latitude: pos.latitude,
            longitude: pos.longitude,
            accuracy: pos.accuracyMeters,
            observedAt: pos.observedAt,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Lokasi GPS trip diperbarui.')),
        );
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _openActionSheet(Map<String, Object?> stop, {required bool isArriveOnly}) async {
    final bool? done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => DriverStopActionSheet(stop: stop, isArriveOnly: isArriveOnly),
    );
    if (done == true) {
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isArriveOnly ? 'Absen tiba tujuan tersimpan.' : 'Status serah terima tersimpan.'),
          ),
        );
      }
    }
  }

  bool _isFinalStopStatus(String status) =>
      status == 'DELIVERED' || status == 'REJECTED' || status == 'PARTIAL_REJECT';

  bool _isArrivedStop(Map<String, Object?> stop) {
    if (stop['arrivedAt'] != null) return true;
    final List<Map<String, Object?>> atts = asJsonList(stop['attendances']);
    return atts.any((Map<String, Object?> a) => readString(a, 'type') == 'IN');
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
          ShiftAttendanceCard(onShiftChanged: _load),
          const SizedBox(height: 12),
          SectionHeader(
            title: 'Tugas Pengiriman Supir',
            subtitle: 'Berangkat (START) → Tiba (IN) → Serah Terima (OUT) → Kembali (RETURN).',
            trailing: OutlinedButton.icon(
              onPressed: () => context.go('/driver/issues'),
              icon: const Icon(Icons.report_problem_outlined, size: 16),
              label: const Text('Kendala'),
            ),
          ),
          const SizedBox(height: 12),
          if (_routes.isEmpty)
            const EmptyStateView(title: 'Belum ada rute pengiriman aktif')
          else
            ..._routes.map((Map<String, Object?> route) {
              final String routeId = readString(route, 'id');
              final String routeStatus = readString(route, 'status', fallback: 'READY');
              final List<Map<String, Object?>> stops = asJsonList(route['stops']);
              final Map<String, Object?> vehicle = asJsonMap(route['vehicle']);
              final bool allStopsFinal = stops.isNotEmpty &&
                  stops.every((Map<String, Object?> s) => _isFinalStopStatus(readString(s, 'status')));
              final bool canReturn = route['returnedAt'] == null &&
                  (routeStatus == 'IN_TRANSIT' && allStopsFinal ||
                      routeStatus == 'COMPLETED' ||
                      routeStatus == 'PARTIAL');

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
                              readString(route, 'code', fallback: routeId),
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                            ),
                          ),
                          StatusBadge.fromStatus(routeStatus),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Armada: ${readString(vehicle, 'code', fallback: '-')} • ${readInt(route, 'totalCartons')} karton',
                        style: const TextStyle(fontSize: 12, color: AppTheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          if (routeStatus == 'READY')
                            ElevatedButton.icon(
                              onPressed: () => _startOrReturnRouteDialog(route, isStart: true),
                              icon: const Icon(Icons.play_arrow, size: 16),
                              label: const Text('Berangkat (START)'),
                            ),
                          if (routeStatus == 'IN_TRANSIT')
                            OutlinedButton.icon(
                              onPressed: () => _pingRouteGps(routeId),
                              icon: const Icon(Icons.my_location, size: 16),
                              label: const Text('Kirim GPS Trip'),
                            ),
                          if (canReturn)
                            ElevatedButton.icon(
                              onPressed: () => _startOrReturnRouteDialog(route, isStart: false),
                              icon: const Icon(Icons.home_work_outlined, size: 16),
                              label: const Text('Tiba Gudang (RETURN)'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (stops.isEmpty)
                        const Text('Belum ada titik stop.', style: TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant))
                      else
                        ...stops.map((Map<String, Object?> stop) {
                          final Map<String, Object?> outlet = asJsonMap(stop['outlet']);
                          final String outletName = readString(outlet, 'name', fallback: 'Outlet');
                          final String status = readString(stop, 'status', fallback: 'PENDING');
                          final double? lat = readDoubleOrNull(outlet, 'latitude');
                          final double? lng = readDoubleOrNull(outlet, 'longitude');
                          final bool isFinal = _isFinalStopStatus(status);
                          final bool arrived = _isArrivedStop(stop);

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
                                  '${readString(outlet, 'address', fallback: '-')} • ${readInt(stop, 'allocatedCartons')} karton',
                                  style: const TextStyle(fontSize: 12, color: AppTheme.onSurfaceVariant),
                                ),
                                if (!isFinal) ...<Widget>[
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: <Widget>[
                                      OutlinedButton.icon(
                                        onPressed: () => _navigateToStop(lat, lng),
                                        icon: const Icon(Icons.directions_outlined, size: 16),
                                        label: const Text('Navigasi'),
                                      ),
                                      if (routeStatus == 'IN_TRANSIT' && !arrived)
                                        ElevatedButton.icon(
                                          onPressed: () => _openActionSheet(stop, isArriveOnly: true),
                                          icon: const Icon(Icons.login, size: 16),
                                          label: const Text('Absen Tiba (IN)'),
                                        ),
                                      if (routeStatus == 'IN_TRANSIT' && arrived)
                                        ElevatedButton.icon(
                                          onPressed: () => _openActionSheet(stop, isArriveOnly: false),
                                          icon: const Icon(Icons.assignment_turned_in_outlined, size: 16),
                                          label: const Text('Serah Terima (OUT)'),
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
