import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_search_bar.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/state_views.dart';
import '../data/admin_repository.dart';

class AdminConfigScreen extends ConsumerStatefulWidget {
  const AdminConfigScreen({super.key});

  @override
  ConsumerState<AdminConfigScreen> createState() => _AdminConfigScreenState();
}

class _AdminConfigScreenState extends ConsumerState<AdminConfigScreen> {
  bool _loading = true;
  String? _error;
  String _query = '';
  late final TextEditingController _searchCtrl;
  Map<String, Object?> _configs = const <String, Object?>{};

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
      final Map<String, Object?> cfg = await ref.read(adminRepositoryProvider).getSystemConfigs();
      if (mounted) {
        setState(() {
          _configs = cfg;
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

  Future<void> _editConfig(String key, Object? currentVal) async {
    final TextEditingController ctrl = TextEditingController(text: '${currentVal ?? ''}');
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(key),
        content: TextField(controller: ctrl, decoration: const InputDecoration(labelText: 'Nilai Baru')),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
          ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Simpan')),
        ],
      ),
    );
    if (ok == true) {
      final String raw = ctrl.text.trim();
      final Object parsed = num.tryParse(raw) ?? raw;
      try {
        await ref.read(adminRepositoryProvider).updateSystemConfig(key, parsed);
        await _load();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    ctrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List<MapEntry<String, Object?>> entries = _configs.entries
        .where((MapEntry<String, Object?> e) =>
            e.key != 'ROLE_DEFINITIONS' &&
            e.key != 'BELFOODS_UAT_SEED' &&
            e.value is! Map &&
            e.value is! List &&
            matchesSearchQuery(_query, <String>[e.key, '${e.value}']))
        .toList()
      ..sort((MapEntry<String, Object?> a, MapEntry<String, Object?> b) => a.key.compareTo(b.key));

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
          child: Column(
            children: <Widget>[
              const SectionHeader(
                title: 'Pengaturan Kebijakan Sistem',
                subtitle: 'Konfigurasi parameter geofence, foto bukti, pajak & aturan PJP.',
              ),
              const SizedBox(height: 10),
              AppSearchBar(
                controller: _searchCtrl,
                hintText: 'Cari parameter kebijakan...',
                onChanged: (String v) => setState(() => _query = v),
              ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const LoadingStateView(message: 'Memuat konfigurasi sistem...')
              : _error != null
                  ? ErrorStateView(message: _error!, onRetry: _load)
                  : entries.isEmpty
                      ? const EmptyStateView(title: 'Tidak ada parameter cocok')
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView.separated(
                            padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
                            itemCount: entries.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 8),
                            itemBuilder: (BuildContext ctx, int idx) {
                              final MapEntry<String, Object?> e = entries[idx];
                              final Object? val = e.value;
                              if (val is bool) {
                                return AppCard(
                                  child: SwitchListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(e.key, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                                    value: val,
                                    onChanged: (bool next) async {
                                      await ref.read(adminRepositoryProvider).updateSystemConfig(e.key, next);
                                      await _load();
                                    },
                                  ),
                                );
                              }
                              return AppCard(
                                child: Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(e.key, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                                          Text('${val ?? '-'}', style: const TextStyle(fontSize: 12, color: AppTheme.primary)),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.edit_outlined, size: 18),
                                      onPressed: () => _editConfig(e.key, val),
                                    ),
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
