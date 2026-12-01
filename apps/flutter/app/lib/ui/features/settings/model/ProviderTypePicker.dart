// ignore_for_file: file_names

import 'package:flutter/material.dart';

import '../../../../core/proxy/generated/CoreProxyModels.g.dart' as core_proxy;
import '../../../theme/OperitGlassSurface.dart';
import '../../../theme/OperitInputDecoration.dart';
import '../../../theme/OperitSurfaceScrim.dart';
import 'ProviderLogo.dart';

import 'package:operit2/ui/common/icons/operit_icons.dart';

/// One provider choice shared by LLM, TTS, and STT configuration pages.
class ProviderCatalogChoice {
  const ProviderCatalogChoice({
    required this.id,
    required this.label,
    required this.logoProviderTypeId,
    this.subtitle = '',
  });

  final String id;
  final String label;
  final String subtitle;
  final String logoProviderTypeId;
}

/// Opens a searchable, ChatGPT-style provider catalog picker.
Future<String?> showProviderTypePicker({
  required BuildContext context,
  required List<core_proxy.ProviderCatalogEntry> entries,
  String? selectedProviderTypeId,
}) {
  return showProviderCatalogChoicePicker(
    context: context,
    selectedId: selectedProviderTypeId,
    note: '选定后会填入该服务的默认端点与协议，可在下一步修改。',
    choices: entries
        .map(
          (entry) => ProviderCatalogChoice(
            id: entry.providerTypeId,
            label: entry.displayName,
            subtitle: entry.providerTypeId,
            logoProviderTypeId: entry.providerTypeId,
          ),
        )
        .toList(growable: false),
  );
}

/// Opens a searchable provider picker for any provider catalog family.
///
/// This is a page, not a sheet: the catalog is a real destination with its own
/// back button, and the search field stays put while only the list scrolls.
Future<String?> showProviderCatalogChoicePicker({
  required BuildContext context,
  required List<ProviderCatalogChoice> choices,
  String? selectedId,
  String title = '选择供应商',
  String? note,
  String? fallbackId,
}) {
  return Navigator.of(context).push<String>(
    MaterialPageRoute<String>(
      builder: (context) => ProviderCatalogChoicePage(
        choices: choices,
        selectedId: selectedId,
        title: title,
        note: note,
        fallbackId: fallbackId,
      ),
    ),
  );
}

/// Full-page provider catalog with a fixed search field and single-select rows.
///
/// The old 88% sheet drew a multi-select checkbox for what is really a
/// single-choice list; the rows here carry a radio mark instead, so the shape of
/// the control matches what tapping it does (pick one, leave the page).
class ProviderCatalogChoicePage extends StatefulWidget {
  const ProviderCatalogChoicePage({
    super.key,
    required this.choices,
    required this.title,
    this.selectedId,
    this.note,
    this.fallbackId,
  });

  final List<ProviderCatalogChoice> choices;
  final String title;
  final String? selectedId;

  /// One line under the top bar that says what picking a provider fills in.
  final String? note;

  /// Catalog id offered when the search finds nothing, e.g. `HTTP_TTS`.
  final String? fallbackId;

  @override
  State<ProviderCatalogChoicePage> createState() =>
      _ProviderCatalogChoicePageState();
}

