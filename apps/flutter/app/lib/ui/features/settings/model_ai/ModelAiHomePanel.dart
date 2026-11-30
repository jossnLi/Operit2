// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:operit2/core/bridge/ProxyCoreRuntimeBridge.dart';
import 'package:operit2/core/proxy/generated/CoreProxyClients.g.dart';
import 'package:operit2/core/proxy/generated/CoreProxyModels.g.dart' as core;
import 'package:operit2/ui/components/model_ai/ModelAiIcons.dart';
import 'package:operit2/ui/components/model_ai/ModelAiSurfaces.dart';
import 'package:operit2/ui/features/settings/model/ProviderLogo.dart';
import 'package:operit2/ui/features/settings/model_ai/ModelAiAccountsPage.dart';
import 'package:operit2/ui/features/settings/model_ai/ModelAiDiagnosticsPage.dart';
import 'package:operit2/ui/features/settings/model_ai/ModelAiFunctionMappingPage.dart';
import 'package:operit2/ui/features/settings/model_ai/ModelAiHomeData.dart';
import 'package:operit2/ui/features/settings/model_ai/ModelAiModelLibraryPage.dart';
import 'package:operit2/ui/features/settings/model_ai/ModelAiPreferencesPage.dart';
import 'package:operit2/ui/features/settings/model_ai/ModelAiProviderDetailPage.dart';
import 'package:operit2/ui/features/settings/model_ai/ModelAiProviderEditorPage.dart';

/// High-fidelity overview for the model and AI settings module.
class ModelAiHomePanel extends StatefulWidget {
  const ModelAiHomePanel({super.key, GeneratedCoreProxyClients? clients})
    : clients =
          clients ?? const GeneratedCoreProxyClients(ProxyCoreRuntimeBridge());

  final GeneratedCoreProxyClients clients;

  @override
  State<ModelAiHomePanel> createState() => _ModelAiHomePanelState();
}

class _ModelAiHomePanelState extends State<ModelAiHomePanel> {
  Future<ModelAiHomeData>? _future;

  @override
  void initState() {
    super.initState();
    _future = loadModelAiHomeData(widget.clients);
  }

  void _reload() {
    setState(() {
      _future = loadModelAiHomeData(widget.clients);
    });
  }

