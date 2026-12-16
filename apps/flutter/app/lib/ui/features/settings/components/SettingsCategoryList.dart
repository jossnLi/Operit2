// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:operit_ui/operit_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../../l10n/generated/app_localizations.dart';
import '../../../common/icons/operit_icons.dart';
import '../../../theme/OperitGlassSurface.dart';
import '../models/SettingsModels.dart';
import '../profile/UserProfileSummaryTile.dart';
import 'SettingsIndexSurface.dart';

/// Settings index: live search bar, profile card, and grouped inset list cards.
///
/// Narrow hosts (the desktop side rail) render compact single-line rows inside
/// the same visual family so the 260dp rail stays clean and scannable.
class SettingsCategoryList extends StatefulWidget {
  const SettingsCategoryList({
    super.key,
    required this.selectedCategory,
    required this.onCategorySelected,
  });

  final SettingsCategory? selectedCategory;
  final ValueChanged<SettingsCategory> onCategorySelected;

  @override
  State<SettingsCategoryList> createState() => _SettingsCategoryListState();
}

class _SettingsCategoryListState extends State<SettingsCategoryList> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _matchesCategory(
    SettingsCategory category,
    AppLocalizations l10n,
    String normalizedQuery,
  ) {
    if (normalizedQuery.isEmpty) {
      return true;
    }
    final spec = SettingsCategorySpec.of(category, l10n);
    return spec.title.toLowerCase().contains(normalizedQuery) ||
        spec.subtitle.toLowerCase().contains(normalizedQuery) ||
        spec.description.toLowerCase().contains(normalizedQuery);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final palette = OperitPalette.of(context);
    final normalizedQuery = _query.trim().toLowerCase();

    final allGroups = <_SettingsCategoryGroup>[
      _SettingsCategoryGroup(
        title: l10n.settingsCategoryGroupAssistant,
        categories: const <SettingsCategory>[
          SettingsCategory.model,
          SettingsCategory.characters,
          SettingsCategory.memory,
          SettingsCategory.localModels,
          SettingsCategory.usage,
          SettingsCategory.tts,
        ],
      ),
      _SettingsCategoryGroup(
        title: l10n.settingsCategoryGroupExperience,
        categories: const <SettingsCategory>[
          SettingsCategory.globalBehavior,
          SettingsCategory.appearance,
          SettingsCategory.tools,
          SettingsCategory.workspace,
        ],
      ),
      _SettingsCategoryGroup(
        title: l10n.settingsCategoryGroupSystem,
        categories: const <SettingsCategory>[
          SettingsCategory.data,
          SettingsCategory.accessLinks,
        ],
      ),
    ];

    final filteredGroups = <_SettingsCategoryGroup>[
      for (final group in allGroups)
        if (group.categories.any(
          (c) => _matchesCategory(c, l10n, normalizedQuery),
        ))
          _SettingsCategoryGroup(
            title: group.title,
            categories: group.categories
                .where((c) => _matchesCategory(c, l10n, normalizedQuery))
                .toList(growable: false),
          ),
    ];

    final showProfile = _matchesCategory(
      SettingsCategory.profile,
      l10n,
      normalizedQuery,
    );
    final showAbout = _matchesCategory(
      SettingsCategory.about,
      l10n,
      normalizedQuery,
    );
    final hasAnyResult =
        showProfile || filteredGroups.isNotEmpty || showAbout;

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 320;
        final horizontalPad = compact ? 12.0 : 16.0;
        final children = <Widget>[
          Padding(
            padding: EdgeInsets.fromLTRB(
              horizontalPad,
              compact ? 10 : 12,
              horizontalPad,
              compact ? 4 : 6,
            ),
            child: _SettingsSearchField(
              controller: _searchController,
              compact: compact,
              hasQuery: _query.isNotEmpty,
              onChanged: (value) => setState(() => _query = value),
              onClear: () {
                _searchController.clear();
                setState(() => _query = '');
              },
            ),
          ),
        ];

        if (showProfile) {
          children.add(
            Padding(
              padding: EdgeInsets.fromLTRB(
                horizontalPad,
                compact ? 6 : 8,
                horizontalPad,
                0,
              ),
              child: UserProfileSummaryTile(
                selected: widget.selectedCategory == SettingsCategory.profile,
                revision: 0,
                onTap: () => widget.onCategorySelected(SettingsCategory.profile),
              ),
            ),
          );
        }

        for (final group in filteredGroups) {
          children.add(
            Padding(
              padding: EdgeInsets.fromLTRB(
                compact ? 14 : 20,
                compact ? 14 : 18,
                horizontalPad,
                8,
              ),
              child: Text(
                group.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: compact ? 11.5 : 12.5,
                  color: palette.ink2,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.2,
                ),
              ),
            ),
          );
          children.add(
            Padding(
              padding: EdgeInsets.symmetric(horizontal: horizontalPad),
              child: _GroupedCategoryCard(
                categories: group.categories,
                selectedCategory: widget.selectedCategory,
                compact: compact,
                onCategorySelected: widget.onCategorySelected,
              ),
            ),
          );
        }

        if (showAbout) {
          children.add(
            Padding(
              padding: EdgeInsets.fromLTRB(
                horizontalPad,
                compact ? 14 : 18,
                horizontalPad,
                0,
              ),
              child: _GroupedCategoryCard(
                categories: const <SettingsCategory>[SettingsCategory.about],
                selectedCategory: widget.selectedCategory,
                compact: compact,
                trailingBuilder: (category) =>
                    category == SettingsCategory.about
                    ? const SettingsAppVersionValue()
                    : null,
                onCategorySelected: widget.onCategorySelected,
              ),
            ),
          );
        }

        if (!hasAnyResult) {
          children.add(
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 24,
                vertical: 48,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    OperitIcons.search_rounded,
                    size: 32,
                    color: palette.ink3,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '未找到匹配的设置项',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: palette.ink2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _query = '');
                    },
                    child: const Text('清除搜索'),
                  ),
                ],
              ),
            ),
          );
        }

        return ThemeGlassSurfaceGroup(
          child: ColoredBox(
            color: SettingsIndexSurface.colorOf(context) ?? Colors.transparent,
            child: ListView(
              padding: const EdgeInsets.only(bottom: 28),
              children: children,
            ),
          ),
        );
      },
    );
  }
}

