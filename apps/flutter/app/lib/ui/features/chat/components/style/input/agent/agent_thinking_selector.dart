import 'package:flutter/material.dart';

import 'package:operit2/ui/common/icons/operit_icons.dart';

import '../../../../../../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../../../../../../core/proxy/generated/CoreProxyModels.g.dart'
    as core_proxy;
import '../../../../../../../l10n/generated/app_localizations.dart';
import '../../../../../../common/ThinkingLevelText.dart';
import '../../../../../../common/contributions/ToolPkgChatUiCatalog.dart';

/// The chat model's thinking level, one tap away from the composer.
///
/// It reads the level straight from the model's own settings, so a model that
/// cannot think simply does not offer the chip at all.
class AgentThinkingSelector extends StatefulWidget {
  const AgentThinkingSelector({
    super.key,
    required this.clients,
    required this.chatId,
  });

  final GeneratedCoreProxyClients clients;
  final String? chatId;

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
    if (oldWidget.chatId != widget.chatId ||
        oldWidget.clients != widget.clients) {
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
    final chatId = widget.chatId;
    if (chatId == null) {
      return;
    }
    try {
      final binding = await _currentBinding(chatId);
      if (binding == null) {
        return;
      }
      final settings = await widget.clients.preferencesModelConfigManager
          .getThinkingSettingsForModel(
            providerId: binding.providerId,
            modelId: binding.modelId,
          );
      if (!mounted || widget.chatId != chatId) {
        return;
      }
      setState(() => _settings = settings);
    } catch (_) {
      if (mounted) {
        setState(() => _settings = null);
      }
    }
  }

  Future<core_proxy.FunctionModelBinding?> _currentBinding(
    String chatId,
  ) async {
    final selection = await ToolPkgChatUiCatalog(
      clients: widget.clients,
    ).loadModelSelection(chatId: chatId);
    return selection.singleBinding;
  }

  Future<void> _pick(core_proxy.ThinkingLevel level) async {
    _closeMenu();
    final chatId = widget.chatId;
    final settings = _settings;
    if (chatId == null || settings == null || _busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      final binding = await _currentBinding(chatId);
      if (binding == null) {
        return;
      }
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

  void _toggleMenu() {
    if (_menu != null) {
      _closeMenu();
      return;
    }
    final settings = _settings;
    if (settings == null || settings.levels.length < 2) {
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

  @override
  Widget build(BuildContext context) {
    final settings = _settings;
    if (settings == null || settings.levels.length < 2) {
      return const SizedBox.shrink();
    }
    final colorScheme = Theme.of(context).colorScheme;
    final expanded = _menu != null;
    return CompositedTransformTarget(
      link: _link,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(end: 2),
        child: Material(
          color: expanded
              ? colorScheme.onSurface.withValues(alpha: 0.06)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          child: InkWell(
            borderRadius: BorderRadius.circular(9),
            onTap: _toggleMenu,
            child: SizedBox(
              height: 30,
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(7, 0, 6, 0),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      thinkingLevelName(
                        settings.current ?? settings.levels.first.level,
                      ),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 3),
                    Icon(
                      OperitIcons.expand_more_rounded,
                      size: 13,
                      color: colorScheme.onSurfaceVariant.withValues(
                        alpha: 0.7,
                      ),
                    ),
                  ],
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
    return Stack(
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
          offset: const Offset(0, -6),
          child: Align(
            alignment: Alignment.topLeft,
            child: Material(
              color: Colors.transparent,
              child: Container(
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
        ),
      ],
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
