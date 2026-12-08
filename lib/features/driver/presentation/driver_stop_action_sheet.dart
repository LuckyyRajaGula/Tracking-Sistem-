import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/network/api_client.dart';
import '../../../core/security/camera_evidence_service.dart';
import '../../../core/security/input_validators.dart';
import '../../../core/security/location_security_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/json_helpers.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/signature_pad_widget.dart';
import '../data/driver_repository.dart';

class DriverStopActionSheet extends ConsumerStatefulWidget {
  const DriverStopActionSheet({
    super.key,
    required this.stop,
    required this.isArriveOnly,
  });

  final Map<String, Object?> stop;
  final bool isArriveOnly;

  @override
  ConsumerState<DriverStopActionSheet> createState() => _DriverStopActionSheetState();
}

class _DriverStopActionSheetState extends ConsumerState<DriverStopActionSheet> {
  final TextEditingController _notesCtrl = TextEditingController();
  final TextEditingController _recipientCtrl = TextEditingController();
  final TextEditingController _rejectReasonCtrl = TextEditingController();
  final TextEditingController _rejectCartonsCtrl = TextEditingController(text: '1');
  final SignaturePadController _sigController = SignaturePadController();
  final Map<String, TextEditingController> _itemRejectCtrls = <String, TextEditingController>{};
  final Map<String, TextEditingController> _invoiceRejectCtrls = <String, TextEditingController>{};

  String _status = 'DELIVERED';
  VerifiedPosition? _position;
  String? _photoDataUri;
  bool _submitting = false;
  String? _error;

  late final List<Map<String, Object?>> _allocatedItems;
  late final List<Map<String, Object?>> _allocatedInvoices;
  late final Map<String, Map<String, Object?>> _packingItemsByLineId;

