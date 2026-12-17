// ignore_for_file: file_names

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:operit_ui/operit_ui.dart' show OperitPalette;

import '../../../../../../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../../../../../../core/proxy/generated/CoreProxyModels.g.dart'
    as core_proxy;
import '../../../../../../../l10n/generated/app_localizations.dart';
import '../../../../../../common/ThinkingLevelText.dart';
import '../../../../../../common/icons/operit_icons.dart';
import '../../../../../settings/model/ProviderLogo.dart';

const Color _effortLowBlue = Color(0xFF60A5FA);
const Color _effortMediumBlue = Color(0xFF3B82F6);
const Color _effortHighIndigo = Color(0xFF6366F1);
const Color _effortMaxViolet = Color(0xFF8B5CF6);

/// Resolves the blue-to-violet accent color aligned with Operit's brand theme.
Color _effortAccentColor(core_proxy.ThinkingLevel level, Color fallback) {
  if (level == core_proxy.ThinkingLevel.off) {
    return fallback;
  }
  return switch (level) {
    core_proxy.ThinkingLevel.low => _effortLowBlue,
    core_proxy.ThinkingLevel.medium => _effortMediumBlue,
    core_proxy.ThinkingLevel.high => _effortHighIndigo,
    _ => _effortMaxViolet,
  };
}

Color _gradientEndColor(double fraction) {
  final t = fraction.clamp(0.0, 1.0);
  if (t < 0.45) {
    return Color.lerp(_effortLowBlue, _effortMediumBlue, t / 0.45)!;
  }
  if (t < 0.8) {
    return Color.lerp(_effortMediumBlue, _effortHighIndigo, (t - 0.45) / 0.35)!;
  }
  return Color.lerp(_effortHighIndigo, _effortMaxViolet, (t - 0.8) / 0.2)!;
}

class QuickModelOption {
  const QuickModelOption({
    required this.provider,
    required this.model,
    required this.isSelected,
  });

  final core_proxy.ProviderProfile provider;
  final core_proxy.ModelProfile model;
  final bool isSelected;

  String get label => model.id;
}

/// Unified Model Seat + Vertical Quick-Select + Horizontal Starfield Effort Slider,
/// modeled after OpenMinis `DshModelSeatButton`.
class AgentModelThinkingSeat extends StatefulWidget {
  const AgentModelThinkingSeat({
    super.key,
    required this.clients,
    required this.modelLabel,
    required this.providerTypeId,
    required this.providerName,
    required this.chatBinding,
    required this.modelProfiles,
    required this.fullModelPickerOpen,
    required this.anchorLink,
    required this.anchorKey,
    required this.onOpenFullModelPicker,
    required this.onSelectQuickModel,
  });

  final GeneratedCoreProxyClients clients;
  final String modelLabel;
  final String providerTypeId;
  final String providerName;
  final core_proxy.FunctionModelBinding? chatBinding;
  final List<core_proxy.ProviderProfile> modelProfiles;
  final bool fullModelPickerOpen;
  final LayerLink anchorLink;
  final GlobalKey anchorKey;
  final VoidCallback? onOpenFullModelPicker;
  final Future<void> Function(
    core_proxy.ProviderProfile provider,
    core_proxy.ModelProfile model,
  ) onSelectQuickModel;

  @override
  State<AgentModelThinkingSeat> createState() => AgentModelThinkingSeatState();
}

class AgentModelThinkingSeatState extends State<AgentModelThinkingSeat> {
  static const double _dragSlop = 6;
  static const double _effortStepWidth = 44;
  static const double _modelRowHeight = 38;

  core_proxy.ModelThinkingSettings? _settings;
  bool _busy = false;
  OverlayEntry? _overlayEntry;

  bool _menuOpen = false;
  bool _horizontalDragging = false;
  bool _verticalDragging = false;

  int _dragEffortIdx = 0;
  double _dragFraction = 0;
  int _highlightedModelIdx = 0;
  int _gestureMode = 0; // 0=undecided, 1=horizontal, 2=vertical
  Offset _dragDelta = Offset.zero;

  @override
  void initState() {
    super.initState();
    unawaited(_reloadThinkingSettings());
  }

