import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/json_helpers.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/status_badge.dart';
import '../data/sales_repository.dart';
import 'sales_checkin_sheet.dart';

class SalesHomeScreen extends ConsumerStatefulWidget {
  const SalesHomeScreen({super.key});

  @override
  ConsumerState<SalesHomeScreen> createState() => _SalesHomeScreenState();
}

class _SalesHomeScreenState extends ConsumerState<SalesHomeScreen> {
  bool _loading = true;
  String? _error;
  Map<String, Object?> _pjp = const <String, Object?>{};
  List<Map<String, Object?>> _stops = const <Map<String, Object?>>[];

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
    final String pjpId = readString(_pjp, 'id');
    final String stopId = readString(stop, 'id');

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(isUnlock ? 'Ajukan Buka Kunci Outlet' : 'Laporkan Toko Tutup'),
        content: TextField(
          controller: reasonCtrl,
          maxLines: 3,
          decoration: InputDecoration(
            labelText: isUnlock ? 'Alasan permohonan unlock' : 'Alasan toko tutup',
          ),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
          ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Kirim')),
        ],
      ),
    );

    if (confirmed == true && reasonCtrl.text.trim().isNotEmpty) {
      try {
        final SalesRepository repo = ref.read(salesRepositoryProvider);
        if (isUnlock) {
          await repo.requestUnlock(outletId: outletId, reason: reasonCtrl.text);
        } else {
          await repo.reportClosedStore(pjpId: pjpId, pjpStopId: stopId, reason: reasonCtrl.text);
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Permintaan berhasil dikirim ke Supervisor.')),
          );
        }
        await _load();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
        }
      }
    }
    reasonCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingStateView(message: 'Memuat jadwal PJP hari ini...');
    if (_error != null) return ErrorStateView(message: _error!, onRetry: _load);

    final int completed = _stops.where((Map<String, Object?> s) => readString(s, 'status') == 'VISITED').length;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: <Widget>[
          AppCard(
            child: Row(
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
                StatusBadge.fromStatus(readString(_pjp, 'status', fallback: 'ACTIVE')),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const SectionHeader(
            title: 'Daftar Rute Kunjungan',
            subtitle: 'Check-in & Check-out wajib menggunakan GPS non-mock.',
          ),
          const SizedBox(height: 10),
          if (_stops.isEmpty)
            const EmptyStateView(
              title: 'Belum ada jadwal PJP hari ini',
              subtitle: 'Hubungi Supervisor bila jadwal cluster belum diaktifkan.',
            )
          else
            ..._stops.map((Map<String, Object?> stop) {
              final Map<String, Object?> outlet = asJsonMap(stop['outlet']);
              final String status = readString(stop, 'status', fallback: 'PENDING');
              final bool isCheckedIn = status == 'CHECKED_IN' || status == 'IN_PROGRESS';
              final bool isDone = status == 'VISITED' || status == 'SKIPPED';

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
                          StatusBadge.fromStatus(status),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        readString(outlet, 'address', fallback: '-'),
                        style: const TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant),
                      ),
                      if (!isDone) ...<Widget>[
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: <Widget>[
                            ElevatedButton.icon(
                              onPressed: () => _openCheckInSheet(stop, isCheckedIn),
                              icon: Icon(isCheckedIn ? Icons.logout : Icons.login, size: 16),
                              label: Text(isCheckedIn ? 'Check-Out' : 'Check-In'),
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
