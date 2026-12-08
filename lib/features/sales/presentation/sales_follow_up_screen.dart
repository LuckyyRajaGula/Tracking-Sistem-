import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';
import '../../../core/network/api_client.dart';
import '../../../core/security/camera_evidence_service.dart';
import '../../../core/security/location_security_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/json_helpers.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/status_badge.dart';
import '../../common/data/shared_ops_repository.dart';

class SalesFollowUpScreen extends ConsumerStatefulWidget {
  const SalesFollowUpScreen({super.key});

  @override
  ConsumerState<SalesFollowUpScreen> createState() => _SalesFollowUpScreenState();
}

class _SalesFollowUpScreenState extends ConsumerState<SalesFollowUpScreen> {
  static const Uuid _uuid = Uuid();
  bool _loading = true;
  String? _error;
  List<Map<String, Object?>> _followUps = const <Map<String, Object?>>[];
  List<Map<String, Object?>> _fieldTasks = const <Map<String, Object?>>[];
  List<Map<String, Object?>> _exceptions = const <Map<String, Object?>>[];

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
      final SharedOpsRepository ops = ref.read(sharedOpsRepositoryProvider);
      final List<List<Map<String, Object?>>> res = await Future.wait(<Future<List<Map<String, Object?>>>>[
        ops.getFollowUps(status: 'ALL'),
        ops.getFieldTasks(),
        ops.getMyExceptions(),
      ]);
      if (mounted) {
        setState(() {
          _followUps = res[0];
          _fieldTasks = res[1];
          _exceptions = res[2];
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

  Future<void> _submitFollowUpDialog(Map<String, Object?> row) async {
    final TextEditingController noteCtrl = TextEditingController();
    String? photoUri;
    VerifiedPosition? pos;

    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext dCtx, StateSetter setDState) => AlertDialog(
          title: Text('Kirim Hasil: ${readString(row, 'outletName', fallback: 'Tindak Lanjut')}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(
                controller: noteCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Catatan penyelesaian'),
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
                      icon: const Icon(Icons.gps_fixed, size: 16),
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
                      label: Text(photoUri == null ? 'Foto' : 'Foto OK'),
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
            ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Kirim')),
          ],
        ),
      ),
    );

    if (ok == true) {
      try {
        await ref.read(sharedOpsRepositoryProvider).submitFollowUp(
          readString(row, 'id'),
          <String, Object?>{
            'note': noteCtrl.text.trim(),
            'evidence': 'Dikirim dari aplikasi mobile',
            'photoUrl': ?photoUri,
            'latitude': ?pos?.latitude,
            'longitude': ?pos?.longitude,
            'accuracy': ?pos?.accuracyMeters,
            'observedAt': DateTime.now().toUtc().toIso8601String(),
          },
        );
        await _load();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    noteCtrl.dispose();
  }

  Future<void> _submitFieldTaskDialog(Map<String, Object?> task) async {
    final Map<String, Object?> rev = asJsonMap(task['review']);
    final Map<String, Object?> outlet = asJsonMap(rev['outlet']);
    String outcome = 'FOUND';
    final TextEditingController nameCtrl = TextEditingController(text: readString(outlet, 'name'));
    final TextEditingController addrCtrl = TextEditingController(text: readString(outlet, 'address'));
    final TextEditingController noteCtrl = TextEditingController();
    VerifiedPosition? pos;
    String? photoUri;

    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext dCtx, StateSetter setDState) => AlertDialog(
          title: const Text('Kirim Hasil Validasi Lapangan'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                DropdownButtonFormField<String>(
                  initialValue: outcome,
                  decoration: const InputDecoration(labelText: 'Temuan Lapangan'),
                  items: const <DropdownMenuItem<String>>[
                    DropdownMenuItem<String>(value: 'FOUND', child: Text('FOUND (Toko Ditemukan & Aktif)')),
                    DropdownMenuItem<String>(value: 'MOVED', child: Text('MOVED (Pindah Lokasi)')),
                    DropdownMenuItem<String>(value: 'CLOSED', child: Text('CLOSED (Tutup Permanen)')),
                    DropdownMenuItem<String>(value: 'NOT_FOUND', child: Text('NOT_FOUND (Tidak Ditemukan)')),
                  ],
                  onChanged: (String? v) {
                    if (v != null) setDState(() => outcome = v);
                  },
                ),
                const SizedBox(height: 8),
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nama Papan Toko')),
                const SizedBox(height: 8),
                TextField(controller: addrCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Alamat Aktual')),
                const SizedBox(height: 8),
                TextField(
                  controller: noteCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Catatan Lapangan (min. 10 karakter)'),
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
                        icon: const Icon(Icons.gps_fixed, size: 16),
                        label: Text(pos == null ? 'GPS (Wajib)' : 'GPS OK'),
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
                if (noteCtrl.text.trim().length < 10 || pos == null) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(content: Text('Isi catatan minimal 10 karakter dan ambil GPS.')),
                  );
                  return;
                }
                Navigator.of(ctx).pop(true);
              },
              child: const Text('Kirim Bukti'),
            ),
          ],
        ),
      ),
    );

    if (ok == true && pos != null) {
      try {
        await ref.read(sharedOpsRepositoryProvider).actOnFieldTask(
          readString(task, 'id'),
          <String, Object?>{
            'action': 'SUBMIT',
            'revision': readInt(task, 'revision', fallback: 1),
            'evidence': <String, Object?>{
              'requestId': _uuid.v4(),
              'outcome': outcome,
              'name': nameCtrl.text.trim(),
              'address': addrCtrl.text.trim(),
              'note': noteCtrl.text.trim(),
              'latitude': pos!.latitude,
              'longitude': pos!.longitude,
              'accuracyMeters': pos!.accuracyMeters,
              'capturedAt': pos!.observedAt.toIso8601String(),
              'photo': ?photoUri,
            },
          },
        );
        await _load();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    nameCtrl.dispose();
    addrCtrl.dispose();
    noteCtrl.dispose();
  }

  Future<void> _clarifyExceptionDialog(Map<String, Object?> ex) async {
    final TextEditingController noteCtrl = TextEditingController();
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Klarifikasi Pengecualian'),
        content: TextField(
          controller: noteCtrl,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Penjelasan / Klarifikasi'),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
          ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Kirim')),
        ],
      ),
    );
    if (ok == true && noteCtrl.text.trim().isNotEmpty) {
      try {
        await ref.read(sharedOpsRepositoryProvider).clarifyException(
          readString(ex, 'id'),
          <String, Object?>{'clarification': noteCtrl.text.trim()},
        );
        await _load();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    noteCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingStateView(message: 'Memuat tindak lanjut...');
    if (_error != null) return ErrorStateView(message: _error!, onRetry: _load);

    return DefaultTabController(
      length: 3,
      child: Column(
        children: <Widget>[
          TabBar(
            tabs: <Tab>[
              Tab(text: 'Tindak Lanjut (${_followUps.length})'),
              Tab(text: 'Validasi Toko (${_fieldTasks.length})'),
              Tab(text: 'Pengecualian (${_exceptions.length})'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: <Widget>[
                RefreshIndicator(
                  onRefresh: _load,
                  child: _followUps.isEmpty
                      ? const EmptyStateView(title: 'Tidak ada tugas tindak lanjut')
                      : ListView.separated(
                          padding: const EdgeInsets.all(14),
                          itemCount: _followUps.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (BuildContext ctx, int idx) {
                            final Map<String, Object?> row = _followUps[idx];
                            final Map<String, Object?> fu = asJsonMap(row['followUp']);
                            final String status = readString(fu, 'status', fallback: 'OPEN');
                            return AppCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Row(
                                    children: <Widget>[
                                      Expanded(
                                        child: Text(
                                          readString(row, 'outletName', fallback: 'Outlet'),
                                          style: const TextStyle(fontWeight: FontWeight.w700),
                                        ),
                                      ),
                                      StatusBadge.fromStatus(status),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    readString(fu, 'note', fallback: '-'),
                                    style: const TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant),
                                  ),
                                  if (status == 'OPEN' || status == 'RETURNED') ...<Widget>[
                                    const SizedBox(height: 8),
                                    ElevatedButton(
                                      onPressed: () => _submitFollowUpDialog(row),
                                      child: const Text('Kirim Hasil'),
                                    ),
                                  ],
                                ],
                              ),
                            );
                          },
                        ),
                ),
                RefreshIndicator(
                  onRefresh: _load,
                  child: _fieldTasks.isEmpty
                      ? const EmptyStateView(title: 'Tidak ada tugas validasi toko')
                      : ListView.separated(
                          padding: const EdgeInsets.all(14),
                          itemCount: _fieldTasks.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (BuildContext ctx, int idx) {
                            final Map<String, Object?> t = _fieldTasks[idx];
                            final Map<String, Object?> rev = asJsonMap(t['review']);
                            final Map<String, Object?> outlet = asJsonMap(rev['outlet']);
                            final String status = readString(t, 'status', fallback: 'OPEN');
                            return AppCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Row(
                                    children: <Widget>[
                                      Expanded(
                                        child: Text(
                                          readString(outlet, 'name', fallback: 'Outlet'),
                                          style: const TextStyle(fontWeight: FontWeight.w700),
                                        ),
                                      ),
                                      StatusBadge.fromStatus(status),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    readString(t, 'instructions', fallback: '-'),
                                    style: const TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant),
                                  ),
                                  if (status == 'OPEN' || status == 'RETURNED') ...<Widget>[
                                    const SizedBox(height: 8),
                                    ElevatedButton(
                                      onPressed: () => _submitFieldTaskDialog(t),
                                      child: const Text('Isi Validasi Lapangan'),
                                    ),
                                  ],
                                ],
                              ),
                            );
                          },
                        ),
                ),
                RefreshIndicator(
                  onRefresh: _load,
                  child: _exceptions.isEmpty
                      ? const EmptyStateView(title: 'Tidak ada catatan pengecualian')
                      : ListView.separated(
                          padding: const EdgeInsets.all(14),
                          itemCount: _exceptions.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (BuildContext ctx, int idx) {
                            final Map<String, Object?> ex = _exceptions[idx];
                            final Map<String, Object?> details = asJsonMap(ex['details']);
                            final String status = readString(ex, 'status', fallback: 'OPEN');
                            return AppCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Row(
                                    children: <Widget>[
                                      Expanded(
                                        child: Text(
                                          readString(details, 'outletName', fallback: readString(ex, 'kind')),
                                          style: const TextStyle(fontWeight: FontWeight.w700),
                                        ),
                                      ),
                                      StatusBadge.fromStatus(status),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    readString(details, 'note', fallback: readString(ex, 'kind')),
                                    style: const TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant),
                                  ),
                                  if (status == 'OPEN') ...<Widget>[
                                    const SizedBox(height: 8),
                                    OutlinedButton(
                                      onPressed: () => _clarifyExceptionDialog(ex),
                                      child: const Text('Kirim Klarifikasi'),
                                    ),
                                  ],
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