  @override
  void didUpdateWidget(covariant AgentModelThinkingSeat oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.clients != widget.clients ||
        oldWidget.chatBinding?.providerId != widget.chatBinding?.providerId ||
        oldWidget.chatBinding?.modelId != widget.chatBinding?.modelId) {
      unawaited(_reloadThinkingSettings());
    }
    if (_overlayEntry != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _overlayEntry?.markNeedsBuild();
        }
      });
    }
  }

  @override
  void dispose() {
    _removeOverlay();
    super.dispose();
  }

  /// Refreshes thinking settings from the core config manager.
  Future<void> reloadThinkingSettings() => _reloadThinkingSettings();

  Future<void> _reloadThinkingSettings() async {
    unawaited(
      ProviderCustomIconStore.instance.ensureLoaded(
        runtimeStorage: widget.clients.repositoryRuntimeStorageRepository,
      ),
    );
    final binding = widget.chatBinding;
    if (binding == null) {
      if (_settings != null && mounted) {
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
          widget.chatBinding?.providerId != binding.providerId ||
          widget.chatBinding?.modelId != binding.modelId) {
        return;
      }
      setState(() => _settings = settings);
      _overlayEntry?.markNeedsBuild();
    } catch (_) {
      if (mounted) {
        setState(() => _settings = null);
      }
    }
  }

  List<core_proxy.ThinkingLevel> get _effortLevels {
    final levels = _settings?.levels ?? const [];
    return levels.map((option) => option.level).toList(growable: false);
  }

  bool get _hasSlider => _effortLevels.length >= 2;

  int get _currentEffortIdx {
    final levels = _effortLevels;
    if (levels.isEmpty) return 0;
    final current = _settings?.current;
    if (current == null) return 0;
    final idx = levels.indexOf(current);
    return idx >= 0 ? idx : 0;
  }

  List<QuickModelOption> get _quickModels {
    final binding = widget.chatBinding;
    final currentProvider = widget.modelProfiles.where(
      (p) => p.id == binding?.providerId,
    );
    final otherProviders = widget.modelProfiles.where(
      (p) => p.id != binding?.providerId,
    );
    final orderedProviders = [...currentProvider, ...otherProviders];
    final items = <QuickModelOption>[];
    for (final provider in orderedProviders) {
      for (final model in provider.models) {
        if (model.id.trim().toLowerCase().contains('autoglm')) {
          continue;
        }
        final isSelected =
            binding != null &&
            provider.id == binding.providerId &&
            model.id == binding.modelId;
        items.add(
          QuickModelOption(
            provider: provider,
            model: model,
            isSelected: isSelected,
          ),
        );
        if (items.length >= 6) {
          return items;
        }
      }
    }
    return items;
  }

  Future<void> _selectThinkingLevel(core_proxy.ThinkingLevel level) async {
    final binding = widget.chatBinding;
    if (binding == null || _busy) return;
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
        _overlayEntry?.markNeedsBuild();
      }
    } catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${l10n?.failed ?? '失败'}: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _ensureOverlay() {
    if (_overlayEntry != null) {
      _overlayEntry!.markNeedsBuild();
      return;
    }
    final overlay = Overlay.of(context, rootOverlay: true);
    _overlayEntry = OverlayEntry(builder: _buildOverlay);
    overlay.insert(_overlayEntry!);
  }

  void _removeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  void _closeAllOverlays() {
    _removeOverlay();
    if (mounted) {
      setState(() {
        _menuOpen = false;
        _horizontalDragging = false;
        _verticalDragging = false;
      });
    }
  }

  void _handlePointerDown(PointerDownEvent event) {
    _gestureMode = 0;
    _dragDelta = Offset.zero;
    final levels = _effortLevels;
    _dragEffortIdx = _currentEffortIdx;
    _dragFraction = levels.length <= 1
        ? 0.0
        : _dragEffortIdx / (levels.length - 1);
    final quickModels = _quickModels;
    final selectedIdx = quickModels.indexWhere((m) => m.isSelected);
    _highlightedModelIdx = selectedIdx >= 0 ? selectedIdx : 0;
  }

  void _handlePointerMove(PointerMoveEvent event) {
    _dragDelta += event.delta;
    final levels = _effortLevels;
    final quickModels = _quickModels;

    if (_gestureMode == 0) {
      final dx = _dragDelta.dx.abs();
      final dy = _dragDelta.dy.abs();
      if (dx > _dragSlop && dx >= dy && _hasSlider) {
        setState(() {
          _gestureMode = 1;
          _horizontalDragging = true;
          _menuOpen = false;
        });
        unawaited(HapticFeedback.selectionClick());
        _ensureOverlay();
      } else if (dy > _dragSlop && dy > dx && quickModels.length >= 2) {
        setState(() {
          _gestureMode = 2;
          _verticalDragging = true;
          _menuOpen = false;
        });
        unawaited(HapticFeedback.selectionClick());
        _ensureOverlay();
      }
    }

    if (_gestureMode == 1 && levels.length >= 2) {
      final deltaSteps = _dragDelta.dx / _effortStepWidth;
      final baseIdx = _currentEffortIdx.toDouble();
      final rawIdx = (baseIdx + deltaSteps).clamp(
        0.0,
        (levels.length - 1).toDouble(),
      );
      final nextFraction = rawIdx / (levels.length - 1);
      final snapped = rawIdx.round().clamp(0, levels.length - 1);
      if (snapped != _dragEffortIdx) {
        unawaited(HapticFeedback.selectionClick());
      }
      setState(() {
        _dragFraction = nextFraction;
        _dragEffortIdx = snapped;
      });
      _overlayEntry?.markNeedsBuild();
    } else if (_gestureMode == 2 && quickModels.isNotEmpty) {
      final selectedIdx = quickModels.indexWhere((m) => m.isSelected);
      final baseIdx = selectedIdx >= 0 ? selectedIdx : 0;
      final deltaRows = (_dragDelta.dy / _modelRowHeight).round();
      final nextIdx = (baseIdx + deltaRows).clamp(0, quickModels.length - 1);
      if (nextIdx != _highlightedModelIdx) {
        unawaited(HapticFeedback.selectionClick());
        setState(() => _highlightedModelIdx = nextIdx);
        _overlayEntry?.markNeedsBuild();
      }
    }
  }

  void _handlePointerEnd() {
    if (_gestureMode == 1) {
      final chosen = _effortLevels.elementAtOrNull(_dragEffortIdx);
      _closeAllOverlays();
      if (chosen != null && chosen != _settings?.current) {
        unawaited(_selectThinkingLevel(chosen));
      }
    } else if (_gestureMode == 2) {
      final chosenModel = _quickModels.elementAtOrNull(_highlightedModelIdx);
      _closeAllOverlays();
      if (chosenModel != null && !chosenModel.isSelected) {
        unawaited(
          widget.onSelectQuickModel(chosenModel.provider, chosenModel.model),
        );
      }
    }
    _gestureMode = 0;
  }

  void _handleTap() {
    if (_gestureMode != 0) return;
    if (_menuOpen) {
      _closeAllOverlays();
      return;
    }
    setState(() {
      _menuOpen = true;
      _horizontalDragging = false;
      _verticalDragging = false;
    });
    _ensureOverlay();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = OperitPalette.of(context);
    final colorScheme = theme.colorScheme;
    final settings = _settings;
    final locked = settings == null || settings.levels.length < 2;
    final currentLevel =
        settings?.current ?? settings?.levels.firstOrNull?.level;
    final alwaysOn = settings != null && thinkingAlwaysOn(settings.spec);
    final effectiveLevel =
        currentLevel ??
        (alwaysOn
            ? core_proxy.ThinkingLevel.enabled
            : core_proxy.ThinkingLevel.off);

    final effortColor = locked && !alwaysOn
        ? colorScheme.onSurfaceVariant.withValues(alpha: 0.55)
        : _effortAccentColor(effectiveLevel, colorScheme.onSurfaceVariant);

    final showEffortChip = settings != null;
    final effortLabel = alwaysOn
        ? 'on'
        : thinkingLevelName(effectiveLevel);

    final seatRow = Container(
      height: 32,
      constraints: const BoxConstraints(maxWidth: 228),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: colorScheme.onSurface.withValues(alpha: 0.055),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _ModelFamilyBrandBadge(
            providerId: widget.chatBinding?.providerId,
            providerTypeId: widget.providerTypeId,
            fallbackName: widget.providerName.isNotEmpty
                ? widget.providerName
                : widget.modelLabel,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              widget.modelLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: palette.ink.withValues(alpha: 0.86),
                fontSize: 13,
                fontWeight: FontWeight.w500,
                letterSpacing: -0.15,
                height: 1.0,
              ),
            ),
          ),
          if (showEffortChip) ...<Widget>[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 3.5,
              ),
              decoration: BoxDecoration(
                color: !alwaysOn && effectiveLevel == core_proxy.ThinkingLevel.off
                    ? colorScheme.onSurfaceVariant.withValues(alpha: 0.08)
                    : effortColor.withValues(alpha: 0.11),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                effortLabel,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 11,
                  height: 1.0,
                  fontWeight: FontWeight.w600,
                  color: effortColor,
                ),
              ),
            ),
          ],
        ],
      ),
    );

    return CompositedTransformTarget(
      key: widget.anchorKey,
      link: widget.anchorLink,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _handlePointerDown,
        onPointerMove: _handlePointerMove,
        onPointerUp: (_) => _handlePointerEnd(),
        onPointerCancel: (_) => _handlePointerEnd(),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _handleTap,
          child: seatRow,
        ),
      ),
    );
  }

  Widget _buildOverlay(BuildContext overlayContext) {
    final screenWidth = MediaQuery.sizeOf(overlayContext).width;
    final popoverWidth = math.min(340.0, screenWidth - 24.0);

    Widget panel;
    if (_horizontalDragging && _hasSlider) {
      panel = _buildHorizontalSliderOverlay(overlayContext, popoverWidth);
    } else if (_verticalDragging && _quickModels.isNotEmpty) {
      panel = _buildVerticalModelListOverlay(overlayContext);
    } else if (_menuOpen) {
      panel = _buildUnifiedPopoverMenu(overlayContext, popoverWidth);
    } else {
      return const SizedBox.shrink();
    }

    return SizedBox.expand(
      child: Stack(
        children: <Widget>[
          if (_menuOpen)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _closeAllOverlays,
              ),
            ),
          CompositedTransformFollower(
            link: widget.anchorLink,
            showWhenUnlinked: false,
            targetAnchor: Alignment.topLeft,
            followerAnchor: Alignment.bottomLeft,
            offset: const Offset(-12, -10),
            child: Material(
              color: Colors.transparent,
              child: panel,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHorizontalSliderOverlay(BuildContext context, double width) {
    final colorScheme = Theme.of(context).colorScheme;
    final levels = _effortLevels;
    final previewLevel =
        levels.elementAtOrNull(_dragEffortIdx) ??
        _settings?.current ??
        core_proxy.ThinkingLevel.off;
    final previewColor = _effortAccentColor(
      previewLevel,
      colorScheme.onSurfaceVariant,
    );
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: previewColor.withValues(alpha: 0.35),
          width: 0.8,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                '推理等级',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              Text(
                thinkingLevelName(previewLevel),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: previewColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          CodexStarfieldEffortSlider(
            levels: levels,
            selectedIndex: _dragEffortIdx,
            externalFraction: _dragFraction,
            onSelectLevel: _selectThinkingLevel,
          ),
        ],
      ),
    );
  }

  Widget _buildVerticalModelListOverlay(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final quickModels = _quickModels;
    return Container(
      constraints: const BoxConstraints(minWidth: 190, maxWidth: 250),
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colorScheme.outlineVariant, width: 0.8),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (var i = 0; i < quickModels.length; i++)
            Container(
              height: _modelRowHeight,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: i == _highlightedModelIdx
                    ? colorScheme.surfaceContainerHighest
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      quickModels[i].label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight:
                            i == _highlightedModelIdx ||
                                quickModels[i].isSelected
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: i == _highlightedModelIdx
                            ? colorScheme.onSurface
                            : colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  if (quickModels[i].isSelected)
                    const Icon(
                      OperitIcons.check_rounded,
                      size: 14,
                      color: _effortMediumBlue,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildUnifiedPopoverMenu(BuildContext context, double width) {
    final colorScheme = Theme.of(context).colorScheme;
    final levels = _effortLevels;
    final currentLevel = _settings?.current ?? core_proxy.ThinkingLevel.off;
    final activeEffortColor = _effortAccentColor(
      currentLevel,
      colorScheme.onSurfaceVariant,
    );
    final isHighEffort =
        _hasSlider &&
        currentLevel != core_proxy.ThinkingLevel.off &&
        _currentEffortIdx >= levels.length - 2;

    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isHighEffort
              ? _effortHighIndigo.withValues(alpha: 0.35)
              : colorScheme.outlineVariant,
          width: 0.8,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.10),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () {
              _closeAllOverlays();
              widget.onOpenFullModelPicker?.call();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: <Widget>[
                  Text(
                    '模型',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          _ModelFamilyBrandBadge(
                            providerId: widget.chatBinding?.providerId,
                            providerTypeId: widget.providerTypeId,
                            fallbackName: widget.providerName.isNotEmpty
                                ? widget.providerName
                                : widget.modelLabel,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              widget.modelLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            OperitIcons.chevron_right_rounded,
                            size: 16,
                            color: colorScheme.onSurfaceVariant.withValues(
                              alpha: 0.65,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_hasSlider) ...<Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Divider(
                height: 0.5,
                thickness: 0.5,
                color: colorScheme.outlineVariant.withValues(alpha: 0.7),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          '推理等级',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color: colorScheme.onSurface,
                          ),
                        ),
                      ),
                      Text(
                        thinkingLevelName(currentLevel),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: activeEffortColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  CodexStarfieldEffortSlider(
                    levels: levels,
                    selectedIndex: _currentEffortIdx,
                    onSelectLevel: _selectThinkingLevel,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ModelFamilyBrandBadge extends StatelessWidget {
  const _ModelFamilyBrandBadge({
    this.providerId,
    required this.providerTypeId,
    required this.fallbackName,
  });

  final String? providerId;
  final String providerTypeId;
  final String fallbackName;

  @override
  Widget build(BuildContext context) {
    return ProviderLogo(
      providerId: providerId,
      providerTypeId: providerTypeId,
      fallbackName: fallbackName,
      size: 17,
      cornerRadius: 5,
      showBackdrop: false,
      preserveBrandColor: true,
    );
  }
}

/// Codex-style 28dp track & 28dp circular knob with warm gradient fill and
/// deterministic animated starfield particles.
class CodexStarfieldEffortSlider extends StatefulWidget {
  const CodexStarfieldEffortSlider({
    super.key,
    required this.levels,
    required this.selectedIndex,
    this.externalFraction,
    required this.onSelectLevel,
  });

  final List<core_proxy.ThinkingLevel> levels;
  final int selectedIndex;
  final double? externalFraction;
  final ValueChanged<core_proxy.ThinkingLevel> onSelectLevel;

  @override
  State<CodexStarfieldEffortSlider> createState() =>
      _CodexStarfieldEffortSliderState();
}

class _CodexStarfieldEffortSliderState extends State<CodexStarfieldEffortSlider>
    with SingleTickerProviderStateMixin {
  static const double _trackHeight = 28;
  static const double _knobSize = 28;
  static const double _tickSize = 5;

  late final AnimationController _starController;
  late int _localIndex;

  static final List<List<double>> _stars = List<List<double>>.generate(22, (i) {
    final yFrac = ((i * 7 + 3) % 22) / 21.0;
    final xSeed = ((i * 13 + 5) % 29) / 29.0;
    final radius = 1.1 + (i % 3) * 0.55;
    final alpha = 0.45 + (i % 4) * 0.14;
    return <double>[xSeed, yFrac, radius, alpha];
  });

  @override
  void initState() {
    super.initState();
    _localIndex = widget.selectedIndex;
    _starController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3000),
    )..repeat();
  }

  @override
  void didUpdateWidget(covariant CodexStarfieldEffortSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex) {
      _localIndex = widget.selectedIndex;
    }
  }

  @override
  void dispose() {
    _starController.dispose();
    super.dispose();
  }

  void _pickFromX(double x, double width) {
    if (widget.levels.length < 2) return;
    const knobRadius = _knobSize / 2;
    final travel = math.max(1.0, width - _knobSize);
    final raw = ((x - knobRadius) / travel).clamp(0.0, 1.0);
    final snapped = (raw * (widget.levels.length - 1)).round().clamp(
      0,
      widget.levels.length - 1,
    );
    if (snapped != _localIndex) {
      setState(() => _localIndex = snapped);
      unawaited(HapticFeedback.selectionClick());
      widget.onSelectLevel(widget.levels[snapped]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final count = widget.levels.length;
    final targetFraction =
        widget.externalFraction ??
        (count <= 1 ? 0.0 : _localIndex / (count - 1));

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        const knobRadius = _knobSize / 2;
        final travel = math.max(0.0, width - _knobSize);

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (details) => _pickFromX(details.localPosition.dx, width),
          onHorizontalDragStart: (details) =>
              _pickFromX(details.localPosition.dx, width),
          onHorizontalDragUpdate: (details) =>
              _pickFromX(details.localPosition.dx, width),
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(end: targetFraction),
            duration: const Duration(milliseconds: 85),
            builder: (context, animatedFraction, _) {
              final knobCenterX = knobRadius + travel * animatedFraction;
              final fillWidth = (knobCenterX + knobRadius).clamp(
                _knobSize,
                width,
              );
              final isActive = animatedFraction > 0.02;
              final endColor = _gradientEndColor(animatedFraction);
              final energyAlpha = ((animatedFraction - 0.15) / 0.85).clamp(
                0.0,
                1.0,
              );

              return SizedBox(
                width: width,
                height: _trackHeight,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: Stack(
                    children: <Widget>[
                      Positioned.fill(
                        child: ColoredBox(
                          color: colorScheme.surfaceContainerHighest,
                        ),
                      ),
                      if (isActive)
                        Positioned(
                          left: 0,
                          top: 0,
                          bottom: 0,
                          width: fillWidth,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              gradient: LinearGradient(
                                colors: <Color>[_effortLowBlue, endColor],
                              ),
                            ),
                            child: energyAlpha > 0.05
                                ? AnimatedBuilder(
                                    animation: _starController,
                                    builder: (context, _) => CustomPaint(
                                      painter: _StarfieldPainter(
                                        stars: _stars,
                                        phase: _starController.value,
                                        energyAlpha: energyAlpha,
                                      ),
                                    ),
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ),
                      if (count >= 2)
                        for (var i = 0; i < count; i++)
                          Positioned(
                            left:
                                knobRadius +
                                travel * (i / (count - 1)) -
                                _tickSize / 2,
                            top: (_trackHeight - _tickSize) / 2,
                            child: Container(
                              width: _tickSize,
                              height: _tickSize,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color:
                                    (i / (count - 1)) <=
                                            animatedFraction + 0.01 &&
                                        isActive
                                    ? Colors.white.withValues(alpha: 0.78)
                                    : colorScheme.onSurface.withValues(
                                        alpha: 0.22,
                                      ),
                              ),
                            ),
                          ),
                      Positioned(
                        left: knobCenterX - knobRadius,
                        top: 0,
                        child: Container(
                          width: _knobSize,
                          height: _knobSize,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white,
                            border: Border.all(
                              color: Colors.black.withValues(alpha: 0.06),
                              width: 0.5,
                            ),
                            boxShadow: <BoxShadow>[
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.16),
                                blurRadius: 4,
                                offset: const Offset(0, 1),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _StarfieldPainter extends CustomPainter {
  const _StarfieldPainter({
    required this.stars,
    required this.phase,
    required this.energyAlpha,
  });

  final List<List<double>> stars;
  final double phase;
  final double energyAlpha;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < stars.length; i++) {
      final s = stars[i];
      final speed = 0.6 + (i % 5) * 0.25;
      final xNorm = (s[0] + phase * speed) % 1.0;
      final px = xNorm * size.width;
      final py = 0.16 * size.height + s[1] * 0.68 * size.height;
      paint.color = Colors.white.withValues(alpha: s[3] * energyAlpha);
      canvas.drawCircle(Offset(px, py), s[2], paint);
    }
  }

  @override
  bool shouldRepaint(covariant _StarfieldPainter oldDelegate) =>
      oldDelegate.phase != phase || oldDelegate.energyAlpha != energyAlpha;
}
