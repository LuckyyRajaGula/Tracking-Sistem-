import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/json_helpers.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/state_views.dart';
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
      final List<List<Map<String, Object?>>> res = await Future.wait(<Future<List<Map<String, Object?>>>>[
        repo.getLiveLocations(),
        repo.getClusters(),
      ]);
      if (mounted) {
        setState(() {
          _locations = res[0];
          _clusters = res[1];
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

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: <Widget>[
          const SectionHeader(title: 'Live GPS Tim Sales'),
          const SizedBox(height: 10),
          if (_locations.isEmpty)
            const EmptyStateView(title: 'Belum ada data posisi GPS tim')
          else
            ..._locations.map((Map<String, Object?> loc) {
              final double? lat = readDoubleOrNull(loc, 'latitude');
              final double? lng = readDoubleOrNull(loc, 'longitude');
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppCard(
                  child: Row(
                    children: <Widget>[
                      const Icon(Icons.person_pin_circle_outlined, color: AppTheme.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              readString(loc, 'name', fallback: 'Sales'),
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            Text(
                              'Koordinat: ${lat?.toStringAsFixed(5) ?? '-'}, ${lng?.toStringAsFixed(5) ?? '-'}',
                              style: const TextStyle(fontSize: 12, color: AppTheme.onSurfaceVariant),
                            ),
                            Text(
                              'Update: ${AppFormatters.shortDate(readString(loc, 'locationUpdatedAt'))}',
                              style: const TextStyle(fontSize: 11, color: AppTheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          const SizedBox(height: 16),
          const SectionHeader(title: 'Master Cluster'),
          const SizedBox(height: 10),
          if (_clusters.isEmpty)
            const EmptyStateView(title: 'Belum ada cluster terdaftar')
          else
            ..._clusters.map((Map<String, Object?> cl) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppCard(
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.hub_outlined, color: AppTheme.brandNavy),
                    title: Text(readString(cl, 'name', fallback: 'Cluster')),
                    subtitle: Text(readString(cl, 'area', fallback: readString(cl, 'code'))),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
