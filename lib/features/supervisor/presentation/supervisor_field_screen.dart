import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/network/api_client.dart';
import '../../../core/security/camera_evidence_service.dart';
import '../../../core/security/location_security_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/json_helpers.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_search_bar.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/status_badge.dart';
import '../../common/data/shared_ops_repository.dart';
import '../../common/presentation/shift_attendance_card.dart';
import '../data/supervisor_repository.dart';

class SupervisorFieldScreen extends ConsumerStatefulWidget {
  const SupervisorFieldScreen({super.key});

  @override
  ConsumerState<SupervisorFieldScreen> createState() => _SupervisorFieldScreenState();
}

class _SupervisorFieldScreenState extends ConsumerState<SupervisorFieldScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, Object?>> _followUps = const <Map<String, Object?>>[];
  List<Map<String, Object?>> _outlets = const <Map<String, Object?>>[];
  List<Map<String, Object?>> _salesUsers = const <Map<String, Object?>>[];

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
      final SupervisorRepository spv = ref.read(supervisorRepositoryProvider);
      final List<Object> res = await Future.wait(<Future<Object>>[
        ops.getFollowUps(status: 'ALL'),
        ops.getOutlets(),
        spv.getTeams(),
      ]);
      final Map<String, Object?> teams = res[2] as Map<String, Object?>;
      if (mounted) {
        setState(() {
          _followUps = res[0] as List<Map<String, Object?>>;
          _outlets = res[1] as List<Map<String, Object?>>;
          _salesUsers = asJsonList(teams['sales']);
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

  Future<void> _openAuditDialog() async {
    String visitMode = 'PRIORITY_AUDIT';
    String selectedOutletName = _outlets.isNotEmpty ? readString(_outlets.first, 'name') : 'Gerai Lapangan';
    final TextEditingController notesCtrl = TextEditingController();
    final TextEditingController followUpNoteCtrl = TextEditingController();
    String? followUpOwnerId = _salesUsers.isNotEmpty ? readString(_salesUsers.first, 'id') : null;
    bool assignFollowUp = false;
    final Map<String, bool> checklist = <String, bool>{
      'stockAvailability': true,
      'priceCompliance': true,
      'posmDisplay': true,
      'salesGreeting': true,
    };
    VerifiedPosition? pos;
    String? photoUri;

    final List<SearchablePickerOption> outletOptions = _outlets
        .map(
          (Map<String, Object?> o) => SearchablePickerOption(
            id: readString(o, 'id'),
            title: readString(o, 'name'),
            subtitle: readString(o, 'address'),
            trailing: readString(o, 'outletCode'),
          ),
        )
        .toList();

    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext dCtx, StateSetter setDState) => AlertDialog(
          title: const Text('Catat Supervisi / Audit Lapangan'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                DropdownButtonFormField<String>(
                  initialValue: visitMode,
                  decoration: const InputDecoration(labelText: 'Mode Supervisi'),
                  items: const <DropdownMenuItem<String>>[
                    DropdownMenuItem<String>(value: 'PRIORITY_AUDIT', child: Text('Audit Prioritas')),
                    DropdownMenuItem<String>(value: 'JOINT_VISIT', child: Text('Kunjungan Bersama Sales')),
                    DropdownMenuItem<String>(value: 'OPENING_INSPECTION', child: Text('Inspeksi Toko Baru')),
                  ],
                  onChanged: (String? v) {
                    if (v != null) setDState(() => visitMode = v);
                  },
                ),
                const SizedBox(height: 8),
                if (outletOptions.isNotEmpty)
                  InkWell(
                    onTap: () async {
                      final SearchablePickerOption? picked = await showSearchablePickerSheet(
                        context: dCtx,
                        title: 'Pilih Outlet Audit',
                        searchHint: 'Cari nama atau kode outlet...',
                        options: outletOptions,
                      );
                      if (picked != null) setDState(() => selectedOutletName = picked.title);
                    },
                    child: InputDecorator(
                      decoration: const InputDecoration(labelText: 'Outlet', suffixIcon: Icon(Icons.search)),
                      child: Text(selectedOutletName, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                const SizedBox(height: 8),
                SwitchListTile(
                  dense: true,
                  title: const Text('Ketersediaan produk katalog'),
                  value: checklist['stockAvailability']!,
                  onChanged: (bool v) => setDState(() => checklist['stockAvailability'] = v),
                ),
                SwitchListTile(
                  dense: true,
                  title: const Text('Kesesuaian harga jual'),
                  value: checklist['priceCompliance']!,
                  onChanged: (bool v) => setDState(() => checklist['priceCompliance'] = v),
                ),
                SwitchListTile(
                  dense: true,
                  title: const Text('Pajangan produk / POSM rapi'),
                  value: checklist['posmDisplay']!,
                  onChanged: (bool v) => setDState(() => checklist['posmDisplay'] = v),
                ),
                SwitchListTile(
                  dense: true,
                  title: const Text('Hubungan Sales dengan pemilik baik'),
                  value: checklist['salesGreeting']!,
                  onChanged: (bool v) => setDState(() => checklist['salesGreeting'] = v),
                ),
                TextField(
                  controller: notesCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Catatan Temuan Supervisi'),
                ),
                if (_salesUsers.isNotEmpty) ...<Widget>[
                  SwitchListTile(
                    dense: true,
                    title: const Text('Berikan Tugas Tindak Lanjut ke Sales'),
                    value: assignFollowUp,
                    onChanged: (bool v) => setDState(() => assignFollowUp = v),
                  ),
                  if (assignFollowUp) ...<Widget>[
                    DropdownButtonFormField<String>(
                      initialValue: followUpOwnerId,
                      decoration: const InputDecoration(labelText: 'Salesman Pelaksana'),
                      items: _salesUsers
                          .map(
                            (Map<String, Object?> u) => DropdownMenuItem<String>(
                              value: readString(u, 'id'),
                              child: Text(readString(u, 'name')),
                            ),
                          )
                          .toList(),
                      onChanged: (String? v) {
                        if (v != null) setDState(() => followUpOwnerId = v);
                      },
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: followUpNoteCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(labelText: 'Instruksi Tindak Lanjut'),
                    ),
                  ],
                ],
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
          ),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
            ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Simpan Audit')),
          ],
        ),
      ),
    );

    if (ok == true) {
      try {
        final DateTime tomorrow = DateTime.now().add(const Duration(days: 1));
        final String due =
            '${tomorrow.year}-${tomorrow.month.toString().padLeft(2, '0')}-${tomorrow.day.toString().padLeft(2, '0')}';
        await ref.read(sharedOpsRepositoryProvider).submitStaffAttendance(<String, Object?>{
          'action': 'AUDIT',
          'visitMode': visitMode,
          'outletName': selectedOutletName,
          'notes': notesCtrl.text.trim(),
          'checklist': checklist,
          'observedAt': DateTime.now().toUtc().toIso8601String(),
          'latitude': ?pos?.latitude,
          'longitude': ?pos?.longitude,
          'accuracy': ?pos?.accuracyMeters,
          'photoUrl': ?photoUri,
          if (assignFollowUp && followUpOwnerId != null)
            'followUp': <String, Object?>{
              'ownerId': followUpOwnerId,
              'dueDate': due,
              'note': followUpNoteCtrl.text.trim().isEmpty
                  ? 'Tindak lanjuti catatan audit di gerai.'
                  : followUpNoteCtrl.text.trim(),
            },
        });
        await _load();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Audit lapangan berhasil disimpan.')),
          );
        }
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    notesCtrl.dispose();
    followUpNoteCtrl.dispose();
  }

  Future<void> _reviewFollowUp(Map<String, Object?> row, String decision) async {
    final Map<String, Object?> fu = asJsonMap(row['followUp']);
    final Map<String, Object?> sub = asJsonMap(fu['submission']);
    final String subId = readString(sub, 'id');
    final TextEditingController noteCtrl = TextEditingController(
      text: decision == 'ACCEPT' ? 'Hasil tindak lanjut diterima.' : '',
    );
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(decision == 'ACCEPT' ? 'Terima Tindak Lanjut' : 'Kembalikan ke Sales'),
        content: TextField(controller: noteCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Catatan Review')),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
          ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Kirim')),
        ],
      ),
    );
    if (ok == true) {
      try {
        await ref.read(sharedOpsRepositoryProvider).reviewFollowUp(
              readString(row, 'id'),
              decision: decision,
              note: noteCtrl.text,
              submissionId: subId,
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
    if (_loading) return const LoadingStateView(message: 'Memuat data supervisi lapangan...');
    if (_error != null) return ErrorStateView(message: _error!, onRetry: _load);

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: <Widget>[
          ShiftAttendanceCard(onShiftChanged: _load),
          const SizedBox(height: 12),
          SectionHeader(
            title: 'Supervisi & Audit Lapangan',
            subtitle: 'Catat inspeksi gerai & pantau penyelesaian tindak lanjut sales.',
            trailing: AppButton(
              label: 'Catat Audit',
              icon: Icons.add_task_outlined,
              onPressed: _openAuditDialog,
            ),
          ),
          const SizedBox(height: 12),
          if (_followUps.isEmpty)
            const EmptyStateView(title: 'Belum ada tugas tindak lanjut supervisi')
          else
            ..._followUps.map((Map<String, Object?> row) {
              final Map<String, Object?> fu = asJsonMap(row['followUp']);
              final String status = readString(fu, 'status', fallback: 'OPEN');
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
                      if (status == 'SUBMITTED') ...<Widget>[
                        const SizedBox(height: 8),
                        Row(
                          children: <Widget>[
                            ElevatedButton(
                              onPressed: () => _reviewFollowUp(row, 'ACCEPT'),
                              child: const Text('Terima'),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton(
                              onPressed: () => _reviewFollowUp(row, 'RETURN'),
                              child: const Text('Kembalikan'),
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
