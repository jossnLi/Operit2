// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:operit_ui/operit_ui.dart';

import '../../../../l10n/generated/app_localizations.dart';
import '../appearance/AppearanceSettingsPanel.dart';
import '../access_links/AccessLinksSettingsPanel.dart';
import '../about/AboutOperitScreen.dart';
import '../data/DataSettingsPanel.dart';
import '../data/UsageStatisticsDetailScreen.dart';
import '../global_behavior/GlobalBehaviorSettingsPanel.dart';
import '../model_ai/ModelAiSettingsEntry.dart';
import '../local_models/LocalModelSettingsPanel.dart';
import '../models/SettingsModels.dart';
import '../profile/UserProfileSettingsPanel.dart';
import '../tools/ToolSettingsPanel.dart';
import '../tts/TtsSettingsPanel.dart';
import '../workspace/WorkspaceSettingsPanel.dart';
import '../../../main/screens/OperitScreens.dart';
import '../../../theme/OperitSurfaceScrim.dart';

/// Re-tones material container tokens to the settings paper.
///
/// The settings index draws its tiles on [OperitPalette.surface] (the recessed
/// surfaceContainerLow tone) with a hairline outline. Panels built in Flutter
/// follow that rule directly; plugin DSL pages resolve container tokens on
/// their own, so they are remapped here instead of being restyled one by one.
class SettingsSheetTone extends StatelessWidget {
  const SettingsSheetTone({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = OperitPalette.of(context);
    final scheme = theme.colorScheme;
    return Theme(
      data: theme.copyWith(
        colorScheme: scheme.copyWith(
          surfaceContainerLowest: palette.surface,
          surfaceContainerLow: palette.surface,
          surfaceContainer: palette.surface,
          surfaceContainerHigh: palette.surface,
          surfaceContainerHighest: palette.surfaceAlt,
        ),
      ),
      child: child,
    );
  }
}

class SettingsDetailView extends StatelessWidget {
  const SettingsDetailView({
    super.key,
    required this.category,
    required this.onOpenProfile,
    this.showHeader = true,
    this.onProfileChanged,
  });

  final SettingsCategory category;
  final VoidCallback onOpenProfile;
  final bool showHeader;
  final VoidCallback? onProfileChanged;

  /// Shares matching panel blurs within this page, including during transitions.
  @override
  Widget build(BuildContext context) {
    final content = switch (category) {
      SettingsCategory.profile => UserProfileSettingsPanel(
        onProfileChanged: onProfileChanged,
      ),
      SettingsCategory.model => const ModelAiSettingsEntry(),
      SettingsCategory.characters => const ToolPkgComposeDslScreenRoute(
        containerPackageName: 'com.operit.character_cards',
        uiModuleId: 'main',
      ).build(context),
      SettingsCategory.memory => const ToolPkgComposeDslScreenRoute(
        containerPackageName: 'com.operit.character_cards',
        uiModuleId: 'memory',
      ).build(context),
      SettingsCategory.localModels => const LocalModelSettingsPanel(),
      SettingsCategory.usage => const UsageStatisticsDetailScreen(),
      SettingsCategory.tts => const TtsSettingsPanel(),
      SettingsCategory.tools => const ToolSettingsPanel(),
      SettingsCategory.workspace => const WorkspaceSettingsPanel(),
      SettingsCategory.globalBehavior => const GlobalBehaviorSettingsPanel(),
      SettingsCategory.appearance => const AppearanceSettingsPanel(),
      SettingsCategory.data => const DataSettingsPanel(),
      SettingsCategory.accessLinks => AccessLinksSettingsPanel(
        onOpenProfile: onOpenProfile,
      ),
      SettingsCategory.about => const AboutOperitScreen(),
    };

    // Panels written in Flutter already read the palette, but plugin-rendered
    // pages (memory, character cards) resolve plain material container tokens,
    // which sit a step brighter than the page and read as grey slabs. Mapping
    // those tokens onto the same recessed paper the index uses keeps every
    // detail page on one surface.
    final tonedContent = SettingsSheetTone(child: content);

    // Every detail page sits on the same sheet as the index. Without it the
    // wallpaper ran at full strength behind a column of opaque cards, so the
    // page looked like it had ignored the theme entirely.
    if (!showHeader) {
      return OperitSurfaceScrim.wrap(
        context,
        child: ThemeGlassSurfaceGroup(child: tonedContent),
      );
    }

    final spec = SettingsCategorySpec.of(
      category,
      AppLocalizations.of(context)!,
    );
    return OperitSurfaceScrim.wrap(
      context,
      child: ThemeGlassSurfaceGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 26, 28, 18),
              child: Align(
                alignment: Alignment.centerLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 920),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        spec.title,
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(
                              color: Theme.of(context).colorScheme.onSurface,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.45,
                            ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        spec.description,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Divider(
                height: 1,
                color: Theme.of(
                  context,
                ).colorScheme.outlineVariant.withValues(alpha: 0.55),
              ),
            ),
            Expanded(child: tonedContent),
          ],
        ),
      ),
    );
  }
}