class _SettingsSearchField extends StatefulWidget {
  const _SettingsSearchField({
    required this.controller,
    required this.compact,
    required this.hasQuery,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final bool compact;
  final bool hasQuery;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  State<_SettingsSearchField> createState() => _SettingsSearchFieldState();
}

class _SettingsSearchFieldState extends State<_SettingsSearchField> {
  final FocusNode _focusNode = FocusNode();
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChange);
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (!_focusNode.hasFocus && widget.controller.text.isEmpty && _editing) {
      setState(() => _editing = false);
    }
  }

  void _activate() {
    setState(() => _editing = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _focusNode.requestFocus();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final active = _editing || widget.hasQuery;
    final fontSize = widget.compact ? 12.5 : 13.5;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: active ? null : _activate,
      child: Container(
        height: widget.compact ? 36 : 42,
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.52),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: palette.lineSoft, width: 0.8),
        ),
        padding: EdgeInsets.symmetric(horizontal: widget.compact ? 10 : 14),
        child: Row(
          children: <Widget>[
            Icon(
              OperitIcons.search_rounded,
              size: widget.compact ? 16 : 18,
              color: palette.ink3,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: active
                  ? Material(
                      type: MaterialType.transparency,
                      child: TextField(
                        controller: widget.controller,
                        focusNode: _focusNode,
                        onChanged: widget.onChanged,
                        style: TextStyle(fontSize: fontSize, color: palette.ink),
                        decoration: InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                          hintText: '搜索设置...',
                          hintStyle: TextStyle(
                            fontSize: fontSize,
                            color: palette.ink3,
                          ),
                        ),
                      ),
                    )
                  : Text(
                      '搜索设置...',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: fontSize, color: palette.ink3),
                    ),
            ),
            if (widget.hasQuery)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  widget.onClear();
                  if (!_focusNode.hasFocus) {
                    setState(() => _editing = false);
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Icon(
                    OperitIcons.close_rounded,
                    size: widget.compact ? 15 : 17,
                    color: palette.ink3,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SettingsCategoryGroup {
  const _SettingsCategoryGroup({required this.title, required this.categories});

  final String title;
  final List<SettingsCategory> categories;
}

/// Grouped inset list card shared by both phone and desktop rail layouts.
class _GroupedCategoryCard extends StatelessWidget {
  const _GroupedCategoryCard({
    required this.categories,
    required this.selectedCategory,
    required this.compact,
    required this.onCategorySelected,
    this.trailingBuilder,
  });

  final List<SettingsCategory> categories;
  final SettingsCategory? selectedCategory;
  final bool compact;
  final ValueChanged<SettingsCategory> onCategorySelected;
  final Widget? Function(SettingsCategory category)? trailingBuilder;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final palette = OperitPalette.of(context);
    final radius = BorderRadius.circular(compact ? 12 : 16);
    return OperitGlassSurface(
      color: palette.surface,
      layer: OperitGlassSurfaceLayer.control,
      borderRadius: radius,
      border: Border.all(color: palette.line),
      material: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (var i = 0; i < categories.length; i++) ...<Widget>[
            if (i > 0)
              Container(
                height: 1,
                margin: EdgeInsets.only(left: compact ? 39 : 48),
                color: palette.lineSoft,
              ),
            SettingsCategoryTile(
              spec: SettingsCategorySpec.of(categories[i], l10n),
              category: categories[i],
              selected: selectedCategory == categories[i],
              compact: compact,
              trailing: trailingBuilder?.call(categories[i]),
              onTap: () => onCategorySelected(categories[i]),
            ),
          ],
        ],
      ),
    );
  }
}

