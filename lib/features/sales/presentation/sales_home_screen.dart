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
import '../../../core/widgets/app_search_bar.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/status_badge.dart';
import '../../common/data/shared_ops_repository.dart';
import '../../common/presentation/shift_attendance_card.dart';
import '../data/sales_repository.dart';
import 'sales_checkin_sheet.dart';
import 'sales_orders_screen.dart';

class SalesHomeScreen extends ConsumerStatefulWidget {
  const SalesHomeScreen({super.key});

  @override
  ConsumerState<SalesHomeScreen> createState() => _SalesHomeScreenState();
}

class _SalesHomeScreenState extends ConsumerState<SalesHomeScreen> {
  bool _loading = true;
  String? _error;
  String _query = '';
  late final TextEditingController _searchCtrl;
  Map<String, Object?> _pjp = const <String, Object?>{};
  List<Map<String, Object?>> _stops = const <Map<String, Object?>>[];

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
      final Map<String, Object?> data = await ref.read(salesRepositoryProvider).getTodayPjp();
      if (mounted) {
        setState(() {
          _pjp = data;
          _stops = asJsonList(data['stops']);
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

  Future<void> _pingGps() async {
    try {
      final VerifiedPosition pos =
          await ref.read(locationSecurityProvider).captureCurrentPosition();
      await ref.read(sharedOpsRepositoryProvider).pingSalesLocation(
            latitude: pos.latitude,
            longitude: pos.longitude,
            accuracy: pos.accuracyMeters,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Posisi GPS live berhasil dikirim ke Supervisor.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _openOffPjpDialog() async {
    List<Map<String, Object?>> outlets = const <Map<String, Object?>>[];
    try {
      outlets = await ref.read(salesRepositoryProvider).getOutlets();
    } catch (_) {}
    if (!mounted) return;

    final List<SearchablePickerOption> outletOptions = outlets
        .map(
          (Map<String, Object?> o) => SearchablePickerOption(
            id: readString(o, 'id'),
            title: readString(o, 'name'),
            subtitle: readString(o, 'address'),
            trailing: readString(o, 'outletCode'),
          ),
        )
        .toList();

    String? selectedOutletId;
    final TextEditingController outletNameCtrl = TextEditingController();
    final TextEditingController addrCtrl = TextEditingController();
    final TextEditingController reasonCtrl = TextEditingController();
    VerifiedPosition? pos;
    String? photoUri;

    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext dCtx, StateSetter setDState) => AlertDialog(
          title: const Text('Kunjungan di Luar PJP (Off-PJP)'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (outletOptions.isNotEmpty) ...<Widget>[
                  OutlinedButton.icon(
                    onPressed: () async {
                      final SearchablePickerOption? picked = await showSearchablePickerSheet(
                        context: dCtx,
                        title: 'Pilih Outlet Master (Opsional)',
                        searchHint: 'Cari outlet...',
                        options: outletOptions,
                        selectedId: selectedOutletId,
                      );
                      if (picked != null) {
                        setDState(() {
                          selectedOutletId = picked.id;
                          outletNameCtrl.text = picked.title;
                          addrCtrl.text = picked.subtitle ?? '';
                        });
                      }
                    },
                    icon: const Icon(Icons.search, size: 16),
                    label: const Text('Pilih dari Master Outlet'),
                  ),
                  const SizedBox(height: 8),
                ],
                TextField(
                  controller: outletNameCtrl,
                  decoration: const InputDecoration(labelText: 'Nama Outlet (min. 2 karakter)'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: addrCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Alamat Outlet (min. 5 karakter)'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: reasonCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Alasan Kunjungan Off-PJP (min. 5 karakter)'),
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
                            if (dCtx.mounted) {
                              ScaffoldMessenger.of(dCtx).showSnackBar(SnackBar(content: Text(e.toString())));
                            }
                          }
                        },
                        icon: const Icon(Icons.gps_fixed, size: 16),
                        label: Text(pos == null ? 'GPS' : 'GPS OK'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final String? uri =
                              await CameraEvidenceService().captureCompressedPhotoDataUri();
                          if (uri != null) setDState(() => photoUri = uri);
                        },
                        icon: const Icon(Icons.camera_alt_outlined, size: 16),
                        label: Text(photoUri == null ? 'Foto' : 'Foto OK'),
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
                if (outletNameCtrl.text.trim().length < 2 ||
                    addrCtrl.text.trim().length < 5 ||
                    reasonCtrl.text.trim().length < 5 ||
                    pos == null) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(content: Text('Lengkapi nama, alamat, alasan (min. 5 kar), dan GPS.')),
                  );
                  return;
                }
                Navigator.of(ctx).pop(true);
              },
              child: const Text('Kirim'),
            ),
          ],
        ),
      ),
    );

    if (ok == true && pos != null) {
      try {
        await ref.read(salesRepositoryProvider).submitOffPjp(
              outletId: selectedOutletId,
              outletName: outletNameCtrl.text,
              address: addrCtrl.text,
              reason: reasonCtrl.text,
              latitude: pos!.latitude,
              longitude: pos!.longitude,
              accuracy: pos!.accuracyMeters,
              photoDataUri: photoUri,
            );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Kunjungan Off-PJP diajukan ke Supervisor.')),
          );
        }
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    outletNameCtrl.dispose();
    addrCtrl.dispose();
    reasonCtrl.dispose();
  }

  Future<void> _navigateToOutlet(double? lat, double? lng) async {
    if (lat == null || lng == null) return;
    final Uri? uri = InputValidators.buildGoogleMapsDirectionsUri(lat, lng);
    if (uri != null) await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _openCheckInSheet(Map<String, Object?> stop, bool isCheckOut) async {
    final Map<String, Object?> outlet = asJsonMap(stop['outlet']);
    final bool? done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SalesCheckInSheet(
        pjpStopId: readString(stop, 'id'),
        outletName: readString(outlet, 'name', fallback: 'Outlet'),
        isCheckOut: isCheckOut,
        targetLat: readDoubleOrNull(outlet, 'latitude'),
        targetLng: readDoubleOrNull(outlet, 'longitude'),
      ),
    );
    if (done == true) {
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(isCheckOut ? 'Check-out berhasil dicatat.' : 'Check-in berhasil dicatat.')),
        );
      }
    }
  }

  Future<void> _promptClosedOrUnlock(Map<String, Object?> stop, {required bool isUnlock}) async {
    final TextEditingController reasonCtrl = TextEditingController();
    final Map<String, Object?> outlet = asJsonMap(stop['outlet']);
    final String outletId = readString(outlet, 'id', fallback: readString(stop, 'outletId'));
    final String stopId = readString(stop, 'id');
    String unlockKind = 'BOTH';
    String? closedPhotoUri;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext dCtx, StateSetter setDState) => AlertDialog(
          title: Text(isUnlock ? 'Ajukan Buka Kunci Outlet' : 'Laporkan Toko Tutup'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (isUnlock) ...<Widget>[
                DropdownButtonFormField<String>(
                  initialValue: unlockKind,
                  decoration: const InputDecoration(labelText: 'Jenis Pembukaan Kunci'),
                  items: const <DropdownMenuItem<String>>[
                    DropdownMenuItem<String>(value: 'BOTH', child: Text('Geofence & Kunci Outlet')),
                    DropdownMenuItem<String>(value: 'GEOFENCE', child: Text('Bypass Geofence GPS')),
                    DropdownMenuItem<String>(value: 'OUTLET_LOCK', child: Text('Buka Kunci Order / Piutang')),
                  ],
                  onChanged: (String? v) {
                    if (v != null) setDState(() => unlockKind = v);
                  },
                ),
                const SizedBox(height: 10),
              ],
              TextField(
                controller: reasonCtrl,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: isUnlock
                      ? 'Alasan permohonan unlock (min. 3 karakter)'
                      : 'Alasan toko tutup (min. 5 karakter)',
                ),
              ),
              if (!isUnlock) ...<Widget>[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    final String? uri =
                        await CameraEvidenceService().captureCompressedPhotoDataUri();
                    if (uri != null) setDState(() => closedPhotoUri = uri);
                  },
                  icon: const Icon(Icons.camera_alt_outlined, size: 16),
                  label: Text(closedPhotoUri == null ? 'Foto Toko Tutup (Opsional)' : 'Foto OK'),
                ),
              ],
            ],
          ),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
            ElevatedButton(
              onPressed: () {
                final int minLen = isUnlock ? 3 : 5;
                if (reasonCtrl.text.trim().length < minLen) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(content: Text('Alasan minimal $minLen karakter.')),
                  );
                  return;
                }
                Navigator.of(ctx).pop(true);
              },
              child: const Text('Kirim'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      try {
        final SalesRepository repo = ref.read(salesRepositoryProvider);
        if (isUnlock) {
          await repo.requestUnlock(outletId: outletId, reason: reasonCtrl.text, kind: unlockKind);
        } else {
          await repo.reportClosedStore(
            pjpStopId: stopId,
            reason: reasonCtrl.text,
            photoDataUri: closedPhotoUri,
          );
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Permintaan berhasil dikirim ke Supervisor.')),
          );
        }
        await _load();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    reasonCtrl.dispose();
  }

  bool _isStopCheckedIn(Map<String, Object?> stop, String status) {
    final Map<String, Object?> visitSession = asJsonMap(stop['visitSession']);
    final String sessionState = readString(visitSession, 'state').toUpperCase();
    if (sessionState == 'ACTIVE') return true;
    final List<Map<String, Object?>> atts = asJsonList(stop['attendances']);
    final bool hasIn = atts.any((Map<String, Object?> a) => readString(a, 'type') == 'IN');
    final bool hasOut = atts.any((Map<String, Object?> a) => readString(a, 'type') == 'OUT');
    return hasIn && !hasOut && status == 'PENDING';
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingStateView(message: 'Memuat jadwal PJP hari ini...');
    if (_error != null) return ErrorStateView(message: _error!, onRetry: _load);

    final int completed =
        _stops.where((Map<String, Object?> s) => readString(s, 'status') == 'VISITED').length;

    final List<Map<String, Object?>> filteredStops = _stops.where((Map<String, Object?> stop) {
      final Map<String, Object?> outlet = asJsonMap(stop['outlet']);
      return matchesSearchQuery(_query, <String>[
        readString(outlet, 'name'),
        readString(outlet, 'outletCode'),
        readString(outlet, 'address'),
        readString(stop, 'status'),
      ]);
    }).toList();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: <Widget>[
          ShiftAttendanceCard(onShiftChanged: _load),
          const SizedBox(height: 10),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Text(
                            'Target Kunjungan PJP Hari Ini',
                            style: TextStyle(fontSize: 13, color: AppTheme.onSurfaceVariant),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '$completed / ${_stops.length} Outlet Dikunjungi',
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                    StatusBadge.fromStatus(readString(_pjp, 'status', fallback: 'SCHEDULED')),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    OutlinedButton.icon(
                      onPressed: _pingGps,
                      icon: const Icon(Icons.my_location, size: 16),
                      label: const Text('Kirim GPS Live'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _openOffPjpDialog,
                      icon: const Icon(Icons.add_location_alt_outlined, size: 16),
                      label: const Text('Kunjungan Off-PJP'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => context.go('/sales/follow-up'),
                      icon: const Icon(Icons.fact_check_outlined, size: 16),
                      label: const Text('Tindak Lanjut'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const SectionHeader(
            title: 'Daftar Rute Kunjungan',
            subtitle: 'Mulai shift, check-in/out GPS non-mock, dan catat order di stop.',
          ),
          const SizedBox(height: 8),
          AppSearchBar(
            controller: _searchCtrl,
            hintText: 'Cari outlet PJP...',
            countLabel: _query.trim().isNotEmpty
                ? 'Menampilkan ${filteredStops.length} dari ${_stops.length} stop'
                : null,
            onChanged: (String v) => setState(() => _query = v),
          ),
          const SizedBox(height: 10),
          if (_stops.isEmpty)
            const EmptyStateView(
              title: 'Belum ada jadwal PJP hari ini',
              subtitle: 'Hubungi Supervisor bila jadwal cluster belum diterbitkan.',
            )
          else if (filteredStops.isEmpty)
            const EmptyStateView(title: 'Outlet tidak ditemukan pada PJP hari ini')
          else
            ...filteredStops.map((Map<String, Object?> stop) {
              final Map<String, Object?> outlet = asJsonMap(stop['outlet']);
              final String status = readString(stop, 'status', fallback: 'PENDING');
              final bool validationOnly = readBool(stop, 'validationOnly');
              final bool isCheckedIn = _isStopCheckedIn(stop, status);
              final bool isDone =
                  status == 'VISITED' || status == 'SKIPPED' || status == 'CLOSED_REPORTED';
              final double? lat = readDoubleOrNull(outlet, 'latitude');
              final double? lng = readDoubleOrNull(outlet, 'longitude');
              final String lockStatus = readString(outlet, 'lockStatus', fallback: 'NORMAL');

              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          CircleAvatar(
                            radius: 14,
                            backgroundColor: AppTheme.primary,
                            child: Text(
                              '${readInt(stop, 'sequence', fallback: 1)}',
                              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              readString(outlet, 'name', fallback: 'Outlet'),
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                            ),
                          ),
                          StatusBadge.fromStatus(isCheckedIn ? 'IN_PROGRESS' : status),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        readString(outlet, 'address', fallback: '-'),
                        style: const TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant),
                      ),
                      if (lockStatus == 'LOCKED' || validationOnly) ...<Widget>[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          children: <Widget>[
                            if (lockStatus == 'LOCKED')
                              const StatusBadge(label: 'OUTLET TERKUNCI', tone: BadgeTone.warning),
                            if (validationOnly)
                              const StatusBadge(label: 'TUGAS VALIDASI', tone: BadgeTone.primary),
                          ],
                        ),
                      ],
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          if (validationOnly)
                            ElevatedButton.icon(
                              onPressed: () => context.go('/sales/follow-up'),
                              icon: const Icon(Icons.verified_outlined, size: 16),
                              label: const Text('Buka Validasi Lapangan'),
                            )
                          else if (!isDone) ...<Widget>[
                            ElevatedButton.icon(
                              onPressed: () => _openCheckInSheet(stop, isCheckedIn),
                              icon: Icon(isCheckedIn ? Icons.logout : Icons.login, size: 16),
                              label: Text(isCheckedIn ? 'Check-Out' : 'Check-In'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () async {
                                final bool created = await showCreateSalesOrderDialog(
                                  context: context,
                                  ref: ref,
                                  initialPjpStopId: readString(stop, 'id'),
                                );
                                if (created) await _load();
                              },
                              icon: const Icon(Icons.shopping_bag_outlined, size: 16),
                              label: const Text('Order'),
                            ),
                            OutlinedButton(
                              onPressed: () => _promptClosedOrUnlock(stop, isUnlock: false),
                              child: const Text('Toko Tutup'),
                            ),
                            OutlinedButton(
                              onPressed: () => _promptClosedOrUnlock(stop, isUnlock: true),
                              child: const Text('Unlock'),
                            ),
                          ],
                          if (lat != null && lng != null)
                            OutlinedButton.icon(
                              onPressed: () => _navigateToOutlet(lat, lng),
                              icon: const Icon(Icons.directions_outlined, size: 16),
                              label: const Text('Peta'),
                            ),
                        ],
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
