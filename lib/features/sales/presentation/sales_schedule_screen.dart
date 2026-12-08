import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/security/input_validators.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/json_helpers.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_search_bar.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/status_badge.dart';
import '../data/sales_repository.dart';

class SalesScheduleScreen extends ConsumerStatefulWidget {
  const SalesScheduleScreen({super.key});

  @override
  ConsumerState<SalesScheduleScreen> createState() => _SalesScheduleScreenState();
}

class _SalesScheduleScreenState extends ConsumerState<SalesScheduleScreen> {
  bool _loading = true;
  String? _error;
  String _query = '';
  late final TextEditingController _searchCtrl;
  List<Map<String, Object?>> _templates = const <Map<String, Object?>>[];
  List<Map<String, Object?>> _outlets = const <Map<String, Object?>>[];

  static const Map<int, String> _dayNames = <int, String>{
    1: 'Senin',
    2: 'Selasa',
    3: 'Rabu',
    4: 'Kamis',
    5: 'Jumat',
    6: 'Sabtu',
  };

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
      final SalesRepository repo = ref.read(salesRepositoryProvider);
      final List<List<Map<String, Object?>>> res = await Future.wait(<Future<List<Map<String, Object?>>>>[
        repo.getPjpTemplates(),
        repo.getOutlets(),
      ]);
      if (mounted) {
        setState(() {
          _templates = res[0];
          _outlets = res[1];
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

  Future<void> _openMaps(double? lat, double? lng) async {
    if (lat == null || lng == null) return;
    final Uri? uri = InputValidators.buildGoogleMapsDirectionsUri(lat, lng);
    if (uri != null) await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingStateView(message: 'Memuat jadwal & direktori outlet...');
    if (_error != null) return ErrorStateView(message: _error!, onRetry: _load);

    final List<Map<String, Object?>> filteredOutlets = _outlets.where((Map<String, Object?> o) {
      return matchesSearchQuery(_query, <String>[
        readString(o, 'name'),
        readString(o, 'outletCode'),
        readString(o, 'address'),
      ]);
    }).toList();

    return DefaultTabController(
      length: 2,
      child: Column(
        children: <Widget>[
          TabBar(
            tabs: <Tab>[
              Tab(text: 'Jadwal PJP (${_templates.length})'),
              Tab(text: 'Direktori Outlet (${_outlets.length})'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: <Widget>[
                RefreshIndicator(
                  onRefresh: _load,
                  child: _templates.isEmpty
                      ? const EmptyStateView(title: 'Belum ada template jadwal mingguan')
                      : ListView.separated(
                          padding: const EdgeInsets.all(14),
                          itemCount: _templates.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 10),
                          itemBuilder: (BuildContext ctx, int idx) {
                            final Map<String, Object?> tpl = _templates[idx];
                            final int dow = readInt(tpl, 'dayOfWeek', fallback: 1);
                            final String weekType = readString(tpl, 'weekType', fallback: 'ALL');
                            final List<Map<String, Object?>> stops = asJsonList(tpl['stops']);
                            return AppCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Row(
                                    children: <Widget>[
                                      Expanded(
                                        child: Text(
                                          _dayNames[dow] ?? 'Hari $dow',
                                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                                        ),
                                      ),
                                      StatusBadge(label: '$weekType • ${stops.length} toko', tone: BadgeTone.primary),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  ...stops.take(10).map((Map<String, Object?> s) {
                                    final Map<String, Object?> outlet = asJsonMap(s['outlet']);
                                    return Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Text(
                                        '${readInt(s, 'sequence', fallback: 1)}. ${readString(outlet, 'name', fallback: '-')}',
                                        style: const TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant),
                                      ),
                                    );
                                  }),
                                ],
                              ),
                            );
                          },
                        ),
                ),
                Column(
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
                      child: AppSearchBar(
                        controller: _searchCtrl,
                        hintText: 'Cari nama outlet, kode, atau alamat...',
                        countLabel: _query.trim().isNotEmpty
                            ? 'Menampilkan ${filteredOutlets.length} dari ${_outlets.length} outlet'
                            : null,
                        onChanged: (String v) => setState(() => _query = v),
                      ),
                    ),
                    Expanded(
                      child: filteredOutlets.isEmpty
                          ? const EmptyStateView(title: 'Outlet tidak ditemukan')
                          : RefreshIndicator(
                              onRefresh: _load,
                              child: ListView.separated(
                                padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
                                itemCount: filteredOutlets.length,
                                separatorBuilder: (_, _) => const SizedBox(height: 8),
                                itemBuilder: (BuildContext ctx, int idx) {
                                  final Map<String, Object?> o = filteredOutlets[idx];
                                  final double? lat = readDoubleOrNull(o, 'latitude');
                                  final double? lng = readDoubleOrNull(o, 'longitude');
                                  return AppCard(
                                    child: Row(
                                      children: <Widget>[
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: <Widget>[
                                              Text(readString(o, 'name'), style: const TextStyle(fontWeight: FontWeight.w700)),
                                              Text(
                                                '${readString(o, 'outletCode')} • ${readString(o, 'address', fallback: '-')}',
                                                style: const TextStyle(fontSize: 12, color: AppTheme.onSurfaceVariant),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (lat != null && lng != null)
                                          IconButton(
                                            icon: const Icon(Icons.directions_outlined, color: AppTheme.primary),
                                            onPressed: () => _openMaps(lat, lng),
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
              ],
            ),
          ),
        ],
      ),
    );
  }
}
