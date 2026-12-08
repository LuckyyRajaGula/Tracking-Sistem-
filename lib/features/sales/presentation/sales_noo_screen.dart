import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/network/api_client.dart';
import '../../../core/security/camera_evidence_service.dart';
import '../../../core/security/input_validators.dart';
import '../../../core/security/location_security_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/json_helpers.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_search_bar.dart';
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
  String _query = '';
  String _statusFilter = 'ALL';
  late final TextEditingController _searchCtrl;
  List<Map<String, Object?>> _items = const <Map<String, Object?>>[];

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

  Future<void> _openCreateOrReviseNooDialog({Map<String, Object?>? existing}) async {
    final bool isRevise = existing != null;
    final GlobalKey<FormState> formKey = GlobalKey<FormState>();
    final TextEditingController nameCtrl = TextEditingController(text: readString(existing ?? const <String, Object?>{}, 'name'));
    final TextEditingController ownerCtrl = TextEditingController(text: readString(existing ?? const <String, Object?>{}, 'ownerName'));
    final TextEditingController addrCtrl = TextEditingController(text: readString(existing ?? const <String, Object?>{}, 'address'));
    final TextEditingController phoneCtrl = TextEditingController(text: readString(existing ?? const <String, Object?>{}, 'phone'));
    final TextEditingController areaCtrl = TextEditingController(text: readString(existing ?? const <String, Object?>{}, 'area'));
    final TextEditingController cityCtrl = TextEditingController(text: readString(existing ?? const <String, Object?>{}, 'city'));
    final TextEditingController taxCtrl = TextEditingController(text: readString(existing ?? const <String, Object?>{}, 'taxNumber'));
    final TextEditingController revReasonCtrl = TextEditingController();

    String taxType = readString(existing ?? const <String, Object?>{}, 'taxType', fallback: 'NON_PKP');
    String channel = readString(existing ?? const <String, Object?>{}, 'channel', fallback: 'GENERAL_TRADE');
    String subChannel = readString(existing ?? const <String, Object?>{}, 'subChannel', fallback: 'TOKO_RETAIL');
    String locationType = readString(existing ?? const <String, Object?>{}, 'locationType', fallback: 'PINGGIR_JALAN');
    String paymentType = readString(existing ?? const <String, Object?>{}, 'paymentType', fallback: 'CASH');
    String visitWeek = readString(existing ?? const <String, Object?>{}, 'visitWeekSchedule', fallback: 'ALL_WEEK');

    VerifiedPosition? pos;
    String? storePhotoUri;
    String? taxDocUri;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext dCtx, StateSetter setModalState) => AlertDialog(
          title: Text(isRevise ? 'Revisi Pengajuan NOO' : 'Registrasi Outlet Baru (NOO)'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (isRevise) ...<Widget>[
                    TextFormField(
                      controller: revReasonCtrl,
                      maxLines: 2,
                      validator: (String? v) =>
                          InputValidators.validateRequiredText(v, 'Alasan Revisi', minLength: 10),
                      decoration: const InputDecoration(labelText: 'Alasan Revisi (min. 10 karakter)'),
                    ),
                    const SizedBox(height: 8),
                  ],
                  TextFormField(
                    controller: nameCtrl,
                    validator: (String? v) => InputValidators.validateRequiredText(v, 'Nama Outlet'),
                    decoration: const InputDecoration(labelText: 'Nama Outlet'),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: ownerCtrl,
                    validator: (String? v) => InputValidators.validateRequiredText(v, 'Nama Pemilik'),
                    decoration: const InputDecoration(labelText: 'Nama Pemilik'),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: addrCtrl,
                    maxLines: 2,
                    validator: (String? v) => InputValidators.validateRequiredText(v, 'Alamat', minLength: 3),
                    decoration: const InputDecoration(labelText: 'Alamat Lengkap'),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    validator: (String? v) => InputValidators.validateIndonesianPhone(v),
                    decoration: const InputDecoration(labelText: 'Nomor Telepon (08xx / +62)'),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          controller: areaCtrl,
                          decoration: const InputDecoration(labelText: 'Kecamatan / Area'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: cityCtrl,
                          decoration: const InputDecoration(labelText: 'Kota / Kab.'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: channel,
                    decoration: const InputDecoration(labelText: 'Channel'),
                    items: const <DropdownMenuItem<String>>[
                      DropdownMenuItem<String>(value: 'GENERAL_TRADE', child: Text('General Trade (GT)')),
                      DropdownMenuItem<String>(value: 'MODERN_TRADE', child: Text('Modern Trade (MT)')),
                    ],
                    onChanged: (String? v) {
                      if (v != null) setModalState(() => channel = v);
                    },
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: subChannel,
                    decoration: const InputDecoration(labelText: 'Sub Channel'),
                    items: const <DropdownMenuItem<String>>[
                      DropdownMenuItem<String>(value: 'TOKO_RETAIL', child: Text('Toko Retail / Kelontong')),
                      DropdownMenuItem<String>(value: 'GROSIR', child: Text('Grosir / Depo')),
                      DropdownMenuItem<String>(value: 'KOPERASI', child: Text('Koperasi')),
                      DropdownMenuItem<String>(value: 'LOKAL_MINIMARKET', child: Text('Minimarket Lokal')),
                      DropdownMenuItem<String>(value: 'CHAIN_MINIMARKET', child: Text('Minimarket Chain')),
                      DropdownMenuItem<String>(value: 'LOKAL_SUPERMARKET', child: Text('Supermarket Lokal')),
                    ],
                    onChanged: (String? v) {
                      if (v != null) setModalState(() => subChannel = v);
                    },
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: locationType,
                    decoration: const InputDecoration(labelText: 'Tipe Lokasi'),
                    items: const <DropdownMenuItem<String>>[
                      DropdownMenuItem<String>(value: 'PINGGIR_JALAN', child: Text('Pinggir Jalan')),
                      DropdownMenuItem<String>(value: 'DALAM_PASAR', child: Text('Dalam Pasar')),
                      DropdownMenuItem<String>(value: 'KOMPLEK_PERUMAHAN', child: Text('Komplek Perumahan')),
                      DropdownMenuItem<String>(value: 'DALAM_GANG', child: Text('Dalam Gang')),
                    ],
                    onChanged: (String? v) {
                      if (v != null) setModalState(() => locationType = v);
                    },
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: paymentType,
                    decoration: const InputDecoration(labelText: 'Pembayaran'),
                    items: const <DropdownMenuItem<String>>[
                      DropdownMenuItem<String>(value: 'CASH', child: Text('CASH')),
                      DropdownMenuItem<String>(value: 'TOP', child: Text('TOP (Kredit 7 Hari)')),
                      DropdownMenuItem<String>(value: 'TRANSFER', child: Text('TRANSFER')),
                    ],
                    onChanged: (String? v) {
                      if (v != null) setModalState(() => paymentType = v);
                    },
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: visitWeek,
                    decoration: const InputDecoration(labelText: 'Pola Kunjungan'),
                    items: const <DropdownMenuItem<String>>[
                      DropdownMenuItem<String>(value: 'ALL_WEEK', child: Text('Setiap Minggu')),
                      DropdownMenuItem<String>(value: 'WEEK_GANJIL', child: Text('Minggu Ganjil')),
                      DropdownMenuItem<String>(value: 'WEEK_GENAP', child: Text('Minggu Genap')),
                    ],
                    onChanged: (String? v) {
                      if (v != null) setModalState(() => visitWeek = v);
                    },
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: taxType,
                    decoration: const InputDecoration(labelText: 'Status Pajak'),
                    items: const <DropdownMenuItem<String>>[
                      DropdownMenuItem<String>(value: 'NON_PKP', child: Text('NON_PKP (NIK 16 Digit)')),
                      DropdownMenuItem<String>(value: 'PKP', child: Text('PKP (NPWP 15/16 Digit)')),
                    ],
                    onChanged: (String? v) {
                      if (v != null) setModalState(() => taxType = v);
                    },
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: taxCtrl,
                    keyboardType: TextInputType.number,
                    validator: (String? v) =>
                        InputValidators.validateIndonesianTaxNumber(taxType, v, required: true),
                    decoration: InputDecoration(labelText: taxType == 'PKP' ? 'NPWP' : 'NIK (16 Digit)'),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      OutlinedButton.icon(
                        onPressed: () async {
                          try {
                            final VerifiedPosition captured =
                                await ref.read(locationSecurityProvider).captureCurrentPosition();
                            setModalState(() => pos = captured);
                          } catch (e) {
                            if (dCtx.mounted) {
                              ScaffoldMessenger.of(dCtx).showSnackBar(SnackBar(content: Text(e.toString())));
                            }
                          }
                        },
                        icon: const Icon(Icons.gps_fixed, size: 16),
                        label: Text(pos == null ? 'GPS Toko (Wajib)' : 'GPS Siap'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final String? uri = await CameraEvidenceService().captureCompressedPhotoDataUri();
                          if (uri != null) setModalState(() => storePhotoUri = uri);
                        },
                        icon: const Icon(Icons.storefront_outlined, size: 16),
                        label: Text(storePhotoUri == null ? 'Foto Toko (Wajib)' : 'Foto Toko OK'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final String? uri = await CameraEvidenceService().captureCompressedPhotoDataUri();
                          if (uri != null) setModalState(() => taxDocUri = uri);
                        },
                        icon: const Icon(Icons.badge_outlined, size: 16),
                        label: Text(taxDocUri == null ? 'Foto KTP/NPWP (Wajib)' : 'Dokumen OK'),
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
                    const SnackBar(content: Text('Ambil koordinat GPS toko terlebih dahulu.')),
                  );
                  return;
                }
                if (storePhotoUri == null || taxDocUri == null) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(content: Text('Foto toko dan foto dokumen KTP/NPWP wajib diambil.')),
                  );
                  return;
                }
                Navigator.of(ctx).pop(true);
              },
              child: Text(isRevise ? 'Kirim Revisi' : 'Ajukan NOO'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true && pos != null && storePhotoUri != null && taxDocUri != null) {
      try {
        final Map<String, Object?> locEv = <String, Object?>{
          'source': 'DEVICE_GPS',
          'verified': true,
          'accuracyMeters': pos!.accuracyMeters,
          'latitude': pos!.latitude,
          'longitude': pos!.longitude,
          'capturedAt': pos!.observedAt.toIso8601String(),
        };
        if (isRevise) {
          await ref.read(salesRepositoryProvider).reviseNooRegistration(
            readString(existing, 'id'),
            <String, Object?>{
              'updatedAt': readString(existing, 'updatedAt'),
              'revisionReason': revReasonCtrl.text.trim(),
              'name': InputValidators.sanitizeText(nameCtrl.text),
              'ownerName': InputValidators.sanitizeText(ownerCtrl.text),
              'address': InputValidators.sanitizeText(addrCtrl.text),
              'phone': InputValidators.normalizePhone(phoneCtrl.text),
              'taxType': taxType,
              'taxNumber': taxCtrl.text.trim(),
              'taxDocumentUrl': taxDocUri,
              'photoUrl': storePhotoUri,
              'latitude': pos!.latitude,
              'longitude': pos!.longitude,
              'locationEvidence': locEv,
              'channel': channel,
              'subChannel': subChannel,
              'locationType': locationType,
              'paymentType': paymentType,
              'termOfPaymentDays': paymentType == 'TOP' ? 7 : 0,
              'visitWeekSchedule': visitWeek,
              'area': areaCtrl.text.trim(),
              'city': cityCtrl.text.trim(),
            },
          );
        } else {
          await ref.read(salesRepositoryProvider).createNooRegistration(
                name: InputValidators.sanitizeText(nameCtrl.text),
                ownerName: InputValidators.sanitizeText(ownerCtrl.text),
                address: InputValidators.sanitizeText(addrCtrl.text),
                phone: InputValidators.normalizePhone(phoneCtrl.text),
                taxType: taxType,
                taxNumber: taxCtrl.text.trim(),
                latitude: pos!.latitude,
                longitude: pos!.longitude,
                photoDataUri: storePhotoUri!,
                taxDocumentUrl: taxDocUri!,
                locationEvidence: locEv,
                channel: channel,
                subChannel: subChannel,
                locationType: locationType,
                paymentType: paymentType,
                termOfPaymentDays: paymentType == 'TOP' ? 7 : 0,
                visitWeekSchedule: visitWeek,
                area: areaCtrl.text.trim(),
                city: cityCtrl.text.trim(),
              );
        }
        await _load();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(isRevise ? 'Revisi NOO berhasil dikirim.' : 'Pengajuan NOO berhasil dikirim.')),
          );
        }
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }

    nameCtrl.dispose();
    ownerCtrl.dispose();
    addrCtrl.dispose();
    phoneCtrl.dispose();
    areaCtrl.dispose();
    cityCtrl.dispose();
    taxCtrl.dispose();
    revReasonCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingStateView();
    if (_error != null) return ErrorStateView(message: _error!, onRetry: _load);

    final List<Map<String, Object?>> filtered = _items.where((Map<String, Object?> item) {
      final String status = readString(
        item,
        'registrationStatus',
        fallback: readString(item, 'status', fallback: 'SUBMITTED'),
      ).toUpperCase();
      if (_statusFilter != 'ALL' && status != _statusFilter) return false;
      return matchesSearchQuery(_query, <String>[
        readString(item, 'name'),
        readString(item, 'registrationCode'),
        readString(item, 'address'),
        readString(item, 'ownerName'),
        status,
      ]);
    }).toList();

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
          child: Column(
            children: <Widget>[
              SectionHeader(
                title: 'Registrasi Outlet Baru (${_items.length})',
                subtitle: 'Kelengkapan foto toko, KTP/NPWP & GPS terverifikasi.',
                trailing: AppButton(
                  label: 'Daftar NOO',
                  icon: Icons.add_business_outlined,
                  onPressed: () => _openCreateOrReviseNooDialog(),
                ),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: const <String>['ALL', 'SUBMITTED', 'SPV_APPROVED', 'REGISTERED_ACTIVE', 'REJECTED'].map((String s) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(s == 'ALL' ? 'Semua' : s),
                        selected: _statusFilter == s,
                        onSelected: (_) => setState(() => _statusFilter = s),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 8),
              AppSearchBar(
                controller: _searchCtrl,
                hintText: 'Cari nama toko, kode pengajuan, atau alamat...',
                countLabel: _query.trim().isNotEmpty
                    ? 'Menampilkan ${filtered.length} dari ${_items.length} NOO'
                    : null,
                onChanged: (String v) => setState(() => _query = v),
              ),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? const EmptyStateView(title: 'Belum ada pengajuan NOO')
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (BuildContext ctx, int idx) {
                      final Map<String, Object?> item = filtered[idx];
                      final String regStatus = readString(
                        item,
                        'registrationStatus',
                        fallback: readString(item, 'status', fallback: 'SUBMITTED'),
                      );
                      final String regCode = readString(item, 'registrationCode');
                      final String rejectionNote = readString(item, 'rejectionNote');

                      return AppCard(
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
                                StatusBadge.fromStatus(regStatus),
                              ],
                            ),
                            if (regCode.isNotEmpty) ...<Widget>[
                              const SizedBox(height: 2),
                              Text(regCode, style: const TextStyle(fontSize: 12, color: AppTheme.primary)),
                            ],
                            const SizedBox(height: 4),
                            Text(
                              readString(item, 'address', fallback: '-'),
                              style: const TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant),
                            ),
                            if (regStatus == 'REJECTED' && rejectionNote.isNotEmpty && rejectionNote != '-') ...<Widget>[
                              const SizedBox(height: 4),
                              Text(
                                'Catatan Penolakan: $rejectionNote',
                                style: const TextStyle(fontSize: 12, color: AppTheme.error),
                              ),
                            ],
                            if (regStatus == 'REJECTED') ...<Widget>[
                              const SizedBox(height: 8),
                              OutlinedButton.icon(
                                onPressed: () => _openCreateOrReviseNooDialog(existing: item),
                                icon: const Icon(Icons.edit_outlined, size: 16),
                                label: const Text('Revisi Pengajuan'),
                              ),
                            ],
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
