import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/network/api_client.dart';
import '../../../core/security/camera_evidence_service.dart';
import '../../../core/security/location_security_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/json_helpers.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/status_badge.dart';
import '../data/shared_ops_repository.dart';

class ShiftAttendanceCard extends ConsumerStatefulWidget {
  const ShiftAttendanceCard({super.key, this.onShiftChanged});

  final VoidCallback? onShiftChanged;

  @override
  ConsumerState<ShiftAttendanceCard> createState() => _ShiftAttendanceCardState();
}

class _ShiftAttendanceCardState extends ConsumerState<ShiftAttendanceCard> {
  bool _loading = true;
  bool _submitting = false;
  Map<String, Object?>? _todayShift;

  @override
  void initState() {
    super.initState();
    _loadShift();
  }

  String _wibTodayKey() {
    final DateTime wib = DateTime.now().toUtc().add(const Duration(hours: 7));
    final String m = wib.month.toString().padLeft(2, '0');
    final String d = wib.day.toString().padLeft(2, '0');
    return '${wib.year}-$m-$d';
  }

  Future<void> _loadShift() async {
    setState(() => _loading = true);
    try {
      final List<Map<String, Object?>> rows =
          await ref.read(sharedOpsRepositoryProvider).getMyAttendance();
      final String today = _wibTodayKey();
      Map<String, Object?>? match;
      for (final Map<String, Object?> r in rows) {
        if (readString(r, 'kind').toUpperCase() == 'SHIFT' &&
            readString(r, 'dateKey') == today) {
          match = r;
          break;
        }
      }
      if (mounted) {
        setState(() {
          _todayShift = match;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submitShift(bool isShiftIn) async {
    setState(() => _submitting = true);
    try {
      VerifiedPosition? pos;
      try {
        pos = await ref.read(locationSecurityProvider).captureCurrentPosition();
      } catch (_) {
        // Optional when policy does not enforce GPS on shift.
      }
      String? photoUri;
      final Map<String, Object?> runtime =
          await ref.read(sharedOpsRepositoryProvider).getRuntimeConfig();
      if (readBool(runtime, 'SHIFT_REQUIRE_PHOTO')) {
        photoUri = await CameraEvidenceService().captureCompressedPhotoDataUri();
        if (photoUri == null) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Foto presensi wajib diambil sesuai kebijakan aktif.')),
            );
            setState(() => _submitting = false);
          }
          return;
        }
      }

      await ref.read(sharedOpsRepositoryProvider).submitStaffAttendance(<String, Object?>{
        'action': isShiftIn ? 'SHIFT_IN' : 'SHIFT_OUT',
        'observedAt': DateTime.now().toUtc().toIso8601String(),
        'latitude': ?pos?.latitude,
        'longitude': ?pos?.longitude,
        'accuracy': ?pos?.accuracyMeters,
        'photoUrl': ?photoUri,
        'notes': isShiftIn
            ? 'Mulai shift kerja dari aplikasi mobile.'
            : 'Selesai shift kerja dari aplikasi mobile.',
      });

      await _loadShift();
      widget.onShiftChanged?.call();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isShiftIn ? 'Presensi masuk shift tercatat.' : 'Presensi pulang shift tercatat.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool hasShiftIn = _todayShift != null && readString(_todayShift!, 'checkInAt').isNotEmpty;
    final bool hasShiftOut = _todayShift != null && readString(_todayShift!, 'checkOutAt').isNotEmpty;

    final String statusLabel = !hasShiftIn
        ? 'BELUM MASUK'
        : hasShiftOut
            ? 'SELESAI'
            : 'SHIFT AKTIF';
    final BadgeTone tone = !hasShiftIn
        ? BadgeTone.warning
        : hasShiftOut
            ? BadgeTone.neutral
            : BadgeTone.success;

    return AppCard(
      child: _loading
          ? const Row(
              children: <Widget>[
                SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                SizedBox(width: 10),
                Text('Memeriksa status shift harian...'),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Icon(Icons.access_time_outlined, color: AppTheme.primary, size: 20),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Presensi Shift Harian',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    StatusBadge(label: statusLabel, tone: tone),
                  ],
                ),
                const SizedBox(height: 6),
                if (hasShiftIn)
                  Text(
                    'Masuk: ${AppFormatters.shortDate(readString(_todayShift!, 'checkInAt'))}'
                    '${hasShiftOut ? ' • Pulang: ${AppFormatters.shortDate(readString(_todayShift!, 'checkOutAt'))}' : ''}',
                    style: const TextStyle(fontSize: 12, color: AppTheme.onSurfaceVariant),
                  )
                else
                  const Text(
                    'Catat mulai shift sebelum melakukan kunjungan atau tugas operasional.',
                    style: TextStyle(fontSize: 12, color: AppTheme.onSurfaceVariant),
                  ),
                if (!hasShiftOut) ...<Widget>[
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _submitting ? null : () => _submitShift(!hasShiftIn),
                      icon: _submitting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : Icon(hasShiftIn ? Icons.logout : Icons.login, size: 16),
                      label: Text(hasShiftIn ? 'Selesai Shift (Check-Out)' : 'Mulai Shift (Check-In)'),
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}
