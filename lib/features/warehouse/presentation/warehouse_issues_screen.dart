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
import '../data/warehouse_repository.dart';

class WarehouseIssuesScreen extends ConsumerStatefulWidget {
  const WarehouseIssuesScreen({super.key});

  @override
  ConsumerState<WarehouseIssuesScreen> createState() => _WarehouseIssuesScreenState();
}

class _WarehouseIssuesScreenState extends ConsumerState<WarehouseIssuesScreen> {
  bool _loading = true;
  String? _error;
  String _query = '';
  late final TextEditingController _searchCtrl;
  List<Map<String, Object?>> _issues = const <Map<String, Object?>>[];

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
          await ref.read(warehouseRepositoryProvider).getIssues();
      if (mounted) {
        setState(() {
          _issues = list;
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

  Future<void> _createIssueDialog() async {
    final TextEditingController titleCtrl = TextEditingController();
    final TextEditingController reasonCtrl = TextEditingController();
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Buat Laporan Kendala Gudang'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Judul Kendala')),
            const SizedBox(height: 8),
            TextField(controller: reasonCtrl, maxLines: 3, decoration: const InputDecoration(labelText: 'Detail Kendala')),
          ],
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
          ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Kirim')),
        ],
      ),
    );
    if (ok == true && titleCtrl.text.trim().isNotEmpty && reasonCtrl.text.trim().isNotEmpty) {
      try {
        await ref.read(warehouseRepositoryProvider).createIssue(<String, Object?>{
          'title': titleCtrl.text.trim(),
          'reason': reasonCtrl.text.trim(),
          'kind': 'CONTEXT',
        });
        await _load();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    titleCtrl.dispose();
    reasonCtrl.dispose();
  }

  Future<void> _resolveDialog(String id) async {
    final TextEditingController ctrl = TextEditingController();
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Selesaikan Kendala'),
        content: TextField(controller: ctrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Hasil Verifikasi / Resolusi')),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
          ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Selesaikan')),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      try {
        await ref.read(warehouseRepositoryProvider).resolveIssue(id, ctrl.text);
        await _load();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    ctrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List<Map<String, Object?>> filtered = _issues.where((Map<String, Object?> i) {
      return matchesSearchQuery(_query, <String>[
        readString(i, 'title'),
        readString(i, 'reason'),
        readString(i, 'status'),
      ]);
    }).toList();

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
          child: Column(
            children: <Widget>[
              SectionHeader(
                title: 'Kendala Pengiriman (${_issues.length})',
                trailing: AppButton(
                  label: 'Laporkan',
                  icon: Icons.add_alert_outlined,
                  onPressed: _createIssueDialog,
                ),
              ),
              const SizedBox(height: 8),
              AppSearchBar(
                controller: _searchCtrl,
                hintText: 'Cari judul atau detail kendala...',
                onChanged: (String v) => setState(() => _query = v),
              ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const LoadingStateView()
              : _error != null
                  ? ErrorStateView(message: _error!, onRetry: _load)
                  : filtered.isEmpty
                      ? const EmptyStateView(title: 'Tidak ada kendala pengiriman')
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView.separated(
                            padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 8),
                            itemBuilder: (BuildContext ctx, int idx) {
                              final Map<String, Object?> issue = filtered[idx];
                              final String id = readString(issue, 'id');
                              final String status = readString(issue, 'status', fallback: 'OPEN');
                              return AppCard(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Row(
                                      children: <Widget>[
                                        Expanded(child: Text(readString(issue, 'title'), style: const TextStyle(fontWeight: FontWeight.w700))),
                                        StatusBadge.fromStatus(status),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(readString(issue, 'reason', fallback: '-'), style: const TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant)),
                                    if (status == 'OPEN') ...<Widget>[
                                      const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 8,
                                        children: <Widget>[
                                          OutlinedButton(
                                            onPressed: () async {
                                              await ref.read(warehouseRepositoryProvider).actOnIssue(
                                                id,
                                                <String, Object?>{'action': 'CLAIM'},
                                              );
                                              await _load();
                                            },
                                            child: const Text('Klaim Tugas'),
                                          ),
                                          ElevatedButton(
                                            onPressed: () => _resolveDialog(id),
                                            child: const Text('Selesaikan'),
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
        ),
      ],
    );
  }
}