  Future<void> _openModelLibrary(ModelAiHomeData data) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => ModelAiModelLibraryPage(
          models: data.summaries,
          clients: widget.clients,
          onCreateProvider: () => _createProvider(data),
        ),
      ),
    );
    if (mounted) {
      _reload();
    }
  }

  Future<void> _openFunctionMapping(ModelAiHomeData data) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => ModelAiFunctionMappingPage(
          clients: widget.clients,
          summaries: data.summaries,
          initialBindings: data.functionBindings,
        ),
      ),
    );
    if (mounted) {
      _reload();
    }
  }

  Future<void> _openPreferences(ModelAiHomeData data) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) =>
            ModelAiPreferencesPage(data: data, clients: widget.clients),
      ),
    );
    if (mounted) {
      _reload();
    }
  }

  Future<void> _openDiagnostics(ModelAiHomeData data) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) =>
            ModelAiDiagnosticsPage(data: data, clients: widget.clients),
      ),
    );
  }

  Future<void> _openAccounts(ModelAiHomeData data) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) =>
            ModelAiAccountsPage(data: data, clients: widget.clients),
      ),
    );
    if (mounted) {
      _reload();
    }
  }

  Future<void> _openProvider(core.ProviderProfile provider) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => ModelAiProviderDetailPage(
          providerId: provider.id,
          clients: widget.clients,
        ),
      ),
    );
    if (mounted) {
      _reload();
    }
  }

  Future<void> _createProvider(ModelAiHomeData data) async {
    final catalog = await widget.clients.preferencesModelConfigManager
        .getProviderCatalogEntries();
    if (!mounted) {
      return;
    }
    final result = await ModelAiProviderEditorPage.show(
      context: context,
      catalogEntries: catalog,
      occupiedProviderNames: <String>{
        for (final provider in data.providers) provider.name,
      },
      clients: widget.clients,
    );
    if (result == null || !mounted) {
      return;
    }
    try {
      final providerId = await widget.clients.preferencesModelConfigManager
          .createProvider(
            name: result.name,
            providerTypeId: result.providerTypeId,
            endpoint: result.endpoint,
          );
      final provider = await widget.clients.preferencesModelConfigManager
          .getProviderProfile(providerId: providerId);
      await widget.clients.preferencesModelConfigManager.updateProviderProfile(
        provider: core.ProviderProfile(
          id: provider.id,
          name: result.name,
          providerTypeId: result.providerTypeId,
          providerType: core.ApiProviderType.fromJson(result.providerTypeId),
          endpoint: result.endpoint,
          apiKey: result.apiKey,
          useMultipleApiKeys: result.useMultipleApiKeys,
          apiKeyPool: result.apiKeyPool,
          currentKeyIndex: 0,
          keyRotationMode: provider.keyRotationMode,
          customHeaders: result.customHeaders,
          requestLimitPerMinute: result.requestLimitPerMinute,
          maxConcurrentRequests: provider.maxConcurrentRequests,
          models: provider.models,
        ),
      );
      _reload();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('添加供应商失败：$error')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ModelAiInkSurface(child: _buildPanel(context));
  }

  Widget _buildPanel(BuildContext context) {
    return FutureBuilder<ModelAiHomeData>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(28, 12, 28, 28),
            child: ModelAiInlineError(
              message: '无法读取模型配置：${snapshot.error}',
              onRetry: _reload,
            ),
          );
        }
        return _buildContent(context, snapshot.data!);
      },
    );
  }

  Widget _buildContent(BuildContext context, ModelAiHomeData data) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
      children: <Widget>[
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: ModelAiMetrics.maxContentWidth,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _CurrentModelCard(
                  data: data,
                  onChange: () => _openModelLibrary(data),
                ),
                _SectionLabel(title: '模型工具'),
                _Group(
                  children: <Widget>[
                    _GroupRow(
                      icon: ModelAiIcons.modelLibrary,
                      title: '模型库',
                      value: '${data.summaries.length} 个',
                      onTap: () => _openModelLibrary(data),
                    ),
                    _GroupRow(
                      icon: ModelAiIcons.preferences,
                      title: 'AI 参数',
                      onTap: () => _openPreferences(data),
                    ),
                    _GroupRow(
                      icon: ModelAiIcons.functionMapping,
                      title: '功能映射',
                      value: '${data.functionBindings.length} 项已绑定',
                      onTap: () => _openFunctionMapping(data),
                    ),
                    _GroupRow(
                      icon: ModelAiIcons.diagnostics,
                      title: '连接诊断',
                      onTap: () => _openDiagnostics(data),
                    ),
                  ],
                ),
                _SectionLabel(
                  title: '供应商',
                  action: _LabelAction(
                    label: '添加',
                    onTap: () => _createProvider(data),
                  ),
                ),
                _Group(children: _providerRows(context, data)),
                _SectionLabel(
                  title: '账号授权',
                  action: _LabelAction(
                    label: '管理',
                    onTap: () => _openAccounts(data),
                  ),
                ),
                _Group(children: <Widget>[_accountRow(context, data)]),
              ],
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _providerRows(BuildContext context, ModelAiHomeData data) {
    if (data.providers.isEmpty) {
      return <Widget>[
        _GroupRow(
          icon: ModelAiIcons.add,
          title: '添加第一个供应商',
          subtitle: '连接 OpenAI、Claude、Gemini 或兼容端点',
          onTap: () => _createProvider(data),
        ),
      ];
    }
    final chatProviderId = data.chatBinding.providerId;
    return <Widget>[
      for (final provider in data.providers)
        _ProviderRow(
          provider: provider,
          modelLine: _modelLine(data, provider.id),
          isDefault: provider.id == chatProviderId,
          onTap: () => _openProvider(provider),
        ),
    ];
  }

  /// Lists the provider's model ids the way a person scans them: three at most.
  String _modelLine(ModelAiHomeData data, String providerId) {
    final models = <String>[
      for (final summary in data.summaries)
        if (summary.providerId == providerId) summary.modelId,
    ];
    if (models.isEmpty) {
      return '暂无模型';
    }
    final shown = models.take(3).join(' · ');
    return models.length > 3 ? '$shown …' : shown;
  }

  Widget _accountRow(BuildContext context, ModelAiHomeData data) {
    final palette = ModelAiPalette.of(context);
    final total = data.authProviders.length;
    final connected = data.authProviders
        .where(
          (provider) =>
              data.accounts[provider.providerTypeId.toUpperCase()]?.signedIn ==
              true,
        )
        .length;
    final logos = data.authProviders.take(3).toList(growable: false);
    return SizedBox(
      height: 54,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _openAccounts(data),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: <Widget>[
              if (logos.isEmpty)
                Icon(
                  ModelAiIcons.account,
                  size: 18,
                  color: palette.text.withValues(alpha: 0.8),
                )
              else
                for (var index = 0; index < logos.length; index++) ...<Widget>[
                  if (index > 0) const SizedBox(width: 5),
                  ProviderLogo(
                    providerTypeId: logos[index].providerTypeId,
                    fallbackName: logos[index].displayName,
                    size: 21,
                    contentScale: 0.58,
                    preserveBrandColor: true,
                  ),
                ],
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Text(
                      '订阅账号',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.8,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.1,
                        color: palette.text,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      total == 0
                          ? '暂无可授权供应商'
                          : '$connected / $total 已连接 · 凭据只保存在本机',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.3,
                        color: palette.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                ModelAiIcons.chevron,
                size: 14,
                color: palette.textTertiary.withValues(alpha: 0.55),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Hero card for the conversation model.
///
/// The card follows the theme primary instead of hard-coding black: a light
/// theme gives the black entry card, a dark or tinted theme gives its own
/// primary surface with on-colour text.
class _CurrentModelCard extends StatelessWidget {
  const _CurrentModelCard({required this.data, required this.onChange});

  final ModelAiHomeData data;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final config = data.currentConfig;
    final summary = data.currentSummary;
    final modelName = config?.modelId ?? data.chatBinding.modelId;
    final providerName = config?.providerName ?? '未选择供应商';
    final providerTypeId = config?.apiProviderTypeId ?? '';
    final configured = modelName.isNotEmpty;
    final foreground = scheme.onPrimary;
    final capabilities = <String>[
      if (summary?.capabilities.directImage == true) '视觉',
      if (summary?.capabilities.toolCall == true) '工具调用',
      if (summary?.capabilities.directAudio == true) '语音',
    ];
    final contextLabel = _formatContext(summary?.context.maxContextLength);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color.alphaBlend(
              foreground.withValues(alpha: 0.07),
              scheme.primary,
            ),
            scheme.primary,
          ],
        ),
        border: Border.all(color: foreground.withValues(alpha: 0.08)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: scheme.primary.withValues(alpha: 0.16),
            blurRadius: 18,
            offset: const Offset(0, 10),
            spreadRadius: -10,
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            height: 44,
            child: Row(
              children: <Widget>[
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: foreground.withValues(alpha: 0.1),
                    border: Border.all(
                      color: foreground.withValues(alpha: 0.1),
                    ),
                  ),
                  alignment: Alignment.center,
                  child: ColorFiltered(
                    colorFilter: ColorFilter.mode(foreground, BlendMode.srcIn),
                    child: ProviderLogo(
                      providerTypeId: providerTypeId,
                      fallbackName: providerName,
                      size: 26,
                      showBackdrop: false,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        configured ? modelName : '尚未设置对话模型',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.4,
                          height: 1,
                          color: foreground,
                        ),
                      ),
                      Text(
                        configured ? providerName : '选择一个供应商和模型开始使用',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.1,
                          color: foreground.withValues(alpha: 0.62),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: onChange,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        color: foreground.withValues(alpha: 0.06),
                        border: Border.all(
                          color: foreground.withValues(alpha: 0.2),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.swap_vert_rounded,
                            size: 13,
                            color: foreground.withValues(alpha: 0.82),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            configured ? '更换' : '设置',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: foreground,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 13),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  capabilities.isEmpty ? '需要配置能力' : capabilities.join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    letterSpacing: 0.1,
                    color: foreground.withValues(alpha: 0.55),
                  ),
                ),
              ),
              if (contextLabel != null)
                Text(
                  '$contextLabel 上下文',
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 0.2,
                    color: foreground.withValues(alpha: 0.5),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Formats a context length the same way the chat surfaces do.
String? _formatContext(double? length) {
  if (length == null || length <= 0) {
    return null;
  }
  final k = length >= 10000 ? length / 1000.0 : length;
  if (k >= 950) {
    final millions = k / 1000.0;
    final millionsRounded = millions.round();
    if ((millions - millionsRounded).abs() < 0.08) {
      return '${millionsRounded}M';
    }
    return '${millions.toStringAsFixed(1)}M';
  }
  return '${k.round()}K';
}

/// Small grey label above a group, with an optional trailing text action.
class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.title, this.action});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 22, 6, 7),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.4,
                color: palette.textTertiary,
              ),
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}

