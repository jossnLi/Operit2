import 'package:flutter/material.dart';

import '../../../../../../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../../../../../../core/proxy/generated/CoreProxyModels.g.dart'
    as core_proxy;
import '../../../../../../../l10n/generated/app_localizations.dart';
import '../../../../../../common/ThinkingLevelText.dart';

/// The chat model's thinking level, one tap away from the composer.
///
/// It reads the level straight from the model's own settings. A model that
/// cannot think still shows the chip - the dial is part of the bar, not of the
/// model - but it stays locked and says so instead of opening an empty menu.
class AgentThinkingSelector extends StatefulWidget {
  const AgentThinkingSelector({
    super.key,
    required this.clients,
    required this.binding,
    this.height = 30,
  });

  final GeneratedCoreProxyClients clients;

  /// The chat's single model, resolved once by the composer itself.
  final core_proxy.FunctionModelBinding? binding;

  /// Hit height of the label; the model line above the draft passes a shorter
  /// one so the level sits on the same baseline as the model name.
  final double height;

  @override
  State<AgentThinkingSelector> createState() => _AgentThinkingSelectorState();
}

class _AgentThinkingSelectorState extends State<AgentThinkingSelector> {
  final LayerLink _link = LayerLink();
  OverlayEntry? _menu;
  core_proxy.ModelThinkingSettings? _settings;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void didUpdateWidget(AgentThinkingSelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.clients != widget.clients ||
        oldWidget.binding?.providerId != widget.binding?.providerId ||
        oldWidget.binding?.modelId != widget.binding?.modelId) {
      _reload();
    }
  }

  @override
  void dispose() {
    // Tear the overlay down directly: `mounted` is still true while dispose
    // runs, so routing through _closeMenu() would setState a dying element.
    _menu?.remove();
    _menu = null;
    super.dispose();
  }

  Future<void> _reload() async {
    final binding = widget.binding;
    if (binding == null) {
      if (_settings != null) {
        setState(() => _settings = null);
      }
      return;
    }
    try {
      final settings = await widget.clients.preferencesModelConfigManager
          .getThinkingSettingsForModel(
            providerId: binding.providerId,
            modelId: binding.modelId,
          );
      if (!mounted ||
          widget.binding?.providerId != binding.providerId ||
          widget.binding?.modelId != binding.modelId) {
        return;
      }
      setState(() => _settings = settings);
    } catch (_) {
      if (mounted) {
        setState(() => _settings = null);
      }
    }
  }

  Future<void> _pick(core_proxy.ThinkingLevel level) async {
    _closeMenu();
    final settings = _settings;
    final binding = widget.binding;
    if (settings == null || binding == null || _busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      final updated = await widget.clients.preferencesModelConfigManager
          .setThinkingLevelForModel(
            providerId: binding.providerId,
            modelId: binding.modelId,
            level: level,
          );
      if (mounted) {
        setState(() => _settings = updated);
      }
    } catch (error) {
      if (!mounted) {
        return;
      }
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('${l10n.failed}: $error')));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  /// True while the chat model offers no level to pick: the chip is still in
  /// the bar, it just cannot be turned.
  bool get _locked {
    final settings = _settings;
    return settings == null || settings.levels.length < 2;
  }

  void _showLockedHint() {
    final l10n = AppLocalizations.of(context);
    if (l10n == null) {
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(l10n.thinkingLockedHint),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _toggleMenu() {
    if (_menu != null) {
      _closeMenu();
      return;
    }
    final settings = _settings;
    if (settings == null || settings.levels.length < 2) {
      _showLockedHint();
      return;
    }
    final overlay = Overlay.of(context, rootOverlay: true);
    _menu = OverlayEntry(builder: (context) => _buildMenu(context, settings));
    overlay.insert(_menu!);
    setState(() {});
  }

  void _closeMenu() {
    _menu?.remove();
    _menu = null;
    if (mounted) {
      setState(() {});
    }
  }

  static const Color _effortAmber = Color(0xFFD99B52);
  static const Color _effortOchre = Color(0xFFD9822B);
  static const Color _effortTerracotta = Color(0xFFC96442);
  static const Color _effortDeepRust = Color(0xFFA84A2A);

  Color _effortAccentColor(
    core_proxy.ThinkingLevel level,
    Color fallback,
  ) {
    if (level == core_proxy.ThinkingLevel.off) {
      return fallback;
    }
    return switch (level) {
      core_proxy.ThinkingLevel.low => _effortAmber,
      core_proxy.ThinkingLevel.medium => _effortOchre,
      core_proxy.ThinkingLevel.high => _effortTerracotta,
      _ => _effortDeepRust,
    };
  }

  @override
  Widget build(BuildContext context) {
    final settings = _settings;
    final locked = _locked;
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final currentLevel =
        settings?.current ?? settings?.levels.firstOrNull?.level;
    final label = locked || settings == null || currentLevel == null
        ? (l10n?.thinkingChip ?? '思考')
        : thinkingLevelName(currentLevel);
    final effortColor = locked || currentLevel == null
        ? colorScheme.onSurfaceVariant.withValues(alpha: 0.42)
        : _effortAccentColor(
            currentLevel,
            colorScheme.onSurfaceVariant,
          );
    final badgeBackground = locked || currentLevel == null
        ? colorScheme.surfaceContainerHighest.withValues(alpha: 0.28)
        : currentLevel == core_proxy.ThinkingLevel.off
        ? colorScheme.onSurfaceVariant.withValues(alpha: 0.08)
        : effortColor.withValues(alpha: 0.11);

    return CompositedTransformTarget(
      link: _link,
      child: Tooltip(
        message: locked ? (l10n?.thinkingLockedHint ?? '') : '',
        waitDuration: const Duration(milliseconds: 600),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: _toggleMenu,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: badgeBackground,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 3.5,
                ),
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.0,
                    fontWeight: FontWeight.w600,
                    color: effortColor,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMenu(
    BuildContext context,
    core_proxy.ModelThinkingSettings settings,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    // Anchor the panel to the label's own box: the follower sizes to the menu
    // itself, so "above the chip" really is above the chip instead of sliding
    // to the top of the screen the way a stretched child used to.
    return SizedBox.expand(
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: _closeMenu,
            ),
          ),
          CompositedTransformFollower(
            link: _link,
            showWhenUnlinked: false,
            targetAnchor: Alignment.topLeft,
            followerAnchor: Alignment.bottomLeft,
            offset: const Offset(0, -8),
            child: Material(
              color: Colors.transparent,
              child: Container(
                width: 112,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colorScheme.outlineVariant),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: colorScheme.shadow.withValues(alpha: 0.14),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (final option in settings.levels)
                      _ThinkingMenuItem(
                        label: thinkingLevelName(option.level),
                        selected: option.level == settings.current,
                        onTap: () => _pick(option.level),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ThinkingMenuItem extends StatelessWidget {
  const _ThinkingMenuItem({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        height: 32,
        constraints: const BoxConstraints(minWidth: 88),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(
          color: selected
              ? colorScheme.onSurface.withValues(alpha: 0.06)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected
                ? colorScheme.onSurface
                : colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
