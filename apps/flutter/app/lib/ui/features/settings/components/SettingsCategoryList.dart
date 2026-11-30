// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:operit_ui/operit_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../../l10n/generated/app_localizations.dart';
import '../../../theme/OperitTheme.dart';
import '../models/SettingsModels.dart';
import '../profile/UserProfileSummaryTile.dart';

/// Shows the settings index as flat hairline-separated lists grouped by scope.
class SettingsCategoryList extends StatelessWidget {
  const SettingsCategoryList({
    super.key,
    required this.selectedCategory,
    required this.onCategorySelected,
  });

  final SettingsCategory? selectedCategory;
  final ValueChanged<SettingsCategory> onCategorySelected;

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
          SettingsCategory.about,
        ],
      ),
    ];
    final children = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 2, 14, 0),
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
          padding: const EdgeInsets.fromLTRB(52, 10, 20, 6),
          child: Text(
            group.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant.withValues(alpha: 0.9),
              fontWeight: FontWeight.w600,
              letterSpacing: 0.4,
            ),
          ),
        ),
      );
      for (var i = 0; i < group.categories.length; i++) {
        final category = group.categories[i];
        if (i > 0) {
          children.add(
            Container(
              height: 0.6,
              margin: const EdgeInsets.only(left: 52),
              color: colorScheme.outlineVariant.withValues(alpha: 0.4),
            ),
          );
        }
        children.add(
          SettingsCategoryTile(
            spec: SettingsCategorySpec.of(category, l10n),
            selected: selectedCategory == category,
            value: _trailingValue(category, context),
            trailing: category == SettingsCategory.about
                ? const SettingsAppVersionValue()
                : null,
            onTap: () => onCategorySelected(category),
          ),
        );
      }
    }
    return ColoredBox(
      color: _listBackground(context),
      child: ListView(
        padding: const EdgeInsets.only(top: 6, bottom: 24),
        children: children,
      ),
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
    return colorScheme.surface;
  }

  /// Resolves the quiet current-value hints shown on two rows only.
  String? _trailingValue(SettingsCategory category, BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    switch (category) {
      case SettingsCategory.appearance:
        final mode = OperitTheme.of(context).themeMode;
        return switch (mode) {
          ThemeMode.light => l10n.settingsAppearanceThemeLight,
          ThemeMode.dark => l10n.settingsAppearanceThemeDark,
          ThemeMode.system => l10n.settingsAppearanceThemeSystem,
          null => null,
        };
      default:
        return null;
    }
  }
}

class _SettingsCategoryGroup {
  const _SettingsCategoryGroup({required this.title, required this.categories});

  final String title;
  final List<SettingsCategory> categories;
}

/// One flat settings row: 18dp icon, title, optional value hint, chevron.
class SettingsCategoryTile extends StatelessWidget {
  const SettingsCategoryTile({
    super.key,
    required this.spec,
    required this.selected,
    required this.onTap,
    this.value,
    this.trailing,
    this.prominent = false,
  });

  final SettingsCategorySpec spec;
  final bool selected;
  final VoidCallback onTap;
  final String? value;
  final Widget? trailing;
  final bool prominent;

  /// Builds a selectable row for one settings category.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final foreground = selected ? colorScheme.primary : colorScheme.onSurface;
    return Material(
      color: selected
          ? colorScheme.surfaceContainerHighest.withValues(alpha: 0.5)
          : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 44,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 16, 0),
            child: Row(
              children: <Widget>[
                Icon(
                  spec.icon,
                  size: 18,
                  color: selected
                      ? colorScheme.primary
                      : colorScheme.onSurfaceVariant.withValues(alpha: 0.95),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    spec.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontSize: 14.5,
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
                  size: 16,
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