class _LabelAction extends StatelessWidget {
  const _LabelAction({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: palette.text,
          ),
        ),
      ),
    );
  }
}

/// Rounded group container that replaces the old card-per-section stacks.
class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    final rows = <Widget>[];
    for (var index = 0; index < children.length; index++) {
      if (index > 0) {
        rows.add(
          Divider(
            height: 1,
            thickness: 1,
            indent: 14,
            endIndent: 14,
            color: palette.border.withValues(alpha: 0.32),
          ),
        );
      }
      rows.add(children[index]);
    }
    return Container(
      decoration: BoxDecoration(
        color: palette.group,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border.withValues(alpha: 0.28)),
      ),
      child: Column(children: rows),
    );
  }
}

/// Hairline row with a bare 18px glyph and an optional trailing value.
class _GroupRow extends StatelessWidget {
  const _GroupRow({
    required this.icon,
    required this.title,
    this.value,
    this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? value;
  final String? subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 46),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Row(
            children: <Widget>[
              Icon(icon, size: 18, color: palette.text.withValues(alpha: 0.8)),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.8,
                        fontWeight: FontWeight.w500,
                        letterSpacing: -0.1,
                        color: palette.text,
                      ),
                    ),
                    if (subtitle != null) ...<Widget>[
                      const SizedBox(height: 3),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.3,
                          color: palette.textTertiary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (value != null) ...<Widget>[
                const SizedBox(width: 10),
                Text(
                  value!,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: palette.textTertiary,
                  ),
                ),
              ],
              const SizedBox(width: 6),
              Icon(
                ModelAiIcons.chevron,
                size: 14,
                color: palette.textTertiary.withValues(alpha: 0.55),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Provider row: official mark, name plus default badge, model list underneath.
class _ProviderRow extends StatelessWidget {
  const _ProviderRow({
    required this.provider,
    required this.modelLine,
    required this.isDefault,
    required this.onTap,
  });

  final core.ProviderProfile provider;
  final String modelLine;
  final bool isDefault;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 54),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Row(
            children: <Widget>[
              ProviderLogo(
                providerTypeId: provider.providerTypeId,
                fallbackName: provider.name,
                size: 29,
                preserveBrandColor: true,
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            provider.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.8,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.1,
                              color: palette.text,
                            ),
                          ),
                        ),
                        if (isDefault) ...<Widget>[
                          const SizedBox(width: 7),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(
                                color: palette.border.withValues(alpha: 0.6),
                              ),
                            ),
                            child: Text(
                              '默认',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w500,
                                letterSpacing: 0.2,
                                color: palette.textTertiary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      modelLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.3,
                        color: palette.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                ModelAiIcons.chevron,
                size: 14,
                color: palette.textTertiary.withValues(alpha: 0.55),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
