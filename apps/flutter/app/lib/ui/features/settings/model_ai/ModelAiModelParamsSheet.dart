// ignore_for_file: file_names

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:operit2/core/proxy/generated/CoreProxyClients.g.dart';
import 'package:operit2/core/proxy/generated/CoreProxyModels.g.dart' as core;
import 'package:operit2/ui/components/model_ai/ModelAiSurfaces.dart';
import 'package:operit2/ui/features/settings/model/ProviderLogo.dart';

/// Shows a bottom sheet to configure per-model parameters (`thinkingLevel`,
/// `temperature`, `toolCall`), test connectivity, or set as the main chat model.
Future<bool> showModelAiModelParamsSheet({
  required BuildContext context,
  required GeneratedCoreProxyClients clients,
  required core.ProviderModelSummary model,
  required bool isChatModel,
  VoidCallback? onUpdated,
}) async {
  final changed = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (sheetContext) => _ModelAiModelParamsSheet(
      clients: clients,
      model: model,
      isChatModel: isChatModel,
      onUpdated: onUpdated,
    ),
  );
  return changed ?? false;
}

class _ModelAiModelParamsSheet extends StatefulWidget {
  const _ModelAiModelParamsSheet({
    required this.clients,
    required this.model,
    required this.isChatModel,
    this.onUpdated,
  });

  final GeneratedCoreProxyClients clients;
  final core.ProviderModelSummary model;
  final bool isChatModel;
  final VoidCallback? onUpdated;

  @override
  State<_ModelAiModelParamsSheet> createState() =>
      _ModelAiModelParamsSheetState();
}

class _ModelAiModelParamsSheetState extends State<_ModelAiModelParamsSheet> {
  static const List<core.ThinkingLevel> _defaultLevels = <core.ThinkingLevel>[
    core.ThinkingLevel.off,
    core.ThinkingLevel.low,
    core.ThinkingLevel.medium,
    core.ThinkingLevel.high,
    core.ThinkingLevel.max,
  ];

  bool _loading = true;
  bool _savingThinking = false;
  bool _savingToolCall = false;
  bool _testing = false;
  bool _settingChat = false;
  bool _changed = false;

  late bool _isChatModel;
  late List<core.ThinkingLevel> _availableLevels;
  core.ThinkingLevel _thinkingLevel = core.ThinkingLevel.off;
  double _temperature = 0.7;
  bool _toolCallEnabled = false;
  List<Object?> _rawParameters = const <Object?>[];
  core.ModelCapabilities? _currentCapabilities;
  String? _testStatus;
  bool _testSuccess = true;

  @override
  void initState() {
    super.initState();
    _isChatModel = widget.isChatModel;
    _toolCallEnabled = widget.model.capabilities.toolCall;
    _currentCapabilities = widget.model.capabilities;
    _availableLevels = _initialLevels();
    _loadModelDetails();
  }

  List<core.ThinkingLevel> _initialLevels() {
    final efforts = widget.model.thinking.efforts;
    if (efforts.isNotEmpty) {
      return <core.ThinkingLevel>[
        if (widget.model.thinking.toggle &&
            !efforts.contains(core.ThinkingLevel.off))
          core.ThinkingLevel.off,
        ...efforts,
      ];
    }
    if (!widget.model.thinking.supported) {
      return const <core.ThinkingLevel>[core.ThinkingLevel.off];
    }
    return _defaultLevels;
  }