  @override
  void initState() {
    super.initState();
    final Map<String, Object?> outlet = asJsonMap(widget.stop['outlet']);
    _recipientCtrl.text = readString(outlet, 'ownerName');
    _allocatedItems = asJsonList(widget.stop['allocatedItems']);
    _allocatedInvoices = asJsonList(widget.stop['allocatedInvoices']);
    final Map<String, Object?> packing = asJsonMap(widget.stop['packingList']);
    _packingItemsByLineId = <String, Map<String, Object?>>{
      for (final Map<String, Object?> item in asJsonList(packing['items']))
        readString(item, 'lineId', fallback: readString(item, 'id')): item,
    };

    for (final Map<String, Object?> item in _allocatedItems) {
      final String lineId = readString(item, 'lineId');
      if (lineId.isNotEmpty) {
        _itemRejectCtrls[lineId] = TextEditingController(text: '0');
      }
    }
    for (int i = 0; i < _allocatedInvoices.length; i++) {
      final String invId = readString(_allocatedInvoices[i], 'invoiceId');
      if (invId.isNotEmpty) {
        _invoiceRejectCtrls[invId] = TextEditingController(text: i == 0 ? '1' : '0');
      }
    }
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    _recipientCtrl.dispose();
    _rejectReasonCtrl.dispose();
    _rejectCartonsCtrl.dispose();
    _sigController.dispose();
    for (final TextEditingController c in _itemRejectCtrls.values) {
      c.dispose();
    }
    for (final TextEditingController c in _invoiceRejectCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _captureGps() async {
    setState(() => _error = null);
    try {
      final VerifiedPosition pos =
          await ref.read(locationSecurityProvider).captureCurrentPosition();
      if (mounted) setState(() => _position = pos);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _capturePhoto() async {
    final String? uri = await CameraEvidenceService().captureCompressedPhotoDataUri();
    if (mounted && uri != null) {
      setState(() => _photoDataUri = uri);
    }
  }

  Future<void> _submit() async {
    if (_position == null) {
      setState(() => _error = 'Ambil titik GPS terlebih dahulu.');
      return;
    }

    final String stopId = readString(widget.stop, 'id');
    final DriverRepository repo = ref.read(driverRepositoryProvider);

    if (widget.isArriveOnly) {
      setState(() {
        _submitting = true;
        _error = null;
      });
      try {
        await repo.submitStopArrive(
          stopId: stopId,
          latitude: _position!.latitude,
          longitude: _position!.longitude,
          accuracy: _position!.accuracyMeters,
          observedAt: _position!.observedAt,
          photoDataUri: _photoDataUri,
          notes: InputValidators.sanitizeText(_notesCtrl.text),
        );
        if (mounted) Navigator.of(context).pop(true);
      } catch (e) {
        if (mounted) {
          setState(() {
            _error = e.toString();
            _submitting = false;
          });
        }
      }
      return;
    }

    // Validate OUT + result
    if (_status != 'REJECTED' && _recipientCtrl.text.trim().length < 2) {
      setState(() => _error = 'Nama penerima wajib diisi.');
      return;
    }
    if (_status != 'REJECTED' && !_sigController.hasStroke) {
      setState(() => _error = 'Tanda tangan penerima wajib diisi.');
      return;
    }
    if (_status != 'DELIVERED' && _rejectReasonCtrl.text.trim().length < 5) {
      setState(() => _error = 'Alasan penolakan minimal 5 karakter.');
      return;
    }

    int? rejectedCartons;
    final List<Map<String, Object?>> rejectedItems = <Map<String, Object?>>[];
    final List<Map<String, Object?>> rejectedInvoices = <Map<String, Object?>>[];

    if (_status == 'PARTIAL_REJECT') {
      final int parsedCartons = int.tryParse(_rejectCartonsCtrl.text.trim()) ?? 0;
      final int allocatedCartons = readInt(widget.stop, 'allocatedCartons', fallback: 1);
      if (parsedCartons <= 0 || parsedCartons >= allocatedCartons) {
        setState(
          () => _error =
              'Karton ditolak sebagian harus antara 1 s/d ${allocatedCartons - 1} (dari $allocatedCartons karton).',
        );
        return;
      }
      rejectedCartons = parsedCartons;

      for (final MapEntry<String, TextEditingController> e in _itemRejectCtrls.entries) {
        final int qty = int.tryParse(e.value.text.trim()) ?? 0;
        if (qty > 0) {
          rejectedItems.add(<String, Object?>{'lineId': e.key, 'quantity': qty});
        }
      }
      if (_allocatedItems.isNotEmpty && rejectedItems.isEmpty) {
        setState(() => _error = 'Pilih minimal 1 item produk yang ditolak pada tolak sebagian.');
        return;
      }

      int invSum = 0;
      for (final MapEntry<String, TextEditingController> e in _invoiceRejectCtrls.entries) {
        final int c = int.tryParse(e.value.text.trim()) ?? 0;
        if (c > 0) {
          invSum += c;
          rejectedInvoices.add(<String, Object?>{'invoiceId': e.key, 'cartons': c});
        }
      }
      if (_allocatedInvoices.isNotEmpty && invSum != rejectedCartons) {
        setState(
          () => _error =
              'Total karton faktur ditolak ($invSum) harus sama dengan karton ditolak ($rejectedCartons).',
        );
        return;
      }
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final String? signatureDataUrl =
          _status != 'REJECTED' ? await _sigController.toPngDataUri() : null;
      final Map<String, Object?> result = <String, Object?>{
        'status': _status,
        if (_status != 'REJECTED') 'recipientName': _recipientCtrl.text.trim(),
        'signatureDataUrl': ?signatureDataUrl,
        if (_status != 'DELIVERED') 'rejectReason': _rejectReasonCtrl.text.trim(),
        if (_status == 'PARTIAL_REJECT') ...<String, Object?>{
          'rejectedCartons': rejectedCartons,
          if (rejectedItems.isNotEmpty) 'rejectedItems': rejectedItems,
          if (rejectedInvoices.isNotEmpty) 'rejectedInvoices': rejectedInvoices,
        },
      };

      await repo.submitStopComplete(
        stopId: stopId,
        latitude: _position!.latitude,
        longitude: _position!.longitude,
        accuracy: _position!.accuracyMeters,
        observedAt: _position!.observedAt,
        photoDataUri: _photoDataUri,
        notes: InputValidators.sanitizeText(_notesCtrl.text),
        result: result,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _submitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, Object?> outlet = asJsonMap(widget.stop['outlet']);
    final String outletName = readString(outlet, 'name', fallback: 'Outlet');

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              widget.isArriveOnly ? 'Absen Tiba di Tujuan (IN)' : 'Serah Terima Pengiriman (OUT)',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              '$outletName • Alokasi: ${readInt(widget.stop, 'allocatedCartons')} karton',
              style: const TextStyle(fontSize: 13, color: AppTheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            if (_error != null) ...<Widget>[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: AppTheme.errorBg, borderRadius: BorderRadius.circular(8)),
                child: Text(_error!, style: const TextStyle(color: AppTheme.error, fontSize: 12.5)),
              ),
              const SizedBox(height: 10),
            ],
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _captureGps,
                    icon: const Icon(Icons.my_location, size: 16),
                    label: Text(_position == null ? 'GPS (Wajib)' : 'GPS Siap'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _capturePhoto,
                    icon: const Icon(Icons.camera_alt_outlined, size: 16),
                    label: Text(_photoDataUri == null ? 'Foto Bukti' : 'Foto OK'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (!widget.isArriveOnly) ...<Widget>[
              DropdownButtonFormField<String>(
                initialValue: _status,
                decoration: const InputDecoration(labelText: 'Status Serah Terima'),
                items: const <DropdownMenuItem<String>>[
                  DropdownMenuItem<String>(value: 'DELIVERED', child: Text('Diterima Penuh (DELIVERED)')),
                  DropdownMenuItem<String>(value: 'PARTIAL_REJECT', child: Text('Ditolak Sebagian (PARTIAL_REJECT)')),
                  DropdownMenuItem<String>(value: 'REJECTED', child: Text('Ditolak Penuh (REJECTED)')),
                ],
                onChanged: (String? v) {
                  if (v != null) setState(() => _status = v);
                },
              ),
              const SizedBox(height: 10),
              if (_status != 'REJECTED') ...<Widget>[
                TextField(
                  controller: _recipientCtrl,
                  decoration: const InputDecoration(labelText: 'Nama Penerima di Toko'),
                ),
                const SizedBox(height: 10),
                SignaturePadWidget(controller: _sigController),
                const SizedBox(height: 10),
              ],
              if (_status == 'PARTIAL_REJECT') ...<Widget>[
                TextField(
                  controller: _rejectCartonsCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Total Karton Ditolak'),
                ),
                if (_allocatedItems.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 8),
                  const Text('Rincian Item Ditolak:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                  const SizedBox(height: 4),
                  ..._allocatedItems.map((Map<String, Object?> alloc) {
                    final String lineId = readString(alloc, 'lineId');
                    final int maxQty = readInt(alloc, 'quantity');
                    final Map<String, Object?> meta = _packingItemsByLineId[lineId] ?? const <String, Object?>{};
                    final String itemName = readString(meta, 'name', fallback: 'Item $lineId');
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: TextField(
                        controller: _itemRejectCtrls[lineId],
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(labelText: '$itemName (maks $maxQty)'),
                      ),
                    );
                  }),
                ],
                if (_allocatedInvoices.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 6),
                  ..._allocatedInvoices.asMap().entries.map((MapEntry<int, Map<String, Object?>> entry) {
                    final String invId = readString(entry.value, 'invoiceId');
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: TextField(
                        controller: _invoiceRejectCtrls[invId],
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: 'Karton Ditolak Faktur #${entry.key + 1} (maks ${readInt(entry.value, 'cartons')})',
                        ),
                      ),
                    );
                  }),
                ],
              ],
              if (_status != 'DELIVERED') ...<Widget>[
                const SizedBox(height: 8),
                TextField(
                  controller: _rejectReasonCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Alasan Penolakan (min. 5 karakter)'),
                ),
              ],
              const SizedBox(height: 10),
            ],
            TextField(
              controller: _notesCtrl,
              decoration: const InputDecoration(labelText: 'Catatan Pengiriman (Opsional)'),
            ),
            const SizedBox(height: 14),
            AppButton(
              label: widget.isArriveOnly ? 'Simpan Absen Tiba (IN)' : 'Simpan Serah Terima (OUT)',
              icon: Icons.check_circle_outline,
              isLoading: _submitting,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
