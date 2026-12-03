// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:operit2/core/proxy/generated/CoreProxyClients.g.dart';
import 'package:operit2/core/proxy/generated/CoreProxyModels.g.dart' as core;
import 'package:operit2/ui/components/model_ai/ModelAiIcons.dart';
import 'package:operit2/ui/components/model_ai/ModelAiSurfaces.dart';
import 'package:operit2/ui/features/settings/model/ProviderLogo.dart';
import 'package:operit2/ui/theme/OperitInputDecoration.dart';

/// Dedicated provider-model management surface.
///
/// Reads as one provider document: the brand mark and counts sit at the top,
/// then a two-tab switch separates the models already configured here from the
/// ones the provider catalog offers, so neither list crowds the other out.
class ModelAiProviderModelsPage extends StatefulWidget {
  const ModelAiProviderModelsPage({
    super.key,
    required this.providerId,
    required this.providerName,
    required this.clients,
  });

  final String providerId;
  final String providerName;
  final GeneratedCoreProxyClients clients;

  @override
  State<ModelAiProviderModelsPage> createState() =>
      _ModelAiProviderModelsPageState();
}

class _ModelAiProviderModelsPageState extends State<ModelAiProviderModelsPage> {
  final TextEditingController _search = TextEditingController();
  core.ProviderProfile? _profile;
  List<core.AvailableProviderModel> _available = const [];
  String _query = '';
  String? _pendingDelete;
  bool _busy = false;
  bool _showAvailable = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final profile = await widget.clients.preferencesModelConfigManager
          .getProviderProfile(providerId: widget.providerId);
      final available = await widget.clients.preferencesModelConfigManager
          .getAvailableProviderModels(providerId: widget.providerId);
      if (mounted) {
        setState(() {
          _profile = profile;
          _available = available;
          _pendingDelete = null;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = '$error');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _add(core.AvailableProviderModel model) async {
    setState(() => _busy = true);
    try {
      await widget.clients.preferencesModelConfigManager.createProviderModel(
        providerId: widget.providerId,
        modelId: model.modelId,
      );
      await _reload();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('添加失败：$error')));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _delete(String modelId) async {
    final inUse = await _functionsUsing(modelId);
    if (!mounted) {
      return;
    }
    if (inUse.isNotEmpty) {
      // Removing a still-assigned model leaves a binding pointing at nothing and
      // the failure only shows up later, inside a conversation.
      setState(() => _pendingDelete = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            inUse.length == 1
                ? '${inUse.first}正在使用这个模型，先给它换一个再移除'
                : '${inUse.length} 个功能正在使用这个模型，先给它们换一个再移除',
          ),
        ),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.clients.preferencesModelConfigManager.deleteModel(
        providerId: widget.providerId,
        modelId: modelId,
      );
      await _reload();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('移除失败：$error')));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  /// Names of the functions currently bound to this model.
  ///
  /// The read is best-effort: a broken binding store must not make removal
  /// impossible, so an unreadable snapshot counts as "nothing bound".
  Future<List<String>> _functionsUsing(String modelId) async {
    try {
      final bindings = await widget.clients.preferencesFunctionalConfigManager
          .functionModelBindingFlow()
          .first;
      final names = <String>[];
      for (final entry in bindings.entries) {
        if (entry.value.providerId == widget.providerId &&
            entry.value.modelId == modelId) {
          names.add(_functionName(entry.key));
        }
      }
      return names;
    } catch (_) {
      return const <String>[];
    }
  }

  String _functionName(core.FunctionType type) {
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

  List<core.AvailableProviderModel> get _addable {
    final existing = <String>{
      for (final model in _profile?.models ?? const <core.ModelProfile>[])
        model.id,
    };
    return _available
        .where((model) => !existing.contains(model.modelId))
        .toList(growable: false);
  }

  List<core.AvailableProviderModel> get _visibleAvailable {
    final query = _query.trim().toLowerCase();
    return _addable
        .where(
          (model) =>
              query.isEmpty || model.modelId.toLowerCase().contains(query),
        )
        .take(80)
        .toList(growable: false);
  }

  core.AvailableProviderModel? _catalogEntry(String modelId) {
    for (final model in _available) {
      if (model.modelId == modelId) {
        return model;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    final models = _profile?.models ?? const <core.ModelProfile>[];
    final configured = models.length;
    final addable = _addable.length;
    return ModelAiPageScaffold(
      title: '模型',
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
                  _hero(context, configured, addable),
                  const SizedBox(height: 14),
                  _tabs(context, configured, addable),
                  const SizedBox(height: 14),
                  if (_error != null) ...<Widget>[
                    ModelAiInlineError(message: _error!, onRetry: _reload),
                    const SizedBox(height: 14),
                  ],
                  if (_showAvailable)
                    ..._availableTab(context, palette)
                  else
                    ..._configuredTab(context, palette, models),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _hero(BuildContext context, int configured, int addable) {
    final palette = ModelAiPalette.of(context);
    final providerTypeId = _profile?.providerTypeId ?? '';
    return Row(
      children: <Widget>[
        ProviderLogo(
          providerTypeId: providerTypeId,
          fallbackName: widget.providerName,
          size: 30,
          showBackdrop: false,
          preserveBrandColor: !providerLogoUsesSurfaceColor(providerTypeId),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                _profile?.name ?? widget.providerName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: palette.text,
                  fontSize: 16.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '$configured 个已配置 · $addable 个可添加',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: palette.textTertiary,
                  fontSize: 11.4,
                  height: 1,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _tabs(BuildContext context, int configured, int addable) {
    final palette = ModelAiPalette.of(context);
    Widget tab(String label, int count, bool selected, VoidCallback onTap) {
      return InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.only(right: 20, top: 2),
          child: Container(
            padding: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  width: 2,
                  color: selected ? palette.text : Colors.transparent,
                ),
              ),
            ),
            child: Text(
              count > 0 ? '$label $count' : label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                letterSpacing: 0.1,
                color: selected ? palette.text : palette.textTertiary,
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: <Widget>[
        tab('已配置', configured, !_showAvailable, () {
          setState(() {
            _showAvailable = false;
            _pendingDelete = null;
          });
        }),
        tab('可添加', addable, _showAvailable, () {
          setState(() {
            _showAvailable = true;
            _pendingDelete = null;
          });
        }),
      ],
    );
  }

  List<Widget> _configuredTab(
    BuildContext context,
    ModelAiPalette palette,
    List<core.ModelProfile> models,
  ) {
    return <Widget>[
      ModelAiSection(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (models.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 18, 12, 18),
                child: Text(
                  '还没有配置模型，去「可添加」里挑几个。',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: palette.textSecondary,
                    height: 1.5,
                  ),
                ),
              )
            else
              for (var index = 0; index < models.length; index++) ...<Widget>[
                if (index > 0) _divider(context),
                _modelRow(
                  context,
                  palette,
                  title: models[index].id,
                  meta: _metaText(_catalogEntry(models[index].id)),
                  trailing: _rowAction(
                    context,
                    palette,
                    label: _pendingDelete == models[index].id ? '取消' : '移除',
                    onTap: _busy
                        ? null
                        : () => setState(
                            () => _pendingDelete =
                                _pendingDelete == models[index].id
                                ? null
                                : models[index].id,
                          ),
                  ),
                ),
                if (_pendingDelete == models[index].id)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                    child: ModelAiInlineConfirm(
                      title: '移除 ${models[index].id}？',
                      message: '只删除本机配置，不影响账号，随时可从目录加回。',
                      confirmLabel: '移除',
                      onCancel: () => setState(() => _pendingDelete = null),
                      onConfirm: () => _delete(models[index].id),
                    ),
                  ),
              ],
          ],
        ),
      ),
      const SizedBox(height: 12),
      _note(context, palette, '移除只影响本机配置；对话模型被移除后需要重新选择。'),
    ];
  }

  List<Widget> _availableTab(BuildContext context, ModelAiPalette palette) {
    final visible = _visibleAvailable;
    return <Widget>[
      _searchField(context, palette),
      const SizedBox(height: 10),
      ModelAiSection(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (visible.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 18, 12, 18),
                child: Text(
                  _available.isEmpty ? '供应商目录为空，请先在供应商详情里刷新目录。' : '没有可添加的模型。',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: palette.textSecondary,
                    height: 1.5,
                  ),
                ),
              )
            else
              for (var index = 0; index < visible.length; index++) ...<Widget>[
                if (index > 0) _divider(context),
                _modelRow(
                  context,
                  palette,
                  title: visible[index].modelId,
                  meta: _metaText(visible[index]),
                  trailing: _rowAction(
                    context,
                    palette,
                    icon: ModelAiIcons.add,
                    onTap: _busy ? null : () => _add(visible[index]),
                  ),
                ),
              ],
          ],
        ),
      ),
      const SizedBox(height: 12),
      _note(context, palette, '取自供应商目录；添加后会立刻出现在对话模型里。'),
    ];
  }