  Future<void> _loadModelDetails() async {
    try {
      final config = await widget.clients.preferencesModelConfigManager
          .getResolvedModelConfig(
            providerId: widget.model.providerId,
            modelId: widget.model.modelId,
          );
      final params = await widget.clients.preferencesModelConfigManager
          .getModelParametersForModel(
            providerId: widget.model.providerId,
            modelId: widget.model.modelId,
          );
      core.ModelThinkingSettings? thinkingSettings;
      try {
        thinkingSettings = await widget.clients.preferencesModelConfigManager
            .getThinkingSettingsForModel(
              providerId: widget.model.providerId,
              modelId: widget.model.modelId,
            );
      } catch (_) {}
      if (!mounted) {
        return;
      }
      final offered =
          thinkingSettings?.levels.map((item) => item.level).toList() ??
          _initialLevels();
      final effectiveLevels = offered.isEmpty
          ? const <core.ThinkingLevel>[core.ThinkingLevel.off]
          : offered;
      final resolvedLevel =
          thinkingSettings?.current ??
          config.thinkingLevel ??
          effectiveLevels.first;
      final initialLevel = effectiveLevels.contains(resolvedLevel)
          ? resolvedLevel
          : effectiveLevels.first;
      setState(() {
        _availableLevels = effectiveLevels;
        _thinkingLevel = initialLevel;
        _toolCallEnabled = config.capabilities.toolCall;
        _currentCapabilities = config.capabilities;
        _rawParameters = params;
        _temperature = _extractTemperature(params) ?? 0.7;
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  double? _extractTemperature(List<Object?> params) {
    for (final item in params) {
      if (item is Map) {
        final apiName = item['apiName']?.toString().toLowerCase();
        if (apiName == 'temperature') {
          final current = item['currentValue'];
          if (current is num) {
            return current.toDouble().clamp(0.0, 2.0);
          }
          final parsed = double.tryParse(current?.toString() ?? '');
          if (parsed != null) {
            return parsed.clamp(0.0, 2.0);
          }
        }
      }
    }
    return null;
  }

  String _thinkingLabel(core.ThinkingLevel level) {
    return switch (level) {
      core.ThinkingLevel.off => 'off',
      core.ThinkingLevel.low => 'low',
      core.ThinkingLevel.medium => 'medium',
      core.ThinkingLevel.high => 'high',
      core.ThinkingLevel.max => 'max',
      _ => level.value.toLowerCase(),
    };
  }

  Future<void> _updateThinkingLevel(core.ThinkingLevel level) async {
    if (_savingThinking ||
        _thinkingLevel == level ||
        !_availableLevels.contains(level)) {
      return;
    }
    final previous = _thinkingLevel;
    setState(() {
      _thinkingLevel = level;
      _savingThinking = true;
    });
    HapticFeedback.selectionClick();
    try {
      final updated = await widget.clients.preferencesModelConfigManager
          .setThinkingLevelForModel(
            providerId: widget.model.providerId,
            modelId: widget.model.modelId,
            level: level,
          );
      if (mounted) {
        final nextLevels = updated.levels.map((item) => item.level).toList();
        setState(() {
          if (nextLevels.isNotEmpty) {
            _availableLevels = nextLevels;
          }
          if (updated.current != null) {
            _thinkingLevel = updated.current!;
          }
        });
      }
      _changed = true;
      widget.onUpdated?.call();
    } catch (error) {
      if (mounted) {
        setState(() => _thinkingLevel = previous);
        final messenger = ScaffoldMessenger.of(context);
        messenger.clearSnackBars();
        messenger.showSnackBar(SnackBar(content: Text('更新推理等级失败：$error')));
      }
    } finally {
      if (mounted) {
        setState(() => _savingThinking = false);
      }
    }
  }

  Future<void> _saveTemperature(double value) async {
    final rounded = (value * 20).round() / 20.0;
    final updated = <Object?>[];
    var found = false;
    for (final item in _rawParameters) {
      if (item is Map) {
        final map = Map<String, Object?>.from(
          item.map((k, v) => MapEntry(k.toString(), v)),
        );
        if (map['apiName']?.toString().toLowerCase() == 'temperature') {
          map['currentValue'] = rounded;
          map['isEnabled'] = true;
          found = true;
        }
        updated.add(map);
      } else {
        updated.add(item);
      }
    }
    if (!found) {
      updated.add(<String, Object?>{
        'id': 'temperature',
        'name': 'Temperature',
        'apiName': 'temperature',
        'description': '控制输出随机性，越低越稳定，越高越发散。',
        'defaultValue': 0.7,
        'currentValue': rounded,
        'isEnabled': true,
        'valueType': 'FLOAT',
        'minValue': 0.0,
        'maxValue': 2.0,
        'category': 'GENERATION',
        'isCustom': false,
      });
    }
    try {
      await widget.clients.preferencesModelConfigManager
          .updateParametersForModel(
            providerId: widget.model.providerId,
            modelId: widget.model.modelId,
            parameters: updated,
          );
      _rawParameters = updated;
      _changed = true;
      widget.onUpdated?.call();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('保存 Temperature 失败：$error')),
        );
      }
    }
  }

  Future<void> _toggleToolCall(bool enabled) async {
    if (_savingToolCall) {
      return;
    }
    final prev = _toolCallEnabled;
    final baseCaps = _currentCapabilities ?? widget.model.capabilities;
    final nextCaps = core.ModelCapabilities(
      directImage: baseCaps.directImage,
      directAudio: baseCaps.directAudio,
      directVideo: baseCaps.directVideo,
      toolCall: enabled,
    );
    setState(() {
      _toolCallEnabled = enabled;
      _savingToolCall = true;
    });
    try {
      await widget.clients.preferencesModelConfigManager
          .updateCapabilitiesForModel(
            providerId: widget.model.providerId,
            modelId: widget.model.modelId,
            capabilities: nextCaps,
          );
      _currentCapabilities = nextCaps;
      _changed = true;
      widget.onUpdated?.call();
    } catch (error) {
      if (mounted) {
        setState(() => _toolCallEnabled = prev);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('更新工具调用能力失败：$error')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _savingToolCall = false);
      }
    }
  }

