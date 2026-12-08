import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/json_helpers.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_search_bar.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/status_badge.dart';
import '../../common/data/shared_ops_repository.dart';
import '../data/admin_repository.dart';

class AdminReportsScreen extends ConsumerStatefulWidget {
  const AdminReportsScreen({super.key});

  @override
  ConsumerState<AdminReportsScreen> createState() => _AdminReportsScreenState();
}

class _AdminReportsScreenState extends ConsumerState<AdminReportsScreen> {
  bool _loading = true;
  String? _error;
  String _query = '';
  late final TextEditingController _searchCtrl;
  Map<String, Object?> _dashboard = const <String, Object?>{};
  Map<String, Object?> _dailyCalls = const <String, Object?>{};
  Map<String, Object?> _weekly = const <String, Object?>{};
  Map<String, Object?> _mtd = const <String, Object?>{};
  List<Map<String, Object?>> _attendanceReport = const <Map<String, Object?>>[];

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
      final AdminRepository admin = ref.read(adminRepositoryProvider);
      final SharedOpsRepository ops = ref.read(sharedOpsRepositoryProvider);
      final List<Object> res = await Future.wait(<Future<Object>>[
        admin.getDashboardReport(),
        admin.getDailyCalls(),
        admin.getWeeklyReport().catchError((_) => const <String, Object?>{}),
        admin.getMtdReport().catchError((_) => const <String, Object?>{}),
        ops.getAttendanceReport().catchError((_) => const <Map<String, Object?>>[]),
      ]);
      if (mounted) {
        setState(() {
          _dashboard = res[0] as Map<String, Object?>;
          _dailyCalls = res[1] as Map<String, Object?>;
          _weekly = res[2] as Map<String, Object?>;
          _mtd = res[3] as Map<String, Object?>;
          _attendanceReport = res[4] as List<Map<String, Object?>>;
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
    if (_loading) return const LoadingStateView();
    if (_error != null) return ErrorStateView(message: _error!, onRetry: _load);

    final Map<String, Object?> pjp = asJsonMap(_dashboard['pjp']);
    final Map<String, Object?> stops = asJsonMap(_dashboard['stops']);
    final Map<String, Object?> regs = asJsonMap(_dashboard['registrations']);
    final Map<String, Object?> rc = asJsonMap(_dashboard['routeChanges']);
    final List<Map<String, Object?>> salesmanSummaries =
        asJsonList(_dailyCalls['salesmanSummaries']);

    final List<Map<String, Object?>> filteredSummaries = salesmanSummaries.where((Map<String, Object?> s) {
      return matchesSearchQuery(_query, <String>[
        readString(s, 'salesmanName'),
        readString(s, 'clusterName'),
      ]);
    }).toList();

    return DefaultTabController(
      length: 4,
      child: Column(
        children: <Widget>[
          const TabBar(
            isScrollable: true,
            tabs: <Tab>[
              Tab(text: 'Ringkasan'),
              Tab(text: 'Daily Call'),
              Tab(text: 'Mingguan & MTD'),
              Tab(text: 'Absensi Staf'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: <Widget>[
                RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(14),
                    children: <Widget>[
                      _MetricCard(
                        title: 'Pelaksanaan PJP',
                        primary: '${readInt(pjp, 'completed')} / ${readInt(pjp, 'total')} Selesai',
                        secondary: 'Tingkat penyelesaian: ${readInt(pjp, 'completionRate')}%',
                      ),
                      const SizedBox(height: 10),
                      _MetricCard(
                        title: 'Realisasi Kunjungan Stop',
                        primary: '${readInt(stops, 'visited')} / ${readInt(stops, 'total')} Dikunjungi',
                        secondary: 'Skipped: ${readInt(stops, 'skipped')} • Realisasi: ${readInt(stops, 'realizationRate')}%',
                      ),
                      const SizedBox(height: 10),
                      _MetricCard(
                        title: 'Registrasi Outlet Baru (NOO)',
                        primary: '${readInt(regs, 'active')} Aktif dari ${readInt(regs, 'total')} Pengajuan',
                        secondary: 'Menunggu persetujuan: ${readInt(regs, 'pending')}',
                      ),
                      const SizedBox(height: 10),
                      _MetricCard(
                        title: 'Perubahan Rute / Toko Tutup',
                        primary: '${readInt(rc, 'total')} Laporan',
                        secondary: 'Pantau persetujuan pada tab Approval.',
                      ),
                    ],
                  ),
                ),
                Column(
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
                      child: AppSearchBar(
                        controller: _searchCtrl,
                        hintText: 'Cari nama sales atau cluster...',
                        onChanged: (String v) => setState(() => _query = v),
                      ),
                    ),
                    Expanded(
                      child: filteredSummaries.isEmpty
                          ? const EmptyStateView(title: 'Belum ada data Daily Call')
                          : RefreshIndicator(
                              onRefresh: _load,
                              child: ListView.separated(
                                padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
                                itemCount: filteredSummaries.length,
                                separatorBuilder: (_, _) => const SizedBox(height: 8),
                                itemBuilder: (BuildContext ctx, int idx) {
                                  final Map<String, Object?> s = filteredSummaries[idx];
                                  final num omzet = readDoubleOrNull(s, 'totalOmzet') ?? 0;
                                  return AppCard(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Row(
                                          children: <Widget>[
                                            Expanded(
                                              child: Text(
                                                readString(s, 'salesmanName', fallback: 'Sales'),
                                                style: const TextStyle(fontWeight: FontWeight.w700),
                                              ),
                                            ),
                                            StatusBadge(
                                              label: '${readInt(s, 'actualCalls')} / ${readInt(s, 'planCalls')} Call',
                                              tone: BadgeTone.primary,
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${readString(s, 'clusterName', fallback: '-')} • EC: ${readInt(s, 'effectiveCalls')} • SKU: ${readInt(s, 'totalSkuSold')}',
                                          style: const TextStyle(fontSize: 12, color: AppTheme.onSurfaceVariant),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Omzet: ${AppFormatters.rupiah(omzet)}',
                                          style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.primary),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ),
                    ),
                  ],
                ),
                RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(14),
                    children: <Widget>[
                      _SummaryJsonCard(title: 'Rekap Mingguan', map: _weekly),
                      const SizedBox(height: 10),
                      _SummaryJsonCard(title: 'Rekap Month-to-Date (MTD)', map: _mtd),
                    ],
                  ),
                ),
                RefreshIndicator(
                  onRefresh: _load,
                  child: _attendanceReport.isEmpty
                      ? const EmptyStateView(title: 'Belum ada data absensi staf hari ini')
                      : ListView.separated(
                          padding: const EdgeInsets.all(14),
                          itemCount: _attendanceReport.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (BuildContext ctx, int idx) {
                            final Map<String, Object?> row = _attendanceReport[idx];
                            final Map<String, Object?> user = asJsonMap(row['user']);
                            final Map<String, Object?> summary = asJsonMap(row['attendanceSummary']);
                            return AppCard(
                              child: Row(
                                children: <Widget>[
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          readString(user, 'name', fallback: readString(row, 'name', fallback: 'Staf')),
                                          style: const TextStyle(fontWeight: FontWeight.w700),
                                        ),
                                        Text(
                                          'Role: ${readString(user, 'role', fallback: '-')}',
                                          style: const TextStyle(fontSize: 12, color: AppTheme.onSurfaceVariant),
                                        ),
                                      ],
                                    ),
                                  ),
                                  StatusBadge.fromStatus(
                                    readString(summary, 'status', fallback: readString(row, 'status', fallback: 'ACTIVE')),
                                  ),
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

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.title, required this.primary, required this.secondary});

  final String title;
  final String primary;
  final String secondary;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(title, style: const TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant)),
          const SizedBox(height: 4),
          Text(primary, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppTheme.primary)),
          const SizedBox(height: 2),
          Text(secondary, style: const TextStyle(fontSize: 12, color: AppTheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}

class _SummaryJsonCard extends StatelessWidget {
  const _SummaryJsonCard({required this.title, required this.map});

  final String title;
  final Map<String, Object?> map;

  @override
  Widget build(BuildContext context) {
    final List<MapEntry<String, Object?>> scalarEntries = map.entries
        .where((MapEntry<String, Object?> e) => e.value is! Map && e.value is! List)
        .take(10)
        .toList();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(height: 8),
          if (scalarEntries.isEmpty)
            const Text('Data periodik tersedia pada laporan agregat.', style: TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant))
          else
            ...scalarEntries.map((MapEntry<String, Object?> e) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: <Widget>[
                      Expanded(child: Text(e.key, style: const TextStyle(fontSize: 12, color: AppTheme.onSurfaceVariant))),
                      Text('${e.value}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                    ],
                  ),
                )),
        ],
      ),
    );
  }
}
