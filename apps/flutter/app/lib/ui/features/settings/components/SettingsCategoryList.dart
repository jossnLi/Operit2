// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:operit_ui/operit_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../../l10n/generated/app_localizations.dart';
import '../../../theme/OperitTheme.dart';
import '../models/SettingsModels.dart';
import '../profile/UserProfileSummaryTile.dart';

/// Settings index: large title, account row, then tile grids per scope.
///
/// Narrow hosts (the desktop side rail) fall back to single-line rows so the
/// same hierarchy still reads inside a 260dp column.
class SettingsCategoryList extends StatelessWidget {
  const SettingsCategoryList({
    super.key,
    required this.selectedCategory,
    required this.onCategorySelected,
    this.showLargeTitle = true,
  });

  final SettingsCategory? selectedCategory;
  final ValueChanged<SettingsCategory> onCategorySelected;

  /// The phone entry draws its own "设置" heading; the side rail hides it.
  final bool showLargeTitle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final groups = <_SettingsCategoryGroup>[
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
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 320;
        final children = <Widget>[
          if (showLargeTitle)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 2),
              child: Text(
                l10n.settings,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontSize: 24,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.3,
                  color: colorScheme.onSurface,
                ),
              ),
            ),
          Padding(
            padding: EdgeInsets.fromLTRB(compact ? 12 : 20, 4, compact ? 12 : 20, 0),
            child: UserProfileSummaryTile(
              selected: selectedCategory == SettingsCategory.profile,
              revision: 0,
              onTap: () => onCategorySelected(SettingsCategory.profile),
            ),
          ),
        ];
        for (final group in groups) {
          children.add(
            Padding(
              padding: EdgeInsets.fromLTRB(compact ? 14 : 20, 16, 20, 9),
              child: Text(
                group.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontSize: 12,
                  color: colorScheme.onSurfaceVariant.withValues(alpha: 0.9),
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.3,
                ),
              ),
            ),
          );
          children.add(
            Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 16),
              child: compact
                  ? _CompactGroupColumn(
                      categories: group.categories,
                      selectedCategory: selectedCategory,
                      onCategorySelected: onCategorySelected,
                    )
                  : _GridGroup(
                      categories: group.categories,
                      selectedCategory: selectedCategory,
                      onCategorySelected: onCategorySelected,
                    ),
            ),
          );
        }
        children.add(
          Padding(
            padding: EdgeInsets.fromLTRB(compact ? 12 : 16, 12, compact ? 12 : 16, 0),
            child: Column(
              children: <Widget>[
                Container(
                  height: 0.6,
                  color: colorScheme.outlineVariant.withValues(alpha: 0.4),
                ),
                SettingsCategoryTile(
                  spec: SettingsCategorySpec.of(SettingsCategory.about, l10n),
                  selected: selectedCategory == SettingsCategory.about,
                  trailing: const SettingsAppVersionValue(),
                  flat: true,
                  onTap: () => onCategorySelected(SettingsCategory.about),
                ),
              ],
            ),
          ),
        );
        return ColoredBox(
          color: _listBackground(context),
          child: ListView(
            padding: EdgeInsets.only(bottom: 24),
            children: children,
          ),
        );
      },
    );
  }

  /// Keeps the index readable when a custom background image is active.
  Color _listBackground(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final snapshot = OperitTheme.of(context).themePreferenceSnapshot;
    final backgroundVisible =
        snapshot.useBackgroundImage &&
        (snapshot.backgroundImageUri?.isNotEmpty ?? false);
    if (backgroundVisible) {
      return colorScheme.surface.withValues(alpha: 0.72);
    }
    return Colors.transparent;
  }
}

class _SettingsCategoryGroup {
  const _SettingsCategoryGroup({required this.title, required this.categories});

  final String title;
  final List<SettingsCategory> categories;
}

/// Two-column tile grid used by the phone entry.
class _GridGroup extends StatelessWidget {
  const _GridGroup({
    required this.categories,
    required this.selectedCategory,
    required this.onCategorySelected,
  });

