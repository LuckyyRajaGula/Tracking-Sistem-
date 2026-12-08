import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/security/camera_evidence_service.dart';
import '../../../core/security/input_validators.dart';
import '../../../core/security/location_security_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_button.dart';
import '../data/driver_repository.dart';

class DriverStopActionSheet extends ConsumerStatefulWidget {
  const DriverStopActionSheet({
    super.key,
    required this.stopId,
    required this.outletName,
  });

  final String stopId;
  final String outletName;

  @override
  ConsumerState<DriverStopActionSheet> createState() => _DriverStopActionSheetState();
}

class _DriverStopActionSheetState extends ConsumerState<DriverStopActionSheet> {
  final TextEditingController _notesCtrl = TextEditingController();
  final TextEditingController _rejectReasonCtrl = TextEditingController();
  final TextEditingController _rejectCartonsCtrl = TextEditingController();

  String _status = 'DELIVERED';
  VerifiedPosition? _position;
  String? _photoDataUri;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _notesCtrl.dispose();
    _rejectReasonCtrl.dispose();
    _rejectCartonsCtrl.dispose();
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
      setState(() => _error = 'Ambil titik GPS kedatangan terlebih dahulu.');
      return;
    }

    int? rejectedCartons;
    if (_status == 'PARTIAL_REJECT') {
      final String? v = InputValidators.validatePositiveInt(_rejectCartonsCtrl.text, 'Karton ditolak');
      if (v != null) {
        setState(() => _error = v);
        return;
      }
      rejectedCartons = int.parse(_rejectCartonsCtrl.text.trim());
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final DriverRepository repo = ref.read(driverRepositoryProvider);
      await repo.submitStopAttendance(
        stopId: widget.stopId,
        latitude: _position!.latitude,
        longitude: _position!.longitude,
        accuracy: _position!.accuracyMeters,
        photoDataUri: _photoDataUri,
        notes: InputValidators.sanitizeText(_notesCtrl.text),
      );
      await repo.updateStopStatus(
        stopId: widget.stopId,
        status: _status,
        rejectReason: InputValidators.sanitizeText(_rejectReasonCtrl.text),
        rejectedCartons: rejectedCartons,
        photoDataUri: _photoDataUri,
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
            const Text('Serah Terima Pengiriman', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(widget.outletName, style: const TextStyle(fontSize: 13, color: AppTheme.onSurfaceVariant)),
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
                    label: Text(_position == null ? 'GPS Tiba' : 'GPS Siap'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _capturePhoto,
                    icon: const Icon(Icons.camera_alt_outlined, size: 16),
                    label: Text(_photoDataUri == null ? 'Foto Faktur' : 'Foto OK'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _status,
              decoration: const InputDecoration(labelText: 'Status Serah Terima'),
              items: const <DropdownMenuItem<String>>[
                DropdownMenuItem<String>(value: 'DELIVERED', child: Text('Diterima Penuh')),
                DropdownMenuItem<String>(value: 'PARTIAL_REJECT', child: Text('Ditolak Sebagian')),
                DropdownMenuItem<String>(value: 'REJECTED', child: Text('Ditolak Penuh / Batal')),
              ],
              onChanged: (String? v) {
                if (v != null) setState(() => _status = v);
              },
            ),
            if (_status == 'PARTIAL_REJECT') ...<Widget>[
              const SizedBox(height: 10),
              TextField(
                controller: _rejectCartonsCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Jumlah Karton Ditolak'),
              ),
            ],
            if (_status != 'DELIVERED') ...<Widget>[
              const SizedBox(height: 10),
              TextField(
                controller: _rejectReasonCtrl,
                decoration: const InputDecoration(labelText: 'Alasan Penolakan / Retur'),
              ),
            ],
            const SizedBox(height: 10),
            TextField(
              controller: _notesCtrl,
              decoration: const InputDecoration(labelText: 'Catatan Pengiriman (Opsional)'),
            ),
            const SizedBox(height: 14),
            AppButton(
              label: 'Simpan Status Pengiriman',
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
