import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/security/input_validators.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/json_helpers.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/status_badge.dart';
import '../data/supervisor_repository.dart';

class SupervisorTeamScreen extends ConsumerStatefulWidget {
  const SupervisorTeamScreen({super.key});

  @override
  ConsumerState<SupervisorTeamScreen> createState() => _SupervisorTeamScreenState();
}

class _SupervisorTeamScreenState extends ConsumerState<SupervisorTeamScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, Object?>> _locations = const <Map<String, Object?>>[];
  List<Map<String, Object?>> _clusters = const <Map<String, Object?>>[];
  List<Map<String, Object?>> _plans = const <Map<String, Object?>>[];
  List<Map<String, Object?>> _teamSales = const <Map<String, Object?>>[];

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
      final SupervisorRepository repo = ref.read(supervisorRepositoryProvider);
      final List<Object> res = await Future.wait(<Future<Object>>[
        repo.getLiveLocations(),
        repo.getClusters(),
        repo.getPjpPlans(),
        repo.getTeams(),
      ]);
      final Map<String, Object?> teams = res[3] as Map<String, Object?>;
      if (mounted) {
        setState(() {
          _locations = res[0] as List<Map<String, Object?>>;
          _clusters = res[1] as List<Map<String, Object?>>;
          _plans = res[2] as List<Map<String, Object?>>;
          _teamSales = asJsonList(teams['sales']);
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

  Future<void> _publishPlan(Map<String, Object?> plan) async {
    final TextEditingController noteCtrl = TextEditingController(text: 'Diterbitkan dari aplikasi Supervisor.');
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Terbitkan Rencana PJP'),
        content: TextField(
          controller: noteCtrl,
          maxLines: 2,
          decoration: const InputDecoration(labelText: 'Catatan penerbitan (min. 5 karakter)'),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
          ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Terbitkan')),
        ],
      ),
    );
    if (ok == true && noteCtrl.text.trim().length >= 5) {
      try {
        await ref.read(supervisorRepositoryProvider).publishPjpPlan(
              readString(plan, 'id'),
              readInt(plan, 'revision', fallback: 1),
              noteCtrl.text,
            );
        await _load();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Rencana PJP berhasil diterbitkan.')),
          );
        }
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    noteCtrl.dispose();
  }

  Future<void> _openPin(double? lat, double? lng) async {
    if (lat == null || lng == null) return;
    final Uri? uri = InputValidators.buildGoogleMapsDirectionsUri(lat, lng);
    if (uri != null) await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingStateView();
    if (_error != null) return ErrorStateView(message: _error!, onRetry: _load);

    return DefaultTabController(
      length: 3,
      child: Column(
        children: <Widget>[
          TabBar(
            tabs: <Tab>[
              Tab(text: 'Live GPS (${_locations.length})'),
              Tab(text: 'Tim & Klaster (${_clusters.length})'),
              Tab(text: 'Rencana PJP (${_plans.length})'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: <Widget>[
                RefreshIndicator(
                  onRefresh: _load,
                  child: _locations.isEmpty
                      ? const EmptyStateView(title: 'Belum ada posisi GPS tim')
                      : ListView.separated(
                          padding: const EdgeInsets.all(14),
                          itemCount: _locations.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (BuildContext ctx, int idx) {
                            final Map<String, Object?> loc = _locations[idx];
                            final double? lat = readDoubleOrNull(loc, 'latitude');
                            final double? lng = readDoubleOrNull(loc, 'longitude');
                            final Map<String, Object?> pjp = asJsonMap(loc['pjpProgress']);
                            final int done = readInt(pjp, 'completedStops');
                            final int total = readInt(pjp, 'totalStops');

                            return AppCard(
                              child: Row(
                                children: <Widget>[
                                  const Icon(Icons.person_pin_circle_outlined, color: AppTheme.primary),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          readString(loc, 'salesName', fallback: readString(loc, 'name', fallback: 'Sales')),
                                          style: const TextStyle(fontWeight: FontWeight.w700),
                                        ),
                                        Text(
                                          'Progres PJP: $done / $total • ${readString(loc, 'clusterName', fallback: '-')}',
                                          style: const TextStyle(fontSize: 12, color: AppTheme.primary),
                                        ),
                                        Text(
                                          'GPS: ${lat?.toStringAsFixed(5) ?? '-'}, ${lng?.toStringAsFixed(5) ?? '-'}',
                                          style: const TextStyle(fontSize: 12, color: AppTheme.onSurfaceVariant),
                                        ),
                                        Text(
                                          'Update: ${AppFormatters.shortDate(readString(loc, 'lastUpdated'))}',
                                          style: const TextStyle(fontSize: 11, color: AppTheme.onSurfaceVariant),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (lat != null && lng != null)
                                    IconButton(
                                      icon: const Icon(Icons.map_outlined, color: AppTheme.primary),
                                      onPressed: () => _openPin(lat, lng),
                                    ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
                RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(14),
                    children: <Widget>[
                      const Text('Anggota Tim Sales', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                      const SizedBox(height: 8),
                      ..._teamSales.map((Map<String, Object?> s) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: AppCard(
                              child: Row(
                                children: <Widget>[
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(readString(s, 'name'), style: const TextStyle(fontWeight: FontWeight.w700)),
                                        Text(
                                          '${readString(s, 'staffCode')} • ${readString(s, 'email')}',
                                          style: const TextStyle(fontSize: 12, color: AppTheme.onSurfaceVariant),
                                        ),
                                      ],
                                    ),
                                  ),
                                  StatusBadge(label: readString(s, 'role', fallback: 'SALES'), tone: BadgeTone.primary),
                                ],
                              ),
                            ),
                          )),
                      const SizedBox(height: 12),
                      const Text('Master Klaster', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                      const SizedBox(height: 8),
                      ..._clusters.map((Map<String, Object?> cl) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: AppCard(
                              child: ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(Icons.hub_outlined, color: AppTheme.brandNavy),
                                title: Text(readString(cl, 'name', fallback: 'Cluster')),
                                subtitle: Text(
                                  '${readString(cl, 'region', fallback: readString(cl, 'code'))} • ${readInt(cl, 'outletCount')} outlet',
                                ),
                              ),
                            ),
                          )),
                    ],
                  ),
                ),
                RefreshIndicator(
                  onRefresh: _load,
                  child: _plans.isEmpty
                      ? const EmptyStateView(title: 'Belum ada rencana PJP')
                      : ListView.separated(
                          padding: const EdgeInsets.all(14),
                          itemCount: _plans.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (BuildContext ctx, int idx) {
                            final Map<String, Object?> plan = _plans[idx];
                            final String status = readString(plan, 'status', fallback: 'DRAFT');
                            return AppCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Row(
                                    children: <Widget>[
                                      Expanded(
                                        child: Text(
                                          readString(plan, 'name', fallback: 'Rencana PJP'),
                                          style: const TextStyle(fontWeight: FontWeight.w700),
                                        ),
                                      ),
                                      StatusBadge.fromStatus(status),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Periode: ${readString(plan, 'startsOn')} s/d ${readString(plan, 'endsOn')} • Rev ${readInt(plan, 'revision', fallback: 1)}',
                                    style: const TextStyle(fontSize: 12, color: AppTheme.onSurfaceVariant),
                                  ),
                                  if (status == 'DRAFT') ...<Widget>[
                                    const SizedBox(height: 8),
                                    ElevatedButton(
                                      onPressed: () => _publishPlan(plan),
                                      child: const Text('Terbitkan Rencana PJP'),
                                    ),
                                  ],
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