  final List<SettingsCategory> categories;
  final SettingsCategory? selectedCategory;
  final ValueChanged<SettingsCategory> onCategorySelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 10.0;
        final tileWidth = (constraints.maxWidth - spacing) / 2;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: <Widget>[
            for (final category in categories)
              SizedBox(
                width: tileWidth,
                child: _SettingsGridTile(
                  spec: SettingsCategorySpec.of(category, l10n),
                  hero: category == SettingsCategory.model,
                  selected: selectedCategory == category,
                  onTap: () => onCategorySelected(category),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Single-line column used inside the desktop side rail.
class _CompactGroupColumn extends StatelessWidget {
  const _CompactGroupColumn({
    required this.categories,
    required this.selectedCategory,
    required this.onCategorySelected,
  });

  final List<SettingsCategory> categories;
  final SettingsCategory? selectedCategory;
  final ValueChanged<SettingsCategory> onCategorySelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      children: <Widget>[
        for (var i = 0; i < categories.length; i++) ...<Widget>[
          if (i > 0)
            Container(
              height: 0.6,
              margin: const EdgeInsets.only(left: 46),
              color: colorScheme.outlineVariant.withValues(alpha: 0.4),
            ),
          SettingsCategoryTile(
            spec: SettingsCategorySpec.of(categories[i], l10n),
            selected: selectedCategory == categories[i],
            compact: true,
            onTap: () => onCategorySelected(categories[i]),
          ),
        ],
      ],
    );
  }
}

/// One tappable tile: icon on top, label at the bottom.
class _SettingsGridTile extends StatelessWidget {
  const _SettingsGridTile({
    required this.spec,
    required this.hero,
    required this.selected,
    required this.onTap,
  });

  final SettingsCategorySpec spec;
  final bool hero;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final foreground = hero ? colorScheme.onPrimary : colorScheme.onSurface;
    final iconColor = hero
        ? colorScheme.onPrimary
        : colorScheme.onSurfaceVariant.withValues(alpha: 0.95);
    final border = hero
        ? colorScheme.primary
        : colorScheme.outlineVariant.withValues(alpha: 0.55);
    return Container(
      decoration: BoxDecoration(
        color: hero
            ? colorScheme.primary
            : selected
            ? colorScheme.surfaceContainerHighest.withValues(alpha: 0.65)
            : colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 76,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 13, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Icon(spec.icon, size: 20, color: iconColor),
                  Text(
                    spec.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontSize: 13.5,
                      height: 1.1,
                      fontWeight: FontWeight.w500,
                      color: foreground,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Flat row: icon, title, optional value/trailing, chevron.
class SettingsCategoryTile extends StatelessWidget {
  const SettingsCategoryTile({
    super.key,
    required this.spec,
    required this.selected,
    required this.onTap,
    this.value,
    this.trailing,
    this.compact = false,
    this.flat = false,
    this.prominent = false,
  });

  final SettingsCategorySpec spec;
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
    final colorScheme = theme.colorScheme;
    final foreground = selected ? colorScheme.primary : colorScheme.onSurface;
    final background = selected
        ? colorScheme.surfaceContainerHighest.withValues(alpha: 0.5)
        : flat
        ? Colors.transparent
        : colorScheme.surfaceContainerHighest.withValues(alpha: 0.35);
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(compact ? 10 : 14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: compact ? 40 : 46,
          child: Padding(
            padding: EdgeInsets.fromLTRB(compact ? 10 : 14, 0, compact ? 8 : 12, 0),
            child: Row(
              children: <Widget>[
                Icon(
                  spec.icon,
                  size: compact ? 17 : 18,
                  color: selected
                      ? colorScheme.primary
                      : colorScheme.onSurfaceVariant.withValues(alpha: 0.95),
                ),
                SizedBox(width: compact ? 10 : 12),
                Expanded(
                  child: Text(
                    spec.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontSize: compact ? 13.5 : 14.5,
                      color: foreground,
                      fontWeight: selected || prominent
                          ? FontWeight.w600
                          : FontWeight.w400,
                    ),
                  ),
                ),
                if (trailing != null)
                  trailing!
                else if (value != null)
                  Text(
                    value!,
                    maxLines: 1,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 12.5,
                      color: colorScheme.onSurfaceVariant.withValues(alpha: 0.8),
                    ),
                  ),
                const SizedBox(width: 6),
                Icon(
                  OperitIcons.chevron_right_rounded,
                  size: compact ? 15 : 16,
                  color: colorScheme.onSurfaceVariant.withValues(alpha: 0.45),
                ),
              ],
            ),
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
  State<SettingsAppVersionValue> createState() => _SettingsAppVersionValueState();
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