  Future<void> _testConnection() async {
    if (_testing) {
      return;
    }
    setState(() {
      _testing = true;
      _testStatus = null;
    });
    final watch = Stopwatch()..start();
    try {
      final report = await widget.clients.application.testModelConnection(
        providerId: widget.model.providerId,
        modelId: widget.model.modelId,
      );
      watch.stop();
      final chatOk = report.items.any((item) => item.success);
      final firstError = report.items
          .where((item) => !item.success && (item.error?.isNotEmpty ?? false))
          .map((item) => item.error!)
          .firstOrNull;
      if (mounted) {
        setState(() {
          _testSuccess = chatOk;
          _testStatus = chatOk
              ? '连通正常 · ${watch.elapsedMilliseconds}ms'
              : (firstError ?? '连通测试失败');
        });
      }
    } catch (error) {
      watch.stop();
      if (mounted) {
        setState(() {
          _testSuccess = false;
          _testStatus = '测试失败：$error';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _testing = false);
      }
    }
  }

  Future<void> _setAsMainChat() async {
    if (_settingChat || _isChatModel) {
      return;
    }
    setState(() => _settingChat = true);
    try {
      await widget.clients.preferencesFunctionalConfigManager
          .setModelForFunction(
            functionType: core.FunctionType.chat,
            providerId: widget.model.providerId,
            modelId: widget.model.modelId,
          );
      _changed = true;
      widget.onUpdated?.call();
      if (mounted) {
        setState(() => _isChatModel = true);
        Navigator.of(context).pop(true);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('设置主对话模型失败：$error')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _settingChat = false);
      }
    }
  }

