import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/json_helpers.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/state_views.dart';
import '../data/admin_repository.dart';

class AdminHomeScreen extends ConsumerStatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  ConsumerState<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends ConsumerState<AdminHomeScreen> {
  bool _loading = true;
  String? _error;
  int _pendingOrders = 0;
  int _pendingNoo = 0;
  int _draftPackings = 0;
  int _outletsCount = 0;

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
      final AdminRepository repo = ref.read(adminRepositoryProvider);
      final List<List<Map<String, Object?>>> res = await Future.wait(<Future<List<Map<String, Object?>>>>[
        repo.getOrders(),
        repo.getNooRegistrations(),
        repo.getPackingLists(),
        repo.getOutlets(),
      ]);
      if (mounted) {
        setState(() {
          _pendingOrders = res[0]
              .where((Map<String, Object?> e) => readString(e, 'status').toUpperCase() == 'PENDING_APPROVAL')
              .length;
          _pendingNoo = res[1]
              .where((Map<String, Object?> e) {
                final String st =
                    readString(e, 'registrationStatus', fallback: readString(e, 'status')).toUpperCase();
                return st == 'SUBMITTED' || st == 'SPV_APPROVED';
              })
              .length;
          _draftPackings = res[2]
              .where((Map<String, Object?> e) => readString(e, 'status').toUpperCase() == 'DRAFT')
              .length;
          _outletsCount = res[3].length;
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

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingStateView(message: 'Memuat Hub Admin...');
    if (_error != null) return ErrorStateView(message: _error!, onRetry: _load);

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: <Widget>[
          const SectionHeader(
            title: 'Hub Utama Admin',
            subtitle: 'Ringkasan antrean persetujuan, packing list, dan modul sistem.',
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.55,
            children: <Widget>[
              _AdminMetric(
                label: 'Order Menunggu',
                value: '$_pendingOrders',
                color: AppTheme.warning,
                onTap: () => context.go('/admin/approvals'),
              ),
              _AdminMetric(
                label: 'NOO Perlu Tindakan',
                value: '$_pendingNoo',
                color: AppTheme.primary,
                onTap: () => context.go('/admin/approvals'),
              ),
              _AdminMetric(
                label: 'Packing Draft',
                value: '$_draftPackings',
                color: AppTheme.brandNavy,
                onTap: () => context.go('/admin/packing'),
              ),
              _AdminMetric(
                label: 'Master Outlet',
                value: '$_outletsCount',
                color: AppTheme.success,
                onTap: () => context.go('/admin/master'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const SectionHeader(
            title: 'Modul Operasional Web',
            subtitle: 'Akses seluruh modul manajemen CV. Sinar Anugrah.',
          ),
          const SizedBox(height: 10),
          _AdminModuleCard(
            icon: Icons.inventory_2_outlined,
            title: 'Packing List & Monitor Pengiriman',
            subtitle: 'Buat packing dari order disetujui, rilis ke gudang, dan pantau trip.',
            onTap: () => context.go('/admin/packing'),
          ),
          const SizedBox(height: 8),
          _AdminModuleCard(
            icon: Icons.assignment_late_outlined,
            title: 'Perlu Tindakan',
            subtitle: 'Tinjau tenggat, penanggung jawab, dan eskalasi lintas modul.',
            onTap: () => context.go('/admin/attention'),
          ),
          const SizedBox(height: 8),
          _AdminModuleCard(
            icon: Icons.store_mall_directory_outlined,
            title: 'Validasi & Audit Outlet',
            subtitle: 'Buka tinjauan lokasi outlet dan tugaskan pemeriksaan ke sales.',
            onTap: () => context.go('/admin/validation'),
          ),
          const SizedBox(height: 8),
          _AdminModuleCard(
            icon: Icons.local_shipping_outlined,
            title: 'Armada & Servis Kendaraan',
            subtitle: 'Kelola kendaraan, kapasitas karton/berat, kondisi, dan riwayat servis.',
            onTap: () => context.go('/admin/vehicles'),
          ),
          const SizedBox(height: 8),
          _AdminModuleCard(
            icon: Icons.map_outlined,
            title: 'Live GPS, Tim & Rencana PJP',
            subtitle: 'Pantau posisi live sales, anggota tim, klaster, dan jadwal PJP.',
            onTap: () => context.go('/admin/team'),
          ),
          const SizedBox(height: 8),
          _AdminModuleCard(
            icon: Icons.settings_outlined,
            title: 'Pengaturan Kebijakan Sistem',
            subtitle: 'Konfigurasi parameter geofence, pajak, foto bukti, dan mode PJP.',
            onTap: () => context.go('/admin/config'),
          ),
        ],
      ),
    );
  }
}

class _AdminMetric extends StatelessWidget {
  const _AdminMetric({
    required this.label,
    required this.value,
    required this.color,
    required this.onTap,
  });

  final String label;
  final String value;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: color)),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}

class _AdminModuleCard extends StatelessWidget {
  const _AdminModuleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: AppCard(
        child: Row(
          children: <Widget>[
            Icon(icon, color: AppTheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(subtitle, style: const TextStyle(fontSize: 12, color: AppTheme.onSurfaceVariant)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppTheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}
