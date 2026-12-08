import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/json_helpers.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_search_bar.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/status_badge.dart';
import '../data/shared_ops_repository.dart';

class AttentionQueueScreen extends ConsumerStatefulWidget {
  const AttentionQueueScreen({super.key});

  @override
  ConsumerState<AttentionQueueScreen> createState() => _AttentionQueueScreenState();
}

class _AttentionQueueScreenState extends ConsumerState<AttentionQueueScreen> {
  bool _loading = true;
  String? _error;
  String _filter = 'WORK';
  String _query = '';
  late final TextEditingController _searchCtrl;
  List<Map<String, Object?>> _items = const <Map<String, Object?>>[];
  Map<String, Object?> _counts = const <String, Object?>{};

  static const List<(String, String)> _filters = <(String, String)>[
    ('WORK', 'Perlu Kerja'),
    ('WAITING', 'Menunggu'),
    ('OVERDUE', 'Terlambat'),
    ('HISTORY', 'Riwayat'),
    ('ALL', 'Semua'),
  ];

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
      final Map<String, Object?> data = await ref
          .read(sharedOpsRepositoryProvider)
          .getAttentionQueue(filter: _filter);
      final List<Map<String, Object?>> list = data['items'] is List
          ? asJsonList(data['items'])
          : asJsonList(data['rows']);
      if (mounted) {
        setState(() {
          _items = list;
          _counts = asJsonMap(data['counts']);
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

  Future<void> _resolveExceptionDialog(String exceptionId, String title) async {
    final TextEditingController noteCtrl = TextEditingController();
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Tandai Selesai / Selesaikan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            TextField(
              controller: noteCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Catatan penyelesaian'),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
          ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Simpan')),
        ],
      ),
    );
    if (ok == true) {
      try {
        await ref.read(sharedOpsRepositoryProvider).resolveException(
          exceptionId,
          <String, Object?>{
            'status': 'RESOLVED',
            'resolutionNote': noteCtrl.text.trim().isEmpty ? 'Diselesaikan.' : noteCtrl.text.trim(),
          },
        );
        await _load();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Item berhasil diselesaikan.')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
        }
      }
    }
    noteCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List<Map<String, Object?>> filtered = _items.where((Map<String, Object?> item) {
      return matchesSearchQuery(_query, <String>[
        readString(item, 'title'),
        readString(item, 'summary'),
        readString(item, 'category'),
        readString(item, 'ownerName'),
        readString(item, 'status'),
      ]);
    }).toList();

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SectionHeader(
                title: 'Antrean Perlu Tindakan',
                subtitle: 'Total terbuka: ${readInt(_counts, 'work', fallback: _items.length)} item',
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: _filters.map(((String, String) f) {
                    final bool selected = _filter == f.$1;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(f.$2),
                        selected: selected,
                        onSelected: (_) {
                          setState(() => _filter = f.$1);
                          _load();
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 10),
              AppSearchBar(
                controller: _searchCtrl,
                hintText: 'Cari judul, kategori, atau penanggung jawab...',
                countLabel: _query.trim().isNotEmpty
                    ? 'Menampilkan ${filtered.length} dari ${_items.length} item'
                    : null,
                onChanged: (String v) => setState(() => _query = v),
              ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const LoadingStateView(message: 'Memuat daftar perlu tindakan...')
              : _error != null
                  ? ErrorStateView(message: _error!, onRetry: _load)
                  : filtered.isEmpty
                      ? const EmptyStateView(title: 'Tidak ada item perlu tindakan')
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView.separated(
                            padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 8),
                            itemBuilder: (BuildContext ctx, int idx) {
                              final Map<String, Object?> item = filtered[idx];
                              final String title = readString(
                                item,
                                'title',
                                fallback: readString(item, 'kind', fallback: 'Item'),
                              );
                              final String category = readString(item, 'category', fallback: '-');
                              final String status = readString(item, 'status', fallback: 'OPEN');
                              final String ownerName = readString(item, 'ownerName');
                              final String summary = readString(item, 'summary', fallback: readString(item, 'note'));
                              final String dueAt = readString(item, 'dueAt');
                              final String entityId = readString(item, 'entityId', fallback: readString(item, 'id'));

                              return AppCard(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Row(
                                      children: <Widget>[
                                        Expanded(
                                          child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                                        ),
                                        StatusBadge.fromStatus(status),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '$category${ownerName.isNotEmpty ? ' • PJ: $ownerName' : ''}',
                                      style: const TextStyle(fontSize: 12, color: AppTheme.primary),
                                    ),
                                    if (summary.isNotEmpty) ...<Widget>[
                                      const SizedBox(height: 4),
                                      Text(
                                        summary,
                                        style: const TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant),
                                      ),
                                    ],
                                    if (dueAt.isNotEmpty) ...<Widget>[
                                      const SizedBox(height: 4),
                                      Text(
                                        'Tenggat: ${AppFormatters.shortDate(dueAt)}',
                                        style: const TextStyle(fontSize: 11.5, color: AppTheme.onSurfaceVariant),
                                      ),
                                    ],
                                    if (category == 'EXCEPTION' && status == 'OPEN') ...<Widget>[
                                      const SizedBox(height: 8),
                                      OutlinedButton(
                                        onPressed: () => _resolveExceptionDialog(entityId, title),
                                        child: const Text('Selesaikan Pengecualian'),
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
