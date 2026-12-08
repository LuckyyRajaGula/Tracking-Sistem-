import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/json_helpers.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_search_bar.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/status_badge.dart';
import '../data/shared_ops_repository.dart';

class OutletValidationScreen extends ConsumerStatefulWidget {
  const OutletValidationScreen({super.key});

  @override
  ConsumerState<OutletValidationScreen> createState() => _OutletValidationScreenState();
}

class _OutletValidationScreenState extends ConsumerState<OutletValidationScreen> {
  bool _loading = true;
  String? _error;
  String _query = '';
  late final TextEditingController _searchCtrl;
  Map<String, Object?> _summary = const <String, Object?>{};
  List<Map<String, Object?>> _reviews = const <Map<String, Object?>>[];
  List<Map<String, Object?>> _tasks = const <Map<String, Object?>>[];
  List<Map<String, Object?>> _outlets = const <Map<String, Object?>>[];
  List<Map<String, Object?>> _users = const <Map<String, Object?>>[];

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
      final SharedOpsRepository ops = ref.read(sharedOpsRepositoryProvider);
      final List<Object> res = await Future.wait(<Future<Object>>[
        ops.getOutletValidationSummary(),
        ops.getOutletReviews(),
        ops.getFieldTasks(),
        ops.getOutlets(),
        ops.getTeamSales(),
      ]);
      if (mounted) {
        setState(() {
          _summary = res[0] as Map<String, Object?>;
          _reviews = res[1] as List<Map<String, Object?>>;
          _tasks = res[2] as List<Map<String, Object?>>;
          _outlets = res[3] as List<Map<String, Object?>>;
          _users = res[4] as List<Map<String, Object?>>;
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

  Future<void> _openNewReviewDialog() async {
    if (_outlets.isEmpty) return;
    String selectedOutletId = readString(_outlets.first, 'id');
    final TextEditingController reasonCtrl = TextEditingController();
    final List<SearchablePickerOption> options = _outlets
        .map(
          (Map<String, Object?> o) => SearchablePickerOption(
            id: readString(o, 'id'),
            title: readString(o, 'name'),
            subtitle: readString(o, 'address'),
            trailing: readString(o, 'outletCode'),
          ),
        )
        .toList();

    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext dCtx, StateSetter setDState) => AlertDialog(
          title: const Text('Buka Tinjauan Validasi Outlet'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              InkWell(
                onTap: () async {
                  final SearchablePickerOption? picked = await showSearchablePickerSheet(
                    context: dCtx,
                    title: 'Pilih Outlet',
                    searchHint: 'Cari nama atau kode outlet...',
                    options: options,
                    selectedId: selectedOutletId,
                  );
                  if (picked != null) setDState(() => selectedOutletId = picked.id);
                },
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Outlet', suffixIcon: Icon(Icons.search)),
                  child: Text(
                    options.firstWhere((SearchablePickerOption o) => o.id == selectedOutletId).title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: reasonCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Alasan validasi (min. 10 karakter)'),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
            ElevatedButton(
              onPressed: () {
                if (reasonCtrl.text.trim().length < 10) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(content: Text('Alasan validasi minimal 10 karakter.')),
                  );
                  return;
                }
                Navigator.of(ctx).pop(true);
              },
              child: const Text('Buat Review'),
            ),
          ],
        ),
      ),
    );

    if (ok == true) {
      try {
        await ref.read(sharedOpsRepositoryProvider).openOutletReview(selectedOutletId, reasonCtrl.text);
        await _load();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    reasonCtrl.dispose();
  }

  Future<void> _assignFieldTaskDialog(Map<String, Object?> review) async {
    final List<Map<String, Object?>> salesUsers = _users;
    if (salesUsers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak ada akun Sales untuk ditugaskan.')),
      );
      return;
    }
    String selectedOwnerId = readString(salesUsers.first, 'id');
    final TextEditingController instrCtrl = TextEditingController(
      text: 'Verifikasi papan nama toko, alamat, serta ambil foto dan GPS tepat di depan gerai.',
    );

    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext dCtx, StateSetter setDState) => AlertDialog(
          title: const Text('Tugaskan Pemeriksaan Lapangan'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              DropdownButtonFormField<String>(
                initialValue: selectedOwnerId,
                decoration: const InputDecoration(labelText: 'Salesman Pelaksana'),
                items: salesUsers
                    .map(
                      (Map<String, Object?> u) => DropdownMenuItem<String>(
                        value: readString(u, 'id'),
                        child: Text(readString(u, 'name')),
                      ),
                    )
                    .toList(),
                onChanged: (String? v) {
                  if (v != null) setDState(() => selectedOwnerId = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: instrCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Instruksi lapangan (min. 10 karakter)'),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
            ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Tugaskan')),
          ],
        ),
      ),
    );

    if (ok == true && instrCtrl.text.trim().length >= 10) {
      try {
        final String outletId = readString(review, 'outletId');
        final String reviewId = readString(review, 'id');
        final int revision = readInt(review, 'revision', fallback: 1);
        await ref.read(sharedOpsRepositoryProvider).assignOutletFieldTask(
          outletId,
          reviewId,
          <String, Object?>{
            'revision': revision,
            'ownerId': selectedOwnerId,
            'reviewerId': readString(review, 'ownerId'),
            'instructions': instrCtrl.text.trim(),
          },
        );
        await _load();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    instrCtrl.dispose();
  }

  Future<void> _decideFieldTask(Map<String, Object?> task, String action) async {
    final TextEditingController reasonCtrl = TextEditingController();
    final bool needsReason = action == 'RETURN';
    bool? proceed = !needsReason;
    if (needsReason) {
      proceed = await showDialog<bool>(
        context: context,
        builder: (BuildContext ctx) => AlertDialog(
          title: const Text('Kembalikan Tugas Lapangan'),
          content: TextField(
            controller: reasonCtrl,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Catatan revisi (min. 10 karakter)'),
          ),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
            ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Kirim')),
          ],
        ),
      );
    }

    if (proceed == true) {
      try {
        await ref.read(sharedOpsRepositoryProvider).actOnFieldTask(
          readString(task, 'id'),
          <String, Object?>{
            'action': action,
            'revision': readInt(task, 'revision', fallback: 1),
            if (needsReason) 'reason': reasonCtrl.text.trim(),
          },
        );
        await _load();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    reasonCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingStateView(message: 'Memuat validasi outlet...');
    if (_error != null) return ErrorStateView(message: _error!, onRetry: _load);

    final List<Map<String, Object?>> filteredReviews = _reviews.where((Map<String, Object?> r) {
      final Map<String, Object?> outlet = asJsonMap(r['outlet']);
      return matchesSearchQuery(_query, <String>[
        readString(outlet, 'name'),
        readString(outlet, 'outletCode'),
        readString(r, 'reason'),
        readString(r, 'status'),
      ]);
    }).toList();

    return DefaultTabController(
      length: 2,
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
            child: Column(
              children: <Widget>[
                SectionHeader(
                  title: 'Validasi & Audit Outlet',
                  subtitle:
                      'Valid: ${readInt(_summary, 'validCount')} • Perlu Tinjau: ${readInt(_summary, 'reviewCount')}',
                  trailing: AppButton(
                    label: 'Buka Review',
                    icon: Icons.add_location_alt_outlined,
                    onPressed: _openNewReviewDialog,
                  ),
                ),
                const SizedBox(height: 8),
                AppSearchBar(
                  controller: _searchCtrl,
                  hintText: 'Cari outlet atau status validasi...',
                  onChanged: (String v) => setState(() => _query = v),
                ),
              ],
            ),
          ),
          TabBar(
            tabs: <Tab>[
              Tab(text: 'Tinjauan (${filteredReviews.length})'),
              Tab(text: 'Tugas Lapangan (${_tasks.length})'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: <Widget>[
                RefreshIndicator(
                  onRefresh: _load,
                  child: filteredReviews.isEmpty
                      ? const EmptyStateView(title: 'Tidak ada tinjauan outlet')
                      : ListView.separated(
                          padding: const EdgeInsets.all(14),
                          itemCount: filteredReviews.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (BuildContext ctx, int idx) {
                            final Map<String, Object?> rev = filteredReviews[idx];
                            final Map<String, Object?> outlet = asJsonMap(rev['outlet']);
                            final String status = readString(rev, 'status', fallback: 'OPEN');
                            return AppCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Row(
                                    children: <Widget>[
                                      Expanded(
                                        child: Text(
                                          readString(outlet, 'name', fallback: 'Outlet'),
                                          style: const TextStyle(fontWeight: FontWeight.w700),
                                        ),
                                      ),
                                      StatusBadge.fromStatus(status),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    readString(rev, 'reason', fallback: '-'),
                                    style: const TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant),
                                  ),
                                  if (status != 'COMPLETED') ...<Widget>[
                                    const SizedBox(height: 8),
                                    OutlinedButton.icon(
                                      onPressed: () => _assignFieldTaskDialog(rev),
                                      icon: const Icon(Icons.assignment_ind_outlined, size: 16),
                                      label: const Text('Tugaskan ke Sales'),
                                    ),
                                  ],
                                ],
                              ),
                            );
                          },
                        ),
                ),
                RefreshIndicator(
                  onRefresh: _load,
                  child: _tasks.isEmpty
                      ? const EmptyStateView(title: 'Belum ada tugas lapangan outlet')
                      : ListView.separated(
                          padding: const EdgeInsets.all(14),
                          itemCount: _tasks.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (BuildContext ctx, int idx) {
                            final Map<String, Object?> t = _tasks[idx];
                            final Map<String, Object?> rev = asJsonMap(t['review']);
                            final Map<String, Object?> outlet = asJsonMap(rev['outlet']);
                            final String status = readString(t, 'status', fallback: 'OPEN');
                            return AppCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Row(
                                    children: <Widget>[
                                      Expanded(
                                        child: Text(
                                          readString(outlet, 'name', fallback: 'Outlet'),
                                          style: const TextStyle(fontWeight: FontWeight.w700),
                                        ),
                                      ),
                                      StatusBadge.fromStatus(status),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    readString(t, 'instructions', fallback: '-'),
                                    style: const TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant),
                                  ),
                                  if (status == 'SUBMITTED') ...<Widget>[
                                    const SizedBox(height: 10),
                                    Row(
                                      children: <Widget>[
                                        ElevatedButton(
                                          onPressed: () => _decideFieldTask(t, 'ACCEPT'),
                                          child: const Text('Terima'),
                                        ),
                                        const SizedBox(width: 8),
                                        OutlinedButton(
                                          onPressed: () => _decideFieldTask(t, 'RETURN'),
                                          child: const Text('Kembalikan'),
                                        ),
                                      ],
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
