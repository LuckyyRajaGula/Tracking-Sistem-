import 'package:material_ui/material_ui.dart';
import '../theme/app_theme.dart';
import 'state_views.dart';

bool matchesSearchQuery(String query, Iterable<String> fields) {
  final String normalized = query.trim().toLowerCase();
  if (normalized.isEmpty) return true;
  final List<String> tokens =
      normalized.split(RegExp(r'\s+')).where((String t) => t.isNotEmpty).toList();
  if (tokens.isEmpty) return true;
  final String haystack = fields.join(' ').toLowerCase();
  return tokens.every(haystack.contains);
}

class AppSearchBar extends StatelessWidget {
  const AppSearchBar({
    super.key,
    required this.controller,
    required this.hintText,
    required this.onChanged,
    this.countLabel,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final String? countLabel;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (BuildContext ctx, TextEditingValue value, Widget? _) {
            return TextField(
              controller: controller,
              autofocus: autofocus,
              textInputAction: TextInputAction.search,
              onChanged: onChanged,
              decoration: InputDecoration(
                hintText: hintText,
                prefixIcon: const Icon(Icons.search),
                suffixIcon: value.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close),
                        tooltip: 'Hapus pencarian',
                        onPressed: () {
                          controller.clear();
                          onChanged('');
                        },
                      )
                    : null,
              ),
            );
          },
        ),
        if (countLabel != null && countLabel!.isNotEmpty) ...<Widget>[
          const SizedBox(height: 6),
          Text(
            countLabel!,
            style: const TextStyle(fontSize: 12, color: AppTheme.onSurfaceVariant),
          ),
        ],
      ],
    );
  }
}

class SearchablePickerOption {
  const SearchablePickerOption({
    required this.id,
    required this.title,
    this.subtitle,
    this.trailing,
    this.searchText = '',
  });

  final String id;
  final String title;
  final String? subtitle;
  final String? trailing;
  final String searchText;
}

Future<SearchablePickerOption?> showSearchablePickerSheet({
  required BuildContext context,
  required String title,
  required String searchHint,
  required List<SearchablePickerOption> options,
  String? selectedId,
}) {
  return showModalBottomSheet<SearchablePickerOption>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (BuildContext ctx) {
      return Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.75,
          child: _SearchablePickerSheetContent(
            title: title,
            searchHint: searchHint,
            options: options,
            selectedId: selectedId,
          ),
        ),
      );
    },
  );
}

class _SearchablePickerSheetContent extends StatefulWidget {
  const _SearchablePickerSheetContent({
    required this.title,
    required this.searchHint,
    required this.options,
    this.selectedId,
  });

  final String title;
  final String searchHint;
  final List<SearchablePickerOption> options;
  final String? selectedId;

  @override
  State<_SearchablePickerSheetContent> createState() =>
      _SearchablePickerSheetContentState();
}

class _SearchablePickerSheetContentState
    extends State<_SearchablePickerSheetContent> {
  late final TextEditingController _searchCtrl;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List<SearchablePickerOption> filtered = widget.options.where(
      (SearchablePickerOption o) => matchesSearchQuery(
        _query,
        <String>[o.title, o.subtitle ?? '', o.searchText],
      ),
    ).toList();

    final String? countLabel = _query.trim().isNotEmpty
        ? 'Menampilkan ${filtered.length} dari ${widget.options.length} pilihan'
        : null;

    return SafeArea(
      top: false,
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    widget.title,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: 'Tutup',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: AppSearchBar(
              controller: _searchCtrl,
              hintText: widget.searchHint,
              countLabel: countLabel,
              onChanged: (String v) => setState(() => _query = v),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: filtered.isEmpty
                ? const EmptyStateView(
                    icon: Icons.search_off,
                    title: 'Tidak ditemukan',
                    subtitle: 'Coba kata kunci lain.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (BuildContext ctx, int idx) {
                      final SearchablePickerOption opt = filtered[idx];
                      final bool isSelected = opt.id == widget.selectedId;
                      return ListTile(
                        title: Text(
                          opt.title,
                          style: TextStyle(
                            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                          ),
                        ),
                        subtitle: opt.subtitle != null && opt.subtitle!.isNotEmpty
                            ? Text(
                                opt.subtitle!,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              )
                            : null,
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            if (opt.trailing != null && opt.trailing!.isNotEmpty)
                              Text(
                                opt.trailing!,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.primary,
                                ),
                              ),
                            if (isSelected) ...<Widget>[
                              const SizedBox(width: 8),
                              const Icon(Icons.check_circle, color: AppTheme.primary),
                            ],
                          ],
                        ),
                        onTap: () => Navigator.of(context).pop(opt),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