  Widget _searchField(BuildContext context, ModelAiPalette palette) {
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: palette.inset.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: <Widget>[
          Icon(ModelAiIcons.search, size: 14, color: palette.textTertiary),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _search,
              onChanged: (value) => setState(() => _query = value),
              style: TextStyle(fontSize: 12.8, color: palette.text),
              cursorHeight: 15,
              decoration: operitBorderlessInput(
                InputDecoration(
                  isCollapsed: true,
                  filled: false,
                  hintText: '搜索模型 ID',
                  hintStyle: TextStyle(
                    fontSize: 12.8,
                    color: palette.textTertiary,
                  ),
                ),
              ),
            ),
          ),
          if (_query.isNotEmpty)
            GestureDetector(
              onTap: () {
                _search.clear();
                setState(() => _query = '');
              },
              child: Icon(
                ModelAiIcons.close,
                size: 14,
                color: palette.textTertiary,
              ),
            ),
        ],
      ),
    );
  }

  Widget _modelRow(
    BuildContext context,
    ModelAiPalette palette, {
    required String title,
    required String meta,
    required Widget trailing,
  }) {
    return SizedBox(
      height: 50,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.6,
                  letterSpacing: -0.05,
                  fontWeight: FontWeight.w500,
                  color: palette.text,
                ),
              ),
            ),
            if (meta.isNotEmpty) ...<Widget>[
              const SizedBox(width: 8),
              Text(
                meta,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.3,
                  letterSpacing: 0.1,
                  color: palette.textTertiary,
                ),
              ),
            ],
            const SizedBox(width: 12),
            trailing,
          ],
        ),
      ),
    );
  }

  Widget _rowAction(
    BuildContext context,
    ModelAiPalette palette, {
    String? label,
    IconData? icon,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        height: 30,
        child: Center(
          widthFactor: 1,
          child: icon != null
              ? Icon(icon, size: 15, color: palette.textSecondary)
              : Text(
                  label ?? '',
                  style: TextStyle(
                    fontSize: 11.5,
                    letterSpacing: 0.1,
                    color: palette.textTertiary,
                  ),
                ),
        ),
      ),
    );
  }

  Widget _divider(BuildContext context) {
    return Divider(
      height: 1,
      thickness: 1,
      indent: 10,
      endIndent: 10,
      color: ModelAiPalette.of(context).border.withValues(alpha: 0.42),
    );
  }

  Widget _note(BuildContext context, ModelAiPalette palette, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: palette.textTertiary,
          fontSize: 11,
          height: 1.45,
        ),
      ),
    );
  }

  String _metaText(core.AvailableProviderModel? model) {
    if (model == null) {
      return '';
    }
    final parts = <String>[
      if (model.context != null && model.context!.maxContextLength > 0)
        _formatContext(model.context!.maxContextLength),
      if (model.capabilities?.directImage == true) '视觉',
      if (model.capabilities?.directAudio == true) '语音',
      if (model.capabilities?.toolCall == true) '工具',
    ];
    return parts.join(' · ');
  }

  String _formatContext(double value) {
    if (value >= 1_000_000) {
      return '${(value / 1_000_000).toStringAsFixed(1)}M';
    }
    if (value >= 1_000) {
      return '${(value / 1_000).round()}K';
    }
    return value.toStringAsFixed(0);
  }
}
