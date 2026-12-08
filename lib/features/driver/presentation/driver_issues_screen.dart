import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/json_helpers.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/status_badge.dart';
import '../data/driver_repository.dart';

class DriverIssuesScreen extends ConsumerStatefulWidget {
  const DriverIssuesScreen({super.key});

  @override
  ConsumerState<DriverIssuesScreen> createState() => _DriverIssuesScreenState();
}

class _DriverIssuesScreenState extends ConsumerState<DriverIssuesScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, Object?>> _issues = const <Map<String, Object?>>[];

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
      final List<Map<String, Object?>> list = await ref.read(driverRepositoryProvider).getMyIssues();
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

  Future<void> _reportIssueDialog() async {
    final TextEditingController titleCtrl = TextEditingController();
    final TextEditingController reasonCtrl = TextEditingController();
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Laporkan Kendala Pengiriman'),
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
        await ref.read(driverRepositoryProvider).reportIssue(<String, Object?>{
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

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingStateView(message: 'Memuat laporan kendala...');
    if (_error != null) return ErrorStateView(message: _error!, onRetry: _load);

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: <Widget>[
          SectionHeader(
            title: 'Kendala Pengiriman Saya',
            trailing: AppButton(
              label: 'Laporkan',
              icon: Icons.add_alert_outlined,
              onPressed: _reportIssueDialog,
            ),
          ),
          const SizedBox(height: 12),
          if (_issues.isEmpty)
            const EmptyStateView(title: 'Belum ada laporan kendala')
          else
            ..._issues.map((Map<String, Object?> i) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(child: Text(readString(i, 'title'), style: const TextStyle(fontWeight: FontWeight.w700))),
                            StatusBadge.fromStatus(readString(i, 'status', fallback: 'OPEN')),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(readString(i, 'reason', fallback: '-'), style: const TextStyle(fontSize: 12.5, color: AppTheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
                )),
        ],
      ),
    );
  }
}
