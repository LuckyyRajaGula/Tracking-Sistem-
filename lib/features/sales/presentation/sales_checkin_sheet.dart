import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/network/api_client.dart';
import '../../../core/security/camera_evidence_service.dart';
import '../../../core/security/input_validators.dart';
import '../../../core/security/location_security_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_button.dart';
import '../data/sales_repository.dart';

class SalesCheckInSheet extends ConsumerStatefulWidget {
  const SalesCheckInSheet({
    super.key,
    required this.pjpStopId,
    required this.outletName,
    required this.isCheckOut,
    this.targetLat,
    this.targetLng,
  });

  final String pjpStopId;
  final String outletName;
  final bool isCheckOut;
  final double? targetLat;
  final double? targetLng;

  @override
  ConsumerState<SalesCheckInSheet> createState() => _SalesCheckInSheetState();
}

class _SalesCheckInSheetState extends ConsumerState<SalesCheckInSheet> {
  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _earlyReasonController = TextEditingController();
  final TextEditingController _refController = TextEditingController();
  final TextEditingController _promiseDateController = TextEditingController();
  final CameraEvidenceService _cameraService = CameraEvidenceService();

  String _purpose = 'ORDER';
  String _outcomeResult = 'DISCUSSED';
  VerifiedPosition? _position;
  String? _photoDataUri;
  bool _capturingGps = false;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _notesController.dispose();
    _earlyReasonController.dispose();
    _refController.dispose();
    _promiseDateController.dispose();
    super.dispose();
  }

  Future<void> _captureGps() async {
    setState(() {
      _capturingGps = true;
      _error = null;
    });
    try {
      final VerifiedPosition pos =
          await ref.read(locationSecurityProvider).captureCurrentPosition();
      if (mounted) {
        setState(() {
          _position = pos;
          _capturingGps = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _capturingGps = false;
        });
      }
    }
  }

  Future<void> _capturePhoto() async {
    setState(() => _error = null);
    try {
      final String? uri = await _cameraService.captureCompressedPhotoDataUri();
      if (mounted && uri != null) {
        setState(() => _photoDataUri = uri);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Gagal membuka kamera perangkat.');
      }
    }
  }

  Future<void> _submit() async {
    if (_position == null) {
      setState(() => _error = 'Ambil titik GPS valid terlebih dahulu.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final SalesRepository repo = ref.read(salesRepositoryProvider);
      final String cleanNotes = InputValidators.sanitizeText(_notesController.text);
      if (widget.isCheckOut) {
        final String promiseDate = _promiseDateController.text.trim();
        final String refText = InputValidators.sanitizeText(_refController.text, maxLength: 120);
        final Map<String, Object?> visitOutcome = <String, Object?>{
          'purpose': _purpose,
          'result': _outcomeResult,
          if (refText.isNotEmpty) 'reference': refText,
          if (promiseDate.isNotEmpty) 'promiseDate': promiseDate,
          if (cleanNotes.isNotEmpty) 'note': cleanNotes,
        };
        await repo.checkOut(
          pjpStopId: widget.pjpStopId,
          latitude: _position!.latitude,
          longitude: _position!.longitude,
          accuracy: _position!.accuracyMeters,
          observedAt: _position!.observedAt,
          photoDataUri: _photoDataUri,
          notes: cleanNotes,
          earlyReason: InputValidators.sanitizeText(_earlyReasonController.text, maxLength: 1000),
          visitOutcome: visitOutcome,
        );
      } else {
        await repo.checkIn(
          pjpStopId: widget.pjpStopId,
          latitude: _position!.latitude,
          longitude: _position!.longitude,
          accuracy: _position!.accuracyMeters,
          observedAt: _position!.observedAt,
          photoDataUri: _photoDataUri,
          notes: cleanNotes,
        );
      }
      if (mounted) {
        Navigator.of(context).pop(true);
      }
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
    double? distanceMeters;
    if (_position != null && widget.targetLat != null && widget.targetLng != null) {
      distanceMeters = LocationSecurityService.calculateDistanceMeters(
        lat1: _position!.latitude,
        lon1: _position!.longitude,
        lat2: widget.targetLat!,
        lon2: widget.targetLng!,
      );
    }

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
              widget.isCheckOut ? 'Check-Out Kunjungan' : 'Check-In Kunjungan',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              widget.outletName,
              style: const TextStyle(fontSize: 13, color: AppTheme.onSurfaceVariant),
            ),
            const SizedBox(height: 14),
            if (_error != null) ...<Widget>[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.errorBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(_error!, style: const TextStyle(color: AppTheme.error, fontSize: 12.5)),
              ),
              const SizedBox(height: 12),
            ],
            Row(
              children: <Widget>[
                Expanded(
                  child: AppButton(
                    label: _position == null ? 'Ambil GPS' : 'Perbarui GPS',
                    icon: Icons.my_location,
                    outlined: true,
                    isLoading: _capturingGps,
                    onPressed: _captureGps,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppButton(
                    label: _photoDataUri == null ? 'Foto Bukti' : 'Foto Tersimpan',
                    icon: Icons.camera_alt_outlined,
                    outlined: true,
                    onPressed: _capturePhoto,
                  ),
                ),
              ],
            ),
            if (_position != null) ...<Widget>[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.successBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'GPS Terverifikasi (Non-Mock): ${_position!.latitude.toStringAsFixed(5)}, ${_position!.longitude.toStringAsFixed(5)} (±${_position!.accuracyMeters.round()} m)'
                  '${distanceMeters != null ? ' • Jarak: ${distanceMeters.round()} m' : ''}',
                  style: const TextStyle(fontSize: 12, color: AppTheme.success),
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (widget.isCheckOut) ...<Widget>[
              DropdownButtonFormField<String>(
                initialValue: _purpose,
                decoration: const InputDecoration(labelText: 'Tujuan Kunjungan'),
                items: const <DropdownMenuItem<String>>[
                  DropdownMenuItem<String>(value: 'ORDER', child: Text('Pengambilan Order')),
                  DropdownMenuItem<String>(value: 'COLLECTION', child: Text('Penagihan / Piutang')),
                  DropdownMenuItem<String>(value: 'BOTH', child: Text('Order & Penagihan')),
                  DropdownMenuItem<String>(value: 'OTHER', child: Text('Tindak Lanjut / Lainnya')),
                ],
                onChanged: (String? v) {
                  if (v != null) setState(() => _purpose = v);
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _outcomeResult,
                decoration: const InputDecoration(labelText: 'Hasil Kunjungan'),
                items: const <DropdownMenuItem<String>>[
                  DropdownMenuItem<String>(value: 'DISCUSSED', child: Text('Dibahas / Penawaran')),
                  DropdownMenuItem<String>(value: 'PROMISED', child: Text('Janji Bayar / Order')),
                  DropdownMenuItem<String>(value: 'REPORTED_PAID', child: Text('Sudah Dibayar')),
                  DropdownMenuItem<String>(value: 'UNAVAILABLE', child: Text('PIC Tidak Tersedia')),
                  DropdownMenuItem<String>(value: 'DISPUTED', child: Text('Ada Selisih / Kendala')),
                ],
                onChanged: (String? v) {
                  if (v != null) setState(() => _outcomeResult = v);
                },
              ),
              const SizedBox(height: 10),
              if (_outcomeResult == 'PROMISED') ...<Widget>[
                TextField(
                  controller: _promiseDateController,
                  decoration: const InputDecoration(
                    labelText: 'Tanggal Janji (YYYY-MM-DD, Opsional)',
                    hintText: '2026-12-10',
                  ),
                ),
                const SizedBox(height: 10),
              ],
              TextField(
                controller: _refController,
                decoration: const InputDecoration(
                  labelText: 'Referensi Faktur / Order (Opsional)',
                ),
              ),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: _notesController,
              maxLines: 2,
              maxLength: 500,
              decoration: const InputDecoration(
                labelText: 'Catatan Kunjungan (Opsional)',
              ),
            ),
            if (widget.isCheckOut) ...<Widget>[
              const SizedBox(height: 8),
              TextField(
                controller: _earlyReasonController,
                maxLength: 300,
                decoration: const InputDecoration(
                  labelText: 'Alasan Check-Out Lebih Awal (Jika < durasi minimal)',
                ),
              ),
            ],
            const SizedBox(height: 14),
            AppButton(
              label: widget.isCheckOut ? 'Kirim Check-Out' : 'Kirim Check-In',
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