class _ProviderCatalogChoicePageState extends State<ProviderCatalogChoicePage> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String get _trimmedQuery => _query.trim();

  List<ProviderCatalogChoice> get _matches {
    final query = _trimmedQuery.toLowerCase();
    if (query.isEmpty) {
      return widget.choices;
    }
    return widget.choices
        .where((choice) {
          return choice.label.toLowerCase().contains(query) ||
              choice.subtitle.toLowerCase().contains(query) ||
              choice.id.toLowerCase().contains(query);
        })
        .toList(growable: false);
  }

  ProviderCatalogChoice? get _fallbackChoice {
    final id = widget.fallbackId;
    if (id == null) {
      return null;
    }
    for (final choice in widget.choices) {
      if (choice.id == id) {
        return choice;
      }
    }
    return null;
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() => _query = '');
  }

  void _select(String id) => Navigator.of(context).pop(id);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final note = widget.note?.trim() ?? '';
    final query = _trimmedQuery;
    final matches = _matches;
    final hasQuery = query.isNotEmpty;
    final builtIns = hasQuery
        ? const <ProviderCatalogChoice>[]
        : matches
              .where((choice) => _isBuiltInProviderChoice(choice.id))
              .toList(growable: false);
    final providers = hasQuery
        ? matches
        : matches
              .where((choice) => !_isBuiltInProviderChoice(choice.id))
              .toList(growable: false);
    return Scaffold(
      // Pushed destination: it stands on the same sheet as the editor that
      // opened it, so an enabled wallpaper keeps running behind the list.
      backgroundColor:
          OperitSurfaceScrim.colorOf(context) ?? colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        leading: IconButton(
          tooltip: '返回',
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(OperitIcons.chevron_left_rounded),
        ),
        title: Text(widget.title),
      ),
      body: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: <Widget>[
                if (note.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                    child: Text(
                      note,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant.withValues(
                          alpha: 0.9,
                        ),
                        height: 1.5,
                      ),
                    ),
                  )
                else
                  const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
                  child: _searchField(context),
                ),
                Expanded(
                  child: matches.isEmpty
                      ? _emptyState(context, query)
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
                          children: <Widget>[
                            if (builtIns.isNotEmpty)
                              _section(context, '内置', builtIns),
                            if (providers.isNotEmpty)
                              _section(
                                context,
                                hasQuery ? '${matches.length} 个结果' : '服务商',
                                providers,
                              ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _searchField(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final hintStyle = theme.textTheme.bodyMedium?.copyWith(
      fontSize: 13.5,
      color: colorScheme.onSurfaceVariant,
    );
    return OperitGlassSurface(
      color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.34),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(
        color: colorScheme.outlineVariant.withValues(alpha: 0.22),
      ),
      material: true,
      child: SizedBox(
        height: 40,
        child: Row(
          children: <Widget>[
            const SizedBox(width: 12),
            Icon(
              OperitIcons.search_rounded,
              size: 16,
              color: colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _searchController,
                textInputAction: TextInputAction.search,
                onChanged: (value) => setState(() => _query = value),
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontSize: 13.5,
                  color: colorScheme.onSurface,
                ),
                cursorHeight: 16,
                decoration: operitBorderlessInput(
                  InputDecoration(
                    isCollapsed: true,
                    filled: false,
                    hintText: '搜索供应商或标识',
                    hintStyle: hintStyle,
                  ),
                ),
              ),
            ),
            if (_query.isEmpty)
              const SizedBox(width: 12)
            else
              GestureDetector(
                onTap: _clearSearch,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Icon(
                    OperitIcons.close_rounded,
                    size: 16,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _section(
    BuildContext context,
    String label,
    List<ProviderCatalogChoice> choices,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final rows = <Widget>[];
    for (var index = 0; index < choices.length; index++) {
      if (index > 0) {
        rows.add(
          Container(
            height: 0.8,
            color: colorScheme.outlineVariant.withValues(alpha: 0.35),
          ),
        );
      }
      rows.add(_row(context, choices[index]));
    }
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 0, 2, 6),
            child: Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.2,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          OperitGlassSurface(
            color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.36),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: colorScheme.outlineVariant.withValues(alpha: 0.25),
              width: 0.8,
            ),
            material: true,
            clip: true,
            child: Column(children: rows),
          ),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, ProviderCatalogChoice choice) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final selected = choice.id == widget.selectedId;
    return Material(
      color: selected
          ? colorScheme.onSurface.withValues(alpha: 0.05)
          : Colors.transparent,
      child: InkWell(
        onTap: () => _select(choice.id),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: SizedBox(
            height: 56,
            child: Row(
              children: <Widget>[
                ProviderLogo(
                  providerTypeId: choice.logoProviderTypeId,
                  fallbackName: choice.label,
                  size: 32,
                  cornerRadius: 9,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        choice.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.1,
                        ),
                      ),
                      if (choice.subtitle.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 3),
                        Text(
                          choice.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 10.5,
                            fontFamily: 'monospace',
                            letterSpacing: 0.4,
                            color: colorScheme.onSurfaceVariant.withValues(
                              alpha: 0.9,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                _ProviderChoiceRadio(selected: selected),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _emptyState(BuildContext context, String query) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final fallback = _fallbackChoice;
    final count = widget.choices.length;
    final hint = fallback == null
        ? '目录里目前有 $count 个供应商。换个关键词试试。'
        : '目录里目前有 $count 个供应商。换个关键词，或用 ${fallback.label} 自定义接入。';
    return ListView(
      padding: const EdgeInsets.fromLTRB(28, 44, 28, 28),
      children: <Widget>[
        Center(
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colorScheme.surfaceContainerHighest.withValues(
                alpha: 0.42,
              ),
            ),
            child: Icon(
              OperitIcons.search_rounded,
              size: 20,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          '没有匹配「$query」的供应商',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          hint,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
            height: 1.65,
          ),
        ),
        const SizedBox(height: 10),
        if (fallback != null)
          TextButton(
            onPressed: () => _select(fallback.id),
            child: Text('用 ${fallback.label} 自定义接入'),
          ),
        TextButton(onPressed: _clearSearch, child: const Text('清空搜索')),
      ],
    );
  }
}

/// Marks the one choice the page is about to return.
class _ProviderChoiceRadio extends StatelessWidget {
  const _ProviderChoiceRadio({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 18,
      height: 18,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: selected
                ? colorScheme.onSurface
                : colorScheme.onSurfaceVariant.withValues(alpha: 0.42),
            width: 1.5,
          ),
        ),
        child: Center(
          child: Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected ? colorScheme.onSurface : Colors.transparent,
            ),
          ),
        ),
      ),
    );
  }
}

/// Catalog families that ship with the app rather than naming a third party.
bool _isBuiltInProviderChoice(String id) {
  return id == 'LOCAL_MODEL' ||
      id == 'HTTP_TTS' ||
      id == 'HTTP_STT' ||
      id.startsWith('SYSTEM_');
}

/// Displays the current provider and opens the shared catalog picker on tap.
class ProviderTypePickerField extends StatelessWidget {
  const ProviderTypePickerField({
    super.key,
    required this.label,
    required this.entry,
    required this.onTap,
    this.emptyLabel = '选择供应商',
  });

  final String label;
  final core_proxy.ProviderCatalogEntry? entry;
  final VoidCallback onTap;
  final String emptyLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final selectedEntry = entry;
    return Material(
      color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.34),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: colorScheme.outlineVariant.withValues(alpha: 0.24),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: <Widget>[
              if (selectedEntry != null)
                ProviderLogo(
                  providerTypeId: selectedEntry.providerTypeId,
                  fallbackName: selectedEntry.displayName,
                  size: 42,
                )
              else
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colorScheme.surface,
                  ),
                  child: Icon(
                    OperitIcons.dns_outlined,
                    size: 20,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      label,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      selectedEntry?.displayName ?? emptyLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: colorScheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (selectedEntry != null) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        selectedEntry.providerTypeId,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant.withValues(
                            alpha: 0.72,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                OperitIcons.expand_more_rounded,
                size: 20,
                color: colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Displays a provider choice and opens the shared searchable picker.
class ProviderCatalogChoiceField extends StatelessWidget {
  const ProviderCatalogChoiceField({
    super.key,
    required this.label,
    required this.choice,
    required this.onTap,
    this.emptyLabel = '选择供应商',
  });

  final String label;
  final ProviderCatalogChoice? choice;
  final VoidCallback onTap;
  final String emptyLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final selected = choice;
    return Material(
      color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.34),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: colorScheme.outlineVariant.withValues(alpha: 0.24),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: <Widget>[
              if (selected != null)
                ProviderLogo(
                  providerTypeId: selected.logoProviderTypeId,
                  fallbackName: selected.label,
                  size: 42,
                )
              else
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colorScheme.surface,
                  ),
                  child: Icon(
                    OperitIcons.dns_outlined,
                    size: 20,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      label,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      selected?.label ?? emptyLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: colorScheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (selected != null && selected.subtitle.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        selected.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant.withValues(
                            alpha: 0.72,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                OperitIcons.expand_more_rounded,
                size: 20,
                color: colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
