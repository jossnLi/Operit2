// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:operit2/core/proxy/generated/CoreProxyClients.g.dart';
import 'package:operit2/core/proxy/generated/CoreProxyModels.g.dart' as core;
import 'package:operit2/ui/components/model_ai/ModelAiIcons.dart';
import 'package:operit2/ui/components/model_ai/ModelAiSurfaces.dart';
import 'package:operit2/ui/features/settings/model/ProviderLogo.dart';

/// One page for everything that decides *how* the app generates.
///
/// Function mapping (which model serves which job) and the history budget were
/// two separate pages that almost always get touched together, so they share a
/// single surface: mapping on top, replay limits below, both saved on the spot.
class ModelAiGenerationSettingsPage extends StatefulWidget {
  const ModelAiGenerationSettingsPage({
    super.key,
    required this.clients,
    required this.summaries,
    required this.initialBindings,
  });

  final GeneratedCoreProxyClients clients;
  final List<core.ProviderModelSummary> summaries;
  final Map<core.FunctionType, core.FunctionModelBinding> initialBindings;

  @override
  State<ModelAiGenerationSettingsPage> createState() =>
      _ModelAiGenerationSettingsPageState();
}

class _ModelAiGenerationSettingsPageState
    extends State<ModelAiGenerationSettingsPage> {
  /// Functions worth showing without expanding anything. Multimodal recognition
  /// stays here because image input is a routine path, not a rare tweak.
  static const List<core.FunctionType> _primaryFunctions = <core.FunctionType>[
    core.FunctionType.chat,
    core.FunctionType.imageRecognition,
    core.FunctionType.summary,
    core.FunctionType.titleGeneration,
    core.FunctionType.translation,
    core.FunctionType.memory,
  ];

  static const List<core.FunctionType> _moreFunctions = <core.FunctionType>[
    core.FunctionType.audioRecognition,
    core.FunctionType.videoRecognition,
    core.FunctionType.grep,
    core.FunctionType.uiController,
    core.FunctionType.roleResponsePlanner,
  ];

  late Map<core.FunctionType, core.FunctionModelBinding> _bindings;
  core.FunctionType? _expanded;
  bool _moreOpen = false;
  bool _busy = false;
  bool _savingHistory = false;
  int? _imageTurns;
  int? _mediaTurns;

  @override
  void initState() {
    super.initState();
    _bindings = Map<core.FunctionType, core.FunctionModelBinding>.from(
      widget.initialBindings,
    );
    _refreshBindings();
    _loadHistory();
  }

  Future<void> _refreshBindings() async {
    try {
      final bindings = await widget.clients.preferencesFunctionalConfigManager
          .functionModelBindingFlow()
          .first;
      if (mounted) {
        setState(() => _bindings = bindings);
      }
    } catch (_) {
      // Keep the snapshot handed in by the caller.
    }
  }

  Future<void> _loadHistory() async {
    try {
      final preferences = widget.clients.preferencesApiPreferences;
      final image = await preferences.maxImageHistoryUserTurnsFlow().first;
      final media = await preferences.maxMediaHistoryUserTurnsFlow().first;
      if (mounted) {
        setState(() {
          _imageTurns = image;
          _mediaTurns = media;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _imageTurns = 3;
          _mediaTurns = 1;
        });
      }
    }
  }

  Future<void> _saveHistory({int? image, int? media}) async {
    final nextImage = image ?? _imageTurns;
    final nextMedia = media ?? _mediaTurns;
    if (nextImage == null || nextMedia == null || _savingHistory) {
      return;
    }
    setState(() {
      _imageTurns = nextImage;
      _mediaTurns = nextMedia;
      _savingHistory = true;
    });
    try {
      await widget.clients.preferencesApiPreferences.updateMediaHistorySettings(
        maxImageHistoryUserTurns: nextImage,
        maxMediaHistoryUserTurns: nextMedia,
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('保存失败：$error')));
      }
    } finally {
      if (mounted) {
        setState(() => _savingHistory = false);
      }
    }
  }

  Future<void> _followChat(core.FunctionType type) async {
    setState(() {
      _busy = true;
      _expanded = null;
    });
    try {
      await widget.clients.preferencesFunctionalConfigManager
          .setFunctionFollowChat(functionType: type);
      await _refreshBindings();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('保存失败：$error')));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _assign(
    core.FunctionType type,
    core.ProviderModelSummary model,
  ) async {
    setState(() {
      _busy = true;
      _expanded = null;
    });
    try {
      await widget.clients.preferencesFunctionalConfigManager
          .setModelForFunction(
            functionType: type,
            providerId: model.providerId,
            modelId: model.modelId,
          );
      await _refreshBindings();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('保存失败：$error')));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _followAll() async {
    setState(() => _busy = true);
    try {
      await widget.clients.preferencesFunctionalConfigManager
          .setAllFunctionsFollowChat();
      await _refreshBindings();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('保存失败：$error')));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    final following = _bindings.values
        .where((binding) => binding.followsChat)
        .length;
    return ModelAiPageScaffold(
      title: '生成设置',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          ModelAiMetrics.pagePadding,
          2,
          ModelAiMetrics.pagePadding,
          28,
        ),
        children: <Widget>[
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: ModelAiMetrics.maxContentWidth,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _sectionLabel(
                    context,
                    '功能映射',
                    action: TextButton(
                      onPressed: _busy ? null : _followAll,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        '全部跟随对话',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: palette.textTertiary,
                        ),
                      ),
                    ),
                  ),
                  _group(context, <Widget>[
                    for (
                      var index = 0;
                      index < _primaryFunctions.length;
                      index++
                    ) ...<Widget>[
                      if (index > 0) _divider(context),
                      _functionRow(context, _primaryFunctions[index]),
                    ],
                    _divider(context),
                    _moreRow(context, following),
                  ]),
                  if (_moreOpen) ...<Widget>[
                    const SizedBox(height: 8),
                    _group(context, <Widget>[
                      for (
                        var index = 0;
                        index < _moreFunctions.length;
                        index++
                      ) ...<Widget>[
                        if (index > 0) _divider(context),
                        _functionRow(context, _moreFunctions[index]),
                      ],
                    ]),
                  ],
                  const SizedBox(height: 22),
                  _sectionLabel(context, '历史'),
                  _group(context, <Widget>[
                    _historyRow(
                      context,
                      label: '图片历史',
                      hint: '回放到对话里的图片轮数',
                      value: _imageTurns ?? 3,
                      min: 0,
                      max: 20,
                      onChanged: (next) => _saveHistory(image: next),
                    ),
                    _divider(context),
                    _historyRow(
                      context,
                      label: '媒体历史',
                      hint: '音频、视频与文件引用',
                      value: _mediaTurns ?? 1,
                      min: 0,
                      max: 10,
                      onChanged: (next) => _saveHistory(media: next),
                    ),
                  ]),
                  const SizedBox(height: 14),
                  Text(
                    '未单独指定的功能一律跟随当前对话模型；单改一项不会影响其他功能。改动即时生效。',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: palette.textTertiary,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(BuildContext context, String text, {Widget? action}) {
    final palette = ModelAiPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 12, 2, 8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: palette.textSecondary,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.2,
              ),
            ),
          ),
          ?action,
        ],
      ),
    );
  }

  Widget _group(BuildContext context, List<Widget> children) {
    return ModelAiSection(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }

  Widget _divider(BuildContext context) {
    return Divider(
      height: 1,
      thickness: 1,
      indent: 12,
      endIndent: 12,
      color: ModelAiPalette.of(context).border.withValues(alpha: 0.4),
    );
  }

  Widget _functionRow(BuildContext context, core.FunctionType type) {
    final palette = ModelAiPalette.of(context);
    final binding = _bindings[type];
    final follows = binding?.followsChat ?? true;
    final model = binding == null
        ? null
        : _findModel(binding.providerId, binding.modelId);
    final value = follows
        ? '跟随对话模型'
        : (model == null
              ? binding?.modelId ?? '未设置'
              : '${model.providerName} · ${model.modelId}');
    final expanded = _expanded == type;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: _busy
                ? null
                : () => setState(() => _expanded = expanded ? null : type),
            child: SizedBox(
              height: 50,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: <Widget>[
                    Icon(
                      _iconFor(type),
                      size: 16,
                      color: follows ? palette.textTertiary : palette.accent,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _label(type),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.2,
                          letterSpacing: -0.1,
                          fontWeight: FontWeight.w500,
                          color: palette.text,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 11.3,
                          letterSpacing: 0.1,
                          color: follows
                              ? palette.textTertiary
                              : palette.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 2),
                    AnimatedRotation(
                      turns: expanded ? 0.25 : 0,
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      child: Icon(
                        ModelAiIcons.chevron,
                        size: 15,
                        color: palette.textTertiary.withValues(alpha: 0.75),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (expanded) _inlinePicker(context, type, follows, binding),
      ],
    );
  }

  Widget _moreRow(BuildContext context, int following) {
    final palette = ModelAiPalette.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => setState(() => _moreOpen = !_moreOpen),
        child: SizedBox(
          height: 46,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: <Widget>[
                Text(
                  '更多功能',
                  style: TextStyle(
                    fontSize: 12.8,
                    letterSpacing: -0.1,
                    color: palette.textSecondary,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${_moreFunctions.length} 项 · 识别与高级',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: palette.textTertiary),
                  ),
                ),
                AnimatedRotation(
                  turns: _moreOpen ? 0.25 : 0,
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  child: Icon(
                    ModelAiIcons.chevron,
                    size: 15,
                    color: palette.textTertiary.withValues(alpha: 0.75),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _inlinePicker(
    BuildContext context,
    core.FunctionType type,
    bool follows,
    core.FunctionModelBinding? binding,
  ) {
    final palette = ModelAiPalette.of(context);
    return Container(
      color: palette.inset.withValues(alpha: 0.32),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _pickerRow(
            context,
            icon: ModelAiIcons.refresh,
            title: '跟随对话模型',
            subtitle: '自动复用当前对话绑定',
            selected: follows,
            onTap: _busy ? null : () => _followChat(type),
          ),
          if (widget.summaries.isNotEmpty) ...<Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
              child: Text(
                '指定模型',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: palette.textTertiary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            for (final model in widget.summaries)
              _pickerRow(
                context,
                leading: ProviderLogo(
                  providerTypeId: model.providerTypeId,
                  fallbackName: model.providerName,
                  size: 22,
                  preserveBrandColor: true,
                ),
                title: model.modelId,
                subtitle: model.providerName,
                selected:
                    !follows &&
                    binding?.providerId == model.providerId &&
                    binding?.modelId == model.modelId,
                onTap: _busy ? null : () => _assign(type, model),
              ),
            if (!follows && binding == null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '当前绑定不在模型库里，去供应商详情检查一下。',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: palette.warning,
                    height: 1.4,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _pickerRow(
    BuildContext context, {
    IconData? icon,
    required String title,
    required String subtitle,
    required bool selected,
    required VoidCallback? onTap,
    Widget? leading,
  }) {
    final palette = ModelAiPalette.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 22,
              height: 22,
              child: Center(
                child:
                    leading ??
                    Icon(
                      icon ?? ModelAiIcons.model,
                      size: 15,
                      color: selected ? palette.accent : palette.textTertiary,
                    ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.6,
                      color: selected ? palette.accent : palette.text,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.4,
                      color: palette.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
            if (selected)
              Icon(ModelAiIcons.selection, size: 16, color: palette.accent),
          ],
        ),
      ),
    );
  }

  Widget _historyRow(
    BuildContext context, {
    required String label,
    required String hint,
    required int value,
    required int min,
    required int max,
    required ValueChanged<int> onChanged,
  }) {
    final palette = ModelAiPalette.of(context);
    final current = value.clamp(min, max);
    Widget step(IconData icon, VoidCallback? onTap) {
      return InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 28,
          height: 28,
          child: Icon(
            icon,
            size: 14,
            color: onTap == null
                ? palette.textTertiary.withValues(alpha: 0.35)
                : palette.textSecondary,
          ),
        ),
      );
    }

    return SizedBox(
      height: 54,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 13.2,
                      fontWeight: FontWeight.w500,
                      letterSpacing: -0.1,
                      color: palette.text,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    hint,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.6,
                      color: palette.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              height: 30,
              decoration: BoxDecoration(
                color: palette.background,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: palette.border.withValues(alpha: 0.55),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  step(
                    Icons.remove_rounded,
                    _savingHistory || current <= min
                        ? null
                        : () => onChanged(current - 1),
                  ),
                  SizedBox(
                    width: 42,
                    child: Text(
                      current == 0 ? '关闭' : '$current 轮',
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 11.4,
                        fontWeight: FontWeight.w600,
                        color: palette.text,
                      ),
                    ),
                  ),
                  step(
                    ModelAiIcons.add,
                    _savingHistory || current >= max
                        ? null
                        : () => onChanged(current + 1),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _iconFor(core.FunctionType type) {
    return switch (type) {
      core.FunctionType.chat => ModelAiIcons.chatFunction,
      core.FunctionType.summary => ModelAiIcons.summaryFunction,
      core.FunctionType.titleGeneration => ModelAiIcons.titleFunction,
      core.FunctionType.memory => ModelAiIcons.memoryFunction,
      core.FunctionType.uiController => ModelAiIcons.uiControlFunction,
      core.FunctionType.translation => ModelAiIcons.translationFunction,
      core.FunctionType.grep => ModelAiIcons.retrievalFunction,
      core.FunctionType.roleResponsePlanner => ModelAiIcons.rolePlannerFunction,
      core.FunctionType.imageRecognition => ModelAiIcons.imageFunction,
      core.FunctionType.audioRecognition => ModelAiIcons.audioFunction,
      core.FunctionType.videoRecognition => ModelAiIcons.videoFunction,
    };
  }

  String _label(core.FunctionType type) {
    return switch (type) {
      core.FunctionType.chat => '对话',
      core.FunctionType.summary => '摘要',
      core.FunctionType.titleGeneration => '标题生成',
      core.FunctionType.memory => '记忆',
      core.FunctionType.uiController => '界面控制',
      core.FunctionType.translation => '翻译',
      core.FunctionType.grep => '内容检索',
      core.FunctionType.roleResponsePlanner => '角色回复规划',
      core.FunctionType.imageRecognition => '图片识别',
      core.FunctionType.audioRecognition => '音频识别',
      core.FunctionType.videoRecognition => '视频识别',
    };
  }

  core.ProviderModelSummary? _findModel(String providerId, String modelId) {
    for (final model in widget.summaries) {
      if (model.providerId == providerId && model.modelId == modelId) {
        return model;
      }
    }
    return null;
  }
}
