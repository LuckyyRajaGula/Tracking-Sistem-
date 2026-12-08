import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/security/camera_evidence_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/json_helpers.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_search_bar.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/status_badge.dart';
import '../data/shared_ops_repository.dart';

class VehiclesScreen extends ConsumerStatefulWidget {
  const VehiclesScreen({super.key, this.canCreate = false});

  final bool canCreate;

  @override
  ConsumerState<VehiclesScreen> createState() => _VehiclesScreenState();
}

class _VehiclesScreenState extends ConsumerState<VehiclesScreen> {
  bool _loading = true;
  String? _error;
  String _query = '';
  late final TextEditingController _searchCtrl;
  List<Map<String, Object?>> _vehicles = const <Map<String, Object?>>[];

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
          await ref.read(sharedOpsRepositoryProvider).getVehicles();
      if (mounted) {
        setState(() {
          _vehicles = list;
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

  Future<void> _updateConditionDialog(Map<String, Object?> vehicle) async {
    String cond = readString(vehicle, 'condition', fallback: 'AVAILABLE');
    final TextEditingController noteCtrl = TextEditingController();
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext dCtx, StateSetter setDState) => AlertDialog(
          title: Text('Kondisi ${readString(vehicle, 'code')}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              DropdownButtonFormField<String>(
                initialValue: cond,
                decoration: const InputDecoration(labelText: 'Kondisi Armada'),
                items: const <DropdownMenuItem<String>>[
                  DropdownMenuItem<String>(value: 'AVAILABLE', child: Text('AVAILABLE (Siap Pakai)')),
                  DropdownMenuItem<String>(value: 'IN_SERVICE', child: Text('IN_SERVICE (Sedang Servis)')),
                  DropdownMenuItem<String>(value: 'BROKEN', child: Text('BROKEN (Rusak)')),
                ],
                onChanged: (String? v) {
                  if (v != null) setDState(() => cond = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noteCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Catatan kondisi'),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
            ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Simpan')),
          ],
        ),
      ),
    );
    if (ok == true) {
      try {
        await ref.read(sharedOpsRepositoryProvider).updateVehicleCondition(
              readString(vehicle, 'id'),
              cond,
              noteCtrl.text.trim().isEmpty ? 'Pembaruan status armada.' : noteCtrl.text.trim(),
            );
        await _load();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    noteCtrl.dispose();
  }

  Future<void> _addMaintenanceDialog(Map<String, Object?> vehicle) async {
    final TextEditingController workshopCtrl = TextEditingController();
    final TextEditingController odoCtrl = TextEditingController(
      text: '${readInt(vehicle, 'totalKm', fallback: 0)}',
    );
    final TextEditingController costCtrl = TextEditingController(text: '0');
    final TextEditingController notesCtrl = TextEditingController();
    String serviceType = 'ROUTINE_SERVICE';
    String? receiptUri;

    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext dCtx, StateSetter setDState) => AlertDialog(
          title: Text('Catat Servis ${readString(vehicle, 'code')}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                DropdownButtonFormField<String>(
                  initialValue: serviceType,
                  decoration: const InputDecoration(labelText: 'Jenis Servis'),
                  items: const <DropdownMenuItem<String>>[
                    DropdownMenuItem<String>(value: 'ROUTINE_SERVICE', child: Text('Servis Berkala')),
                    DropdownMenuItem<String>(value: 'OIL_CHANGE', child: Text('Ganti Oli')),
                    DropdownMenuItem<String>(value: 'REPAIR', child: Text('Perbaikan')),
                    DropdownMenuItem<String>(value: 'REFRIGERATION_CHECK', child: Text('Cek Pendingin/Thermo')),
                  ],
                  onChanged: (String? v) {
                    if (v != null) setDState(() => serviceType = v);
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: workshopCtrl,
                  decoration: const InputDecoration(labelText: 'Nama Bengkel'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: odoCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Odometer (km)'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: costCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Biaya (Rp)'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: notesCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Keterangan servis'),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    final String? uri = await CameraEvidenceService().captureCompressedPhotoDataUri();
                    if (uri != null) setDState(() => receiptUri = uri);
                  },
                  icon: const Icon(Icons.receipt_long_outlined, size: 16),
                  label: Text(receiptUri == null ? 'Foto Nota Servis (Wajib)' : 'Foto Nota Siap'),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
            ElevatedButton(
              onPressed: () {
                if (receiptUri == null) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(content: Text('Ambil foto nota servis terlebih dahulu.')),
                  );
                  return;
                }
                Navigator.of(ctx).pop(true);
              },
              child: const Text('Simpan Servis'),
            ),
          ],
        ),
      ),
    );

    if (ok == true && receiptUri != null) {
      try {
        await ref.read(sharedOpsRepositoryProvider).addVehicleMaintenance(
          readString(vehicle, 'id'),
          <String, Object?>{
            'workshopName': workshopCtrl.text.trim().isEmpty ? 'Bengkel Mitra' : workshopCtrl.text.trim(),
            'serviceType': serviceType,
            'odometerAtService': int.tryParse(odoCtrl.text.trim()) ?? 0,
            'cost': double.tryParse(costCtrl.text.trim()) ?? 0,
            'notes': notesCtrl.text.trim().isEmpty ? 'Pencatatan servis armada.' : notesCtrl.text.trim(),
            'receiptPhotoUrl': receiptUri,
          },
        );
        await _load();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    workshopCtrl.dispose();
    odoCtrl.dispose();
    costCtrl.dispose();
    notesCtrl.dispose();
  }

  Future<void> _createVehicleDialog() async {
    final TextEditingController codeCtrl = TextEditingController();
    final TextEditingController nameCtrl = TextEditingController();
    final TextEditingController maxCartonsCtrl = TextEditingController(text: '40');
    final TextEditingController maxWeightCtrl = TextEditingController(text: '500');
    String? photoUri;

    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext dCtx, StateSetter setDState) => AlertDialog(
          title: const Text('Tambah Armada Baru'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TextField(controller: codeCtrl, decoration: const InputDecoration(labelText: 'Nomor Polisi / Kode')),
                const SizedBox(height: 8),
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nama / Tipe Kendaraan')),
                const SizedBox(height: 8),
                TextField(
                  controller: maxCartonsCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Kapasitas Karton'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: maxWeightCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Kapasitas Berat (kg)'),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    final String? uri = await CameraEvidenceService().captureCompressedPhotoDataUri();
                    if (uri != null) setDState(() => photoUri = uri);
                  },
                  icon: const Icon(Icons.camera_alt_outlined, size: 16),
                  label: Text(photoUri == null ? 'Foto Armada (Wajib)' : 'Foto Armada OK'),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
            ElevatedButton(
              onPressed: () {
                if (nameCtrl.text.trim().isEmpty || photoUri == null) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(content: Text('Isi nama armada dan ambil foto terlebih dahulu.')),
                  );
                  return;
                }
                Navigator.of(ctx).pop(true);
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );

    if (ok == true && photoUri != null) {
      try {
        await ref.read(sharedOpsRepositoryProvider).createVehicle(<String, Object?>{
          if (codeCtrl.text.trim().isNotEmpty) 'code': codeCtrl.text.trim(),
          'name': nameCtrl.text.trim(),
          'maxCartons': int.tryParse(maxCartonsCtrl.text.trim()) ?? 40,
          'maxWeightKg': double.tryParse(maxWeightCtrl.text.trim()) ?? 500,
          'fuelKmPerLiter': 10,
          'fuelType': 'SOLAR',
          'photoUrl': photoUri,
        });
        await _load();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    codeCtrl.dispose();
    nameCtrl.dispose();
    maxCartonsCtrl.dispose();
    maxWeightCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List<Map<String, Object?>> filtered = _vehicles.where((Map<String, Object?> v) {
      return matchesSearchQuery(_query, <String>[
        readString(v, 'code'),
        readString(v, 'name'),
        readString(v, 'condition'),
      ]);
    }).toList();

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
          child: Column(
            children: <Widget>[
              SectionHeader(
                title: 'Armada & Riwayat Servis',
                subtitle: 'Total armada: ${_vehicles.length}',
                trailing: widget.canCreate
                    ? AppButton(
                        label: 'Tambah',
                        icon: Icons.add,
                        onPressed: _createVehicleDialog,
                      )
                    : null,
              ),
              const SizedBox(height: 10),
              AppSearchBar(
                controller: _searchCtrl,
                hintText: 'Cari nomor polisi, nama armada, atau kondisi...',
                countLabel: _query.trim().isNotEmpty
                    ? 'Menampilkan ${filtered.length} dari ${_vehicles.length} armada'
                    : null,
                onChanged: (String v) => setState(() => _query = v),
              ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const LoadingStateView(message: 'Memuat data armada...')
              : _error != null
                  ? ErrorStateView(message: _error!, onRetry: _load)
                  : filtered.isEmpty
                      ? const EmptyStateView(title: 'Tidak ada armada yang cocok')
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView.separated(
                            padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 8),
                            itemBuilder: (BuildContext ctx, int idx) {
                              final Map<String, Object?> v = filtered[idx];
                              final String code = readString(v, 'code', fallback: '-');
                              final String name = readString(v, 'name', fallback: 'Armada');
                              final String condition = readString(v, 'condition', fallback: 'AVAILABLE');
                              final int maxCartons = readInt(v, 'maxCartons');
                              final num maxWeight = readDoubleOrNull(v, 'maxWeightKg') ?? 0;
                              final int totalKm = readInt(v, 'totalKm');

                              return AppCard(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Row(
                                      children: <Widget>[
                                        Expanded(
                                          child: Text(
                                            '$code • $name',
                                            style: const TextStyle(fontWeight: FontWeight.w700),
                                          ),
                                        ),
                                        StatusBadge.fromStatus(condition),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Kapasitas: $maxCartons ktn / ${maxWeight.toStringAsFixed(0)} kg • Odometer: $totalKm km',
                                      style: const TextStyle(fontSize: 12, color: AppTheme.onSurfaceVariant),
                                    ),
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: <Widget>[
                                        OutlinedButton.icon(
                                          onPressed: () => _updateConditionDialog(v),
                                          icon: const Icon(Icons.build_circle_outlined, size: 16),
                                          label: const Text('Ubah Kondisi'),
                                        ),
                                        ElevatedButton.icon(
                                          onPressed: () => _addMaintenanceDialog(v),
                                          icon: const Icon(Icons.handyman_outlined, size: 16),
                                          label: const Text('Catat Servis'),
                                        ),
                                      ],
                                    ),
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