/// Modern settings row: tinted icon badge, title + subtitle, trailing value/chevron.
class SettingsCategoryTile extends StatelessWidget {
  const SettingsCategoryTile({
    super.key,
    required this.spec,
    required this.selected,
    required this.onTap,
    this.category,
    this.value,
    this.trailing,
    this.compact = false,
    this.flat = false,
    this.prominent = false,
  });

  final SettingsCategorySpec spec;
  final SettingsCategory? category;
  final bool selected;
  final VoidCallback onTap;
  final String? value;
  final Widget? trailing;
  final bool compact;
  final bool flat;
  final bool prominent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = OperitPalette.of(context);
    final iconColor = selected ? palette.accent : palette.ink2;
    final background = selected ? palette.accentSoft : Colors.transparent;

    return Material(
      color: background,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 10 : 15,
            vertical: compact ? 8 : 12,
          ),
          child: Row(
            children: <Widget>[
              Icon(
                spec.icon,
                size: compact ? 17 : 20,
                color: iconColor,
              ),
              SizedBox(width: compact ? 10 : 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      spec.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontSize: compact ? 13 : 14,
                        color: selected ? palette.accentInk : palette.ink,
                        fontWeight: selected || prominent
                            ? FontWeight.w600
                            : FontWeight.w500,
                        height: 1.25,
                      ),
                    ),
                    if (!compact && spec.subtitle.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        spec.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.3,
                          color: palette.ink3,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...<Widget>[
                const SizedBox(width: 8),
                trailing!,
              ] else if (value != null) ...<Widget>[
                const SizedBox(width: 8),
                Text(
                  value!,
                  maxLines: 1,
                  style: TextStyle(fontSize: 12, color: palette.ink3),
                ),
              ],
              const SizedBox(width: 6),
              Icon(
                OperitIcons.chevron_right_rounded,
                size: compact ? 15 : 17,
                color: selected ? palette.accent : palette.ink3,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Renders the running app version as the trailing value of the About row.
class SettingsAppVersionValue extends StatefulWidget {
  const SettingsAppVersionValue({super.key});

  @override
  State<SettingsAppVersionValue> createState() =>
      _SettingsAppVersionValueState();
}

class _SettingsAppVersionValueState extends State<SettingsAppVersionValue> {
  String? _version;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) {
        return;
      }
      setState(() {
        _version = info.version.isEmpty ? null : 'v${info.version}';
      });
    } catch (_) {
      // Version display is decorative; keep the row clean when unavailable.
    }
  }

  @override
  Widget build(BuildContext context) {
    final version = _version;
    if (version == null) {
      return const SizedBox.shrink();
    }
    return Text(
      version,
      maxLines: 1,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        fontSize: 12.5,
        color: Theme.of(
          context,
        ).colorScheme.onSurfaceVariant.withValues(alpha: 0.8),
      ),
    );
  }
}