  String _formatContext(double tokens) {
    if (tokens >= 1000000) {
      final m = tokens / 1000000;
      return '${m % 1 == 0 ? m.toInt() : m.toStringAsFixed(1)}M 上下文';
    }
    if (tokens >= 1000) {
      return '${(tokens / 1000).round()}K 上下文';
    }
    return '${tokens.toStringAsFixed(0)} 上下文';
  }

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    final bottomPadding = MediaQuery.of(context).viewPadding.bottom;
    final dark = Theme.of(context).brightness == Brightness.dark;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          Navigator.of(context).pop(_changed);
        }
      },
      child: Container(
        decoration: BoxDecoration(
          color: palette.background,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: EdgeInsets.fromLTRB(16, 10, 16, 16 + bottomPadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: palette.border,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                ProviderLogo(
                  providerTypeId: widget.model.providerTypeId,
                  fallbackName: widget.model.providerName,
                  size: 28,
                  preserveBrandColor: true,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        widget.model.modelId,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: palette.text,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${widget.model.providerName} · ${_formatContext(widget.model.context.maxContextLength)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => Navigator.of(context).pop(_changed),
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: palette.inset,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.close_rounded,
                      size: 16,
                      color: palette.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              decoration: BoxDecoration(
                color: dark
                    ? palette.group
                    : Theme.of(context).colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: palette.border.withValues(alpha: 0.7),
                ),
              ),
              padding: const EdgeInsets.all(14),
              child: _loading
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 28),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Text(
                              '默认推理等级',
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: palette.text,
                                  ),
                            ),
                            Text(
                              _thinkingLabel(_thinkingLevel),
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: palette.accent,
                                  ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (_availableLevels.length > 1)
                          _StarfieldThinkingSlider(
                            levels: _availableLevels,
                            selected: _thinkingLevel,
                            onChanged: _updateThinkingLevel,
                          )
                        else
                          Text(
                            '当前模型不支持切换推理等级',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: palette.textTertiary),
                          ),
                        Divider(
                          height: 24,
                          color: palette.border.withValues(alpha: 0.55),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Text(
                              'Temperature',
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: palette.text,
                                  ),
                            ),
                            Text(
                              _temperature.toStringAsFixed(2),
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: palette.accent,
                                    fontFeatures: const <FontFeature>[
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                            ),
                          ],
                        ),
                        SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 4,
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 8,
                            ),
                            overlayShape: const RoundSliderOverlayShape(
                              overlayRadius: 16,
                            ),
                            activeTrackColor: palette.accent,
                            inactiveTrackColor: palette.border,
                            thumbColor: Colors.white,
                          ),
                          child: Slider(
                            value: _temperature,
                            min: 0.0,
                            max: 2.0,
                            divisions: 40,
                            onChanged: (v) => setState(() => _temperature = v),
                            onChangeEnd: _saveTemperature,
                          ),
                        ),
                        Divider(
                          height: 16,
                          color: palette.border.withValues(alpha: 0.55),
                        ),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    '启用工具调用',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          fontWeight: FontWeight.w600,
                                          color: palette.text,
                                        ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '允许模型调用工作区文件与插件工具',
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(
                                          color: palette.textTertiary,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            Switch.adaptive(
                              value: _toolCallEnabled,
                              activeTrackColor: palette.accent,
                              onChanged: _toggleToolCall,
                            ),
                          ],
                        ),
                      ],
                    ),
            ),
            if (_testStatus != null) ...<Widget>[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: (_testSuccess ? palette.success : palette.danger)
                      .withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _testStatus!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: _testSuccess ? palette.success : palette.danger,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Expanded(
                  flex: 10,
                  child: SizedBox(
                    height: 44,
                    child: TextButton(
                      onPressed: _testing ? null : _testConnection,
                      style: TextButton.styleFrom(
                        backgroundColor: palette.inset,
                        foregroundColor: palette.text,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: _testing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text(
                              '测试连通',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 16,
                  child: SizedBox(
                    height: 44,
                    child: FilledButton(
                      onPressed: (_isChatModel || _settingChat)
                          ? null
                          : _setAsMainChat,
                      style: FilledButton.styleFrom(
                        backgroundColor: palette.accent,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: palette.accent.withValues(
                          alpha: 0.45,
                        ),
                        disabledForegroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: _settingChat
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              _isChatModel ? '已为主对话模型' : '设为主对话模型',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StarfieldThinkingSlider extends StatelessWidget {
  const _StarfieldThinkingSlider({
    required this.levels,
    required this.selected,
    required this.onChanged,
  });

  final List<core.ThinkingLevel> levels;
  final core.ThinkingLevel selected;
  final ValueChanged<core.ThinkingLevel> onChanged;

  void _pickAt(double dx, double width) {
    if (width <= 0 || levels.isEmpty) {
      return;
    }
    final ratio = (dx / width).clamp(0.0, 1.0);
    final idx = (ratio * (levels.length - 1)).round().clamp(
      0,
      levels.length - 1,
    );
    onChanged(levels[idx]);
  }

  @override
  Widget build(BuildContext context) {
    final idx = levels.indexOf(selected).clamp(0, levels.length - 1);
    final fraction = levels.length <= 1 ? 0.0 : idx / (levels.length - 1);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        const height = 28.0;
        const thumbSize = 24.0;
        final usable = math.max(1.0, width - thumbSize - 4);
        final thumbLeft = 2.0 + usable * fraction;

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => _pickAt(d.localPosition.dx, width),
          onHorizontalDragUpdate: (d) => _pickAt(d.localPosition.dx, width),
          child: SizedBox(
            height: height,
            width: width,
            child: Stack(
              alignment: Alignment.centerLeft,
              children: <Widget>[
                CustomPaint(
                  size: Size(width, height),
                  painter: _StarfieldTrackPainter(
                    fraction: fraction,
                    dark: Theme.of(context).brightness == Brightness.dark,
                  ),
                ),
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 140),
                  curve: Curves.easeOutCubic,
                  left: thumbLeft,
                  child: Container(
                    width: thumbSize,
                    height: thumbSize,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.2),
                          blurRadius: 6,
                          offset: const Offset(0, 1.5),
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
    );
  }
}

class _StarfieldTrackPainter extends CustomPainter {
  const _StarfieldTrackPainter({required this.fraction, required this.dark});

  final double fraction;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.height / 2),
    );
    final bgPaint = Paint()
      ..color = dark ? const Color(0xFF2C2F36) : const Color(0xFFE5E7EB);
    canvas.drawRRect(rrect, bgPaint);

    final activeWidth = (size.width * fraction.clamp(0.08, 1.0)).clamp(
      size.height,
      size.width,
    );
    final activeRect = Rect.fromLTWH(0, 0, activeWidth, size.height);
    final activeRRect = RRect.fromRectAndRadius(
      activeRect,
      Radius.circular(size.height / 2),
    );
    final gradientPaint = Paint()
      ..shader = const LinearGradient(
        colors: <Color>[
          Color(0xFF60A5FA),
          Color(0xFF3B82F6),
          Color(0xFF6366F1),
        ],
      ).createShader(activeRect);
    canvas.drawRRect(activeRRect, gradientPaint);

    // Subtle star dots inside the active region.
    canvas.save();
    canvas.clipRRect(activeRRect);
    final starPaint = Paint()..color = Colors.white.withValues(alpha: 0.72);
    final stars = <Offset>[
      Offset(size.width * 0.14, size.height * 0.34),
      Offset(size.width * 0.23, size.height * 0.68),
      Offset(size.width * 0.36, size.height * 0.38),
      Offset(size.width * 0.48, size.height * 0.64),
    ];
    for (var i = 0; i < stars.length; i++) {
      if (stars[i].dx < activeWidth - 8) {
        canvas.drawCircle(stars[i], i.isEven ? 1.2 : 1.5, starPaint);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StarfieldTrackPainter oldDelegate) =>
      oldDelegate.fraction != fraction || oldDelegate.dark != dark;
}
