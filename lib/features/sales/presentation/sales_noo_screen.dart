import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/security/camera_evidence_service.dart';
import '../../../core/security/input_validators.dart';
import '../../../core/security/location_security_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/json_helpers.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/status_badge.dart';
import '../data/sales_repository.dart';

class SalesNooScreen extends ConsumerStatefulWidget {
  const SalesNooScreen({super.key});

  @override
  ConsumerState<SalesNooScreen> createState() => _SalesNooScreenState();
}

class _SalesNooScreenState extends ConsumerState<SalesNooScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, Object?>> _items = const <Map<String, Object?>>[];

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
      final List<Map<String, Object?>> list =
          await ref.read(salesRepositoryProvider).getNooRegistrations();
      if (mounted) {
        setState(() {
          _items = list;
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

  Future<void> _openCreateNooDialog() async {
    final GlobalKey<FormState> formKey = GlobalKey<FormState>();
    final TextEditingController nameCtrl = TextEditingController();
    final TextEditingController ownerCtrl = TextEditingController();
    final TextEditingController addrCtrl = TextEditingController();
    final TextEditingController phoneCtrl = TextEditingController();
    final TextEditingController taxCtrl = TextEditingController();
    String taxType = 'NON_PKP';
    VerifiedPosition? pos;
    String? photoDataUri;

    final bool? created = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setModalState) => AlertDialog(
          title: const Text('Registrasi Outlet Baru (NOO)'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  TextFormField(
                    controller: nameCtrl,
                    validator: (String? v) => InputValidators.validateRequiredText(v, 'Nama Outlet'),
                    decoration: const InputDecoration(labelText: 'Nama Outlet'),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: ownerCtrl,
                    validator: (String? v) => InputValidators.validateRequiredText(v, 'Nama Pemilik'),
                    decoration: const InputDecoration(labelText: 'Nama Pemilik'),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: addrCtrl,
                    maxLines: 2,
                    validator: (String? v) =>
                        InputValidators.validateRequiredText(v, 'Alamat', minLength: 3),
                    decoration: const InputDecoration(labelText: 'Alamat Lengkap'),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    validator: (String? v) => InputValidators.validateIndonesianPhone(v),
                    decoration: const InputDecoration(labelText: 'Nomor Telepon (08xx / +62)'),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: taxType,
                    decoration: const InputDecoration(labelText: 'Status Pajak'),
                    items: const <DropdownMenuItem<String>>[
                      DropdownMenuItem<String>(value: 'NON_PKP', child: Text('NON_PKP (NIK 16 Digit)')),
                      DropdownMenuItem<String>(value: 'PKP', child: Text('PKP (NPWP 15/16 Digit)')),
                    ],
                    onChanged: (String? v) {
                      if (v != null) {
                        setModalState(() => taxType = v);
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: taxCtrl,
                    keyboardType: TextInputType.number,
                    validator: (String? v) =>
                        InputValidators.validateIndonesianTaxNumber(taxType, v, required: true),
                    decoration: InputDecoration(
                      labelText: taxType == 'PKP' ? 'NPWP' : 'NIK (16 Digit)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            try {
                              final VerifiedPosition captured =
                                  await ref.read(locationSecurityProvider).captureCurrentPosition();
                              setModalState(() => pos = captured);
                            } catch (e) {
                              if (ctx.mounted) {
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  SnackBar(content: Text(e.toString())),
                                );
                              }
                            }
                          },
                          icon: const Icon(Icons.gps_fixed, size: 16),
                          label: Text(pos == null ? 'GPS Toko' : 'GPS Siap'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final String? uri =
                                await CameraEvidenceService().captureCompressedPhotoDataUri();
                            if (uri != null) {
                              setModalState(() => photoDataUri = uri);
                            }
                          },
                          icon: const Icon(Icons.camera_alt_outlined, size: 16),
                          label: Text(photoDataUri == null ? 'Foto Toko' : 'Foto OK'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
            ElevatedButton(
              onPressed: () {
                if (formKey.currentState?.validate() != true) return;
                if (pos == null) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(content: Text('Ambil koordinat GPS outlet terlebih dahulu.')),
                  );
                  return;
                }
                Navigator.of(ctx).pop(true);
              },
              child: const Text('Ajukan NOO'),
            ),
          ],
        ),
      ),
    );

    if (created == true && pos != null) {
      try {
        await ref.read(salesRepositoryProvider).createNooRegistration(
              name: InputValidators.sanitizeText(nameCtrl.text),
              ownerName: InputValidators.sanitizeText(ownerCtrl.text),
              address: InputValidators.sanitizeText(addrCtrl.text),
              phone: InputValidators.normalizePhone(phoneCtrl.text),
              taxType: taxType,
              taxNumber: taxCtrl.text.trim(),
              latitude: pos!.latitude,
              longitude: pos!.longitude,
              photoDataUri: photoDataUri,
            );
        await _load();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Pengajuan NOO berhasil dikirim.')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
        }
      }
    }

    nameCtrl.dispose();
    ownerCtrl.dispose();
    addrCtrl.dispose();
    phoneCtrl.dispose();
    taxCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingStateView();
    if (_error != null) return ErrorStateView(message: _error!, onRetry: _load);

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: <Widget>[
          SectionHeader(
            title: 'Registrasi Outlet Baru (NOO)',
            subtitle: 'NIK/NPWP divalidasi & diredaksi di log sesuai UU PDP.',
            trailing: AppButton(
              label: 'Daftar NOO',
              icon: Icons.add_business_outlined,
              onPressed: _openCreateNooDialog,
            ),
          ),
          const SizedBox(height: 12),
          if (_items.isEmpty)
            const EmptyStateView(title: 'Belum ada pengajuan NOO')
          else
            ..._items.map((Map<String, Object?> item) {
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
                              readString(item, 'name', fallback: 'Outlet NOO'),
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          StatusBadge.fromStatus(readString(item, 'status', fallback: 'PENDING')),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        readString(item, 'address', fallback: '-'),
                        style: const TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant),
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
