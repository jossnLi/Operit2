// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:operit2/core/proxy/generated/CoreProxyClients.g.dart';
import 'package:operit2/core/proxy/generated/CoreProxyModels.g.dart' as core;
import 'package:operit2/ui/common/icons/operit_icons.dart';
import 'package:operit2/ui/components/model_ai/ModelAiSheetChrome.dart';
import 'package:operit2/ui/components/model_ai/ModelAiSurfaces.dart';
import 'package:operit2/ui/features/settings/model/ProviderBalanceService.dart';
import 'package:operit2/ui/features/settings/model/ProviderLogo.dart';
import 'package:operit2/ui/features/settings/model_ai/ModelAiHomeData.dart';
import 'package:operit2/ui/features/settings/model_ai/ModelAiModelParamsSheet.dart';
import 'package:operit2/ui/features/settings/model_ai/ModelAiProviderDeleteFlow.dart';
import 'package:operit2/ui/features/settings/model_ai/ModelAiProviderEditorPage.dart';
import 'package:operit2/ui/features/settings/model_ai/ModelAiProviderModelsPage.dart';

/// Edit Provider screen matching the redesigned layout (`编辑供应商`).
class ModelAiProviderDetailPage extends StatefulWidget {
  const ModelAiProviderDetailPage({
    super.key,
    required this.providerId,
    required this.clients,
    this.focusAccountTypeId,
  });

  final String providerId;
  final GeneratedCoreProxyClients clients;
  final String? focusAccountTypeId;

  @override
  State<ModelAiProviderDetailPage> createState() =>
      _ModelAiProviderDetailPageState();
}

class _ModelAiProviderDetailPageState extends State<ModelAiProviderDetailPage> {
  Future<ModelAiHomeData>? _future;
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _endpointController = TextEditingController();
  String? _seededProviderKey;

  bool _saving = false;
  bool _testing = false;
  int? _latencyMs;
  String? _testError;
  bool _deleting = false;
  bool _loadingBalance = false;
  bool _balanceRequested = false;
  ProviderBalanceInfo? _balanceInfo;
  final Set<String> _togglingModels = <String>{};

  @override
  void initState() {
    super.initState();
    _future = loadModelAiHomeData(widget.clients);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _endpointController.dispose();
    super.dispose();
  }

  void _reload({bool resetControllers = true}) {
    setState(() {
      if (resetControllers) {
        _seededProviderKey = null;
      }
      _future = loadModelAiHomeData(widget.clients);
    });
  }

  core.ProviderProfile? _findProvider(ModelAiHomeData data) {
    for (final item in data.providers) {
      if (item.id == widget.providerId) {
        return item;
      }
    }
    return null;
  }

  void _seedControllersIfNeeded(core.ProviderProfile provider) {
    final key = '${provider.id}:${provider.name}:${provider.endpoint}';
    if (_seededProviderKey == key) {
      return;
    }
    _seededProviderKey = key;
    _nameController.text = provider.name;
    _endpointController.text = provider.endpoint;
  }

  Future<void> _saveInlineChanges(core.ProviderProfile provider) async {
    if (_saving) {
      return;
    }
    final nextName = _nameController.text.trim();
    final nextEndpoint = _endpointController.text.trim();
    if (nextName.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('显示名称不能为空')));
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.clients.preferencesModelConfigManager.updateProviderProfile(
        provider: core.ProviderProfile(
          id: provider.id,
          name: nextName,
          providerTypeId: provider.providerTypeId,
          providerType: provider.providerType,
          endpoint: nextEndpoint,
          apiKey: provider.apiKey,
          useMultipleApiKeys: provider.useMultipleApiKeys,
          apiKeyPool: provider.apiKeyPool,
          currentKeyIndex: provider.currentKeyIndex,
          keyRotationMode: provider.keyRotationMode,
          customHeaders: provider.customHeaders,
          requestLimitPerMinute: provider.requestLimitPerMinute,
          maxConcurrentRequests: provider.maxConcurrentRequests,
          models: provider.models,
        ),
      );
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('已保存供应商配置')));
        _reload();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('保存失败：$error')));
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _testSpeed(
    ModelAiHomeData data,
    core.ProviderProfile provider,
  ) async {
    if (_testing) {
      return;
    }
    final models = data.summaries
        .where((m) => m.providerId == provider.id)
        .toList(growable: false);
    if (models.isEmpty) {
      setState(() {
        _latencyMs = null;
        _testError = '暂无已启用模型，请先同步或添加模型';
      });
      return;
    }
    setState(() {
      _testing = true;
      _testError = null;
    });
    final watch = Stopwatch()..start();
    try {
      final report = await widget.clients.application.testModelConnection(
        providerId: provider.id,
        modelId: models.first.modelId,
      );
      watch.stop();
      final ok = report.items.any((i) => i.success);
      if (mounted) {
        setState(() {
          if (ok) {
            _latencyMs = watch.elapsedMilliseconds;
            _testError = null;
          } else {
            _latencyMs = null;
            _testError =
                report.items
                    .where((i) => !i.success && (i.error?.isNotEmpty ?? false))
                    .map((i) => i.error!)
                    .firstOrNull ??
                '连通性测试未通过';
          }
        });
      }
    } catch (error) {
      watch.stop();
      if (mounted) {
        setState(() {
          _latencyMs = null;
          _testError = '$error';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _testing = false);
      }
    }
  }

  Future<void> _openCredentialsEditor(
    ModelAiHomeData data,
    core.ProviderProfile provider,
  ) async {
    final catalog = await widget.clients.preferencesModelConfigManager
        .getProviderCatalogEntries();
    if (!mounted) {
      return;
    }
    final occupied = data.providers
        .where((p) => p.id != provider.id)
        .map((p) => p.name.trim())
        .toSet();
    final result = await ModelAiProviderEditorPage.show(
      context: context,
      catalogEntries: catalog,
      occupiedProviderNames: occupied,
      clients: widget.clients,
      provider: provider,
    );
    if (result == null || !mounted) {
      return;
    }
    try {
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
          maxConcurrentRequests: result.maxConcurrentRequests,
          models: provider.models,
        ),
      );
      await ProviderCustomIconStore.instance.setCustomIconRef(
        provider.id,
        result.customIconRef,
        runtimeStorage: widget.clients.repositoryRuntimeStorageRepository,
      );
      if (mounted) {
        _reload();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('更新凭据失败：$error')));
      }
    }
  }

  Future<void> _openSyncModels(core.ProviderProfile provider) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => ModelAiProviderModelsPage(
          providerId: provider.id,
          providerName: provider.name,
          clients: widget.clients,
        ),
      ),
    );
    if (mounted) {
      _reload();
    }
  }

  Future<void> _addCustomModel(core.ProviderProfile provider) async {
    final controller = TextEditingController();
    final palette = ModelAiPalette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = dark ? palette.group : const Color(0xFFF9FAFB);
    final borderColor = dark ? palette.border : const Color(0xFFECEEF2);
    final accentColor = dark ? palette.accent : const Color(0xFF34507B);
    final modelId = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) => ModelAiSheetShell(
        title: '手动添加模型',
        leading: ProviderLogo(
          providerId: provider.id,
          providerTypeId: provider.providerTypeId,
          fallbackName: provider.name,
          size: 20,
          preserveBrandColor: true,
        ),
        footer: Row(
          children: <Widget>[
            Expanded(
              flex: 7,
              child: SizedBox(
                height: 44,
                child: TextButton(
                  style: TextButton.styleFrom(
                    backgroundColor: dark
                        ? palette.group
                        : const Color(0xFFEAECEF),
                    foregroundColor: palette.text,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  child: const Text(
                    '取消',
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 14,
              child: SizedBox(
                height: 44,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: accentColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  onPressed: () =>
                      Navigator.of(sheetContext).pop(controller.text.trim()),
                  child: const Text(
                    '添加到列表',
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '模型 ID',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: palette.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: controller,
                  autofocus: true,
                  decoration: InputDecoration(
                    hintText: '输入模型 ID，例如 claude-sonnet-4',
                    filled: true,
                    fillColor: dark ? palette.background : Colors.white,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(11),
                      borderSide: BorderSide(color: borderColor),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(11),
                      borderSide: BorderSide(color: borderColor),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(11),
                      borderSide: BorderSide(color: accentColor, width: 1.5),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    controller.dispose();
    if (modelId == null || modelId.isEmpty || !mounted) {
      return;
    }
    try {
      await widget.clients.preferencesModelConfigManager.createProviderModel(
        providerId: provider.id,
        modelId: modelId,
      );
      if (mounted) {
        _reload();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('添加模型失败：$error')));
      }
    }
  }

  Future<void> _toggleModelEnabled(
    ModelAiHomeData data,
    core.ProviderProfile provider,
    core.ProviderModelSummary model,
    bool enabled,
  ) async {
    if (enabled || _togglingModels.contains(model.modelId)) {
      return;
    }
    final usingFunctions = <core.FunctionType>[];
    for (final entry in data.functionBindings.entries) {
      final b = entry.value;
      if (b.providerId == provider.id && b.modelId == model.modelId) {
        usingFunctions.add(entry.key);
      }
    }
    if (usingFunctions.isNotEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('该模型正被场景默认配置使用，请先切换后再关闭')));
      return;
    }
    setState(() => _togglingModels.add(model.modelId));
    try {
      await widget.clients.preferencesModelConfigManager.deleteModel(
        providerId: provider.id,
        modelId: model.modelId,
      );
      if (mounted) {
        _reload();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('移除模型失败：$error')));
      }
    } finally {
      if (mounted) {
        setState(() => _togglingModels.remove(model.modelId));
      }
    }
  }

  bool _supportsBalance(core.ProviderProfile provider) {
    return ProviderBalanceService.supportsBalanceOrUsage(provider);
  }

  Future<void> _fetchBalance(core.ProviderProfile provider) async {
    if (_loadingBalance) return;
    setState(() => _loadingBalance = true);
    try {
      final info = await ProviderBalanceService.instance
          .fetchProviderBalanceOrUsage(widget.clients, provider);
      if (mounted) {
        setState(() => _balanceInfo = info);
      }
    } finally {
      if (mounted) {
        setState(() => _loadingBalance = false);
      }
    }
  }

  Future<void> _deleteProvider(
    ModelAiHomeData data,
    core.ProviderProfile provider,
  ) async {
    if (_deleting) {
      return;
    }
    final blockedFunctions = <core.FunctionType>[];
    for (final entry in data.functionBindings.entries) {
      if (entry.value.providerId == provider.id && !entry.value.followsChat) {
        blockedFunctions.add(entry.key);
      }
    }
    if (blockedFunctions.isNotEmpty) {
      final canDetach = !blockedFunctions.contains(core.FunctionType.chat);
      final proceed = await ModelAiDeleteProviderDialog.showBlocked(
        context: context,
        functionTypes: blockedFunctions,
        canDetach: canDetach,
      );
      if (proceed != true || !canDetach || !mounted) {
        return;
      }
      for (final fn in blockedFunctions) {
        await widget.clients.preferencesFunctionalConfigManager
            .setFunctionFollowChat(functionType: fn);
      }
    }

    if (!mounted) {
      return;
    }
    final confirm = await ModelAiDeleteProviderDialog.showConfirm(
      context: context,
      providerName: provider.name,
      modelCount: data.modelCountFor(provider.id),
    );
    if (confirm != true || !mounted) {
      return;
    }
    setState(() => _deleting = true);
    try {
      await widget.clients.preferencesModelConfigManager.deleteProvider(
        providerId: provider.id,
      );
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (error) {
      if (mounted) {
        setState(() => _deleting = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('删除供应商失败：$error')));
      }
    }
  }

  String _credentialSummary(
    ModelAiHomeData data,
    core.ProviderProfile provider,
  ) {
    if (provider.useMultipleApiKeys) {
      return '${provider.apiKeyPool.length} 个可用 (轮询)';
    }
    if (provider.apiKey.trim().isNotEmpty) {
      return '已配置 API Key';
    }
    final account = accountFor(
      data.accounts,
      provider.providerTypeId,
      provider.id,
    );
    if (account != null && account.signedIn) {
      return account.needsReauthentication ? '授权已过期' : 'OAuth 已连接';
    }
    return '未配置';
  }

  String _modelMeta(core.ProviderModelSummary model) {
    final tokens = model.context.maxContextLength;
    final ctx = tokens >= 1000000
        ? '${(tokens / 1000000).toStringAsFixed(tokens % 1000000 == 0 ? 0 : 1)}M 上下文'
        : '${(tokens / 1000).round()}K 上下文';
    final tags = <String>[
      ctx,
      if (model.capabilities.directImage) '视觉',
      if (model.thinking.supported) '推理',
      if (model.capabilities.toolCall) '工具',
    ];
    return tags.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = dark
        ? palette.group
        : Theme.of(context).colorScheme.surfaceContainerLow;

    return ModelAiInkSurface(
      child: FutureBuilder<ModelAiHomeData>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return Scaffold(
              backgroundColor: palette.background,
              appBar: AppBar(backgroundColor: palette.background, elevation: 0),
              body: const Center(child: CircularProgressIndicator()),
            );
          }
          if (snapshot.hasError) {
            return Scaffold(
              backgroundColor: palette.background,
              appBar: AppBar(backgroundColor: palette.background, elevation: 0),
              body: Padding(
                padding: const EdgeInsets.all(20),
                child: ModelAiInlineError(
                  message: '无法读取供应商详情：${snapshot.error}',
                  onRetry: _reload,
                ),
              ),
            );
          }

          final data = snapshot.data!;
          final provider = _findProvider(data);
          if (provider == null) {
            return Scaffold(
              backgroundColor: palette.background,
              appBar: AppBar(backgroundColor: palette.background, elevation: 0),
              body: const Center(child: Text('供应商不存在或已被删除')),
            );
          }
          _seedControllersIfNeeded(provider);

          final models = data.summaries
              .where((m) => m.providerId == provider.id)
              .toList(growable: false);

          return Scaffold(
            backgroundColor: palette.background,
            appBar: AppBar(
              backgroundColor: palette.background,
              elevation: 0,
              scrolledUnderElevation: 0,
              titleSpacing: 0,
              title: Row(
                children: <Widget>[
                  GestureDetector(
                    onTap: () async {
                      final chosen = await showProviderIconPickerSheet(
                        context: context,
                        currentRef: ProviderCustomIconStore.instance.iconFor(
                          provider.id,
                        ),
                        runtimeStorage:
                            widget.clients.repositoryRuntimeStorageRepository,
                      );
                      if (chosen == null || !mounted) return;
                      await ProviderCustomIconStore.instance.setCustomIconRef(
                        provider.id,
                        chosen.isEmpty ? null : chosen,
                        runtimeStorage:
                            widget.clients.repositoryRuntimeStorageRepository,
                      );
                      _reload();
                    },
                    child: ProviderLogo(
                      providerId: provider.id,
                      providerTypeId: provider.providerTypeId,
                      fallbackName: provider.name,
                      size: 26,
                      preserveBrandColor: true,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      provider.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: palette.text,
                      ),
                    ),
                  ),
                ],
              ),
              actions: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(right: 14),
                  child: FilledButton(
                    onPressed: _saving
                        ? null
                        : () => _saveInlineChanges(provider),
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      minimumSize: const Size(0, 32),
                      shape: const StadiumBorder(),
                    ),
                    child: _saving
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            '保存',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ),
              ],
            ),
            body: SafeArea(
              top: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                    children: <Widget>[
                      _HealthBanner(
                        testing: _testing,
                        latencyMs: _latencyMs,
                        error: _testError,
                        onTest: () => _testSpeed(data, provider),
                      ),
                      if (_supportsBalance(provider)) ...<Widget>[
                        Builder(
                          builder: (context) {
                            if (!_balanceRequested) {
                              _balanceRequested = true;
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (mounted) _fetchBalance(provider);
                              });
                            }
                            return Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: _BalanceOverviewCard(
                                loading: _loadingBalance,
                                info: _balanceInfo,
                                onRefresh: () => _fetchBalance(provider),
                              ),
                            );
                          },
                        ),
                      ],
                      const SizedBox(height: 16),
                      Text(
                        '连接与凭据',
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: palette.textSecondary,
                            ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: palette.border.withValues(alpha: 0.75),
                          ),
                        ),
                        child: Column(
                          children: <Widget>[
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                14,
                                10,
                                14,
                                10,
                              ),
                              child: Row(
                                children: <Widget>[
                                  Text(
                                    '显示名称',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(color: palette.text),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: TextField(
                                      controller: _nameController,
                                      textAlign: TextAlign.right,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(
                                            color: palette.textSecondary,
                                          ),
                                      decoration: const InputDecoration(
                                        isDense: true,
                                        border: InputBorder.none,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Divider(
                              height: 1,
                              indent: 14,
                              endIndent: 14,
                              color: palette.border.withValues(alpha: 0.5),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                14,
                                10,
                                14,
                                10,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    'API 端点',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(color: palette.text),
                                  ),
                                  const SizedBox(height: 4),
                                  TextField(
                                    controller: _endpointController,
                                    keyboardType: TextInputType.url,
                                    style: TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 12.5,
                                      color: palette.textSecondary,
                                    ),
                                    decoration: const InputDecoration(
                                      isDense: true,
                                      border: InputBorder.none,
                                      hintText: 'https://api.example.com/v1',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Divider(
                              height: 1,
                              indent: 14,
                              endIndent: 14,
                              color: palette.border.withValues(alpha: 0.5),
                            ),
                            InkWell(
                              onTap: () =>
                                  _openCredentialsEditor(data, provider),
                              borderRadius: const BorderRadius.vertical(
                                bottom: Radius.circular(16),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  14,
                                  13,
                                  12,
                                  13,
                                ),
                                child: Row(
                                  children: <Widget>[
                                    Text(
                                      'API Key 池',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(color: palette.text),
                                    ),
                                    const Spacer(),
                                    Text(
                                      _credentialSummary(data, provider),
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: palette.textSecondary,
                                          ),
                                    ),
                                    const SizedBox(width: 4),
                                    Icon(
                                      Icons.chevron_right_rounded,
                                      size: 18,
                                      color: palette.textTertiary,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Text(
                            '模型列表 (${models.length})',
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: palette.textSecondary,
                                ),
                          ),
                          Row(
                            children: <Widget>[
                              GestureDetector(
                                onTap: () => _openSyncModels(provider),
                                child: Text(
                                  '同步模型',
                                  style: Theme.of(context).textTheme.labelMedium
                                      ?.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: palette.accent,
                                      ),
                                ),
                              ),
                              Text(
                                ' · ',
                                style: Theme.of(context).textTheme.labelMedium
                                    ?.copyWith(color: palette.accent),
                              ),
                              GestureDetector(
                                onTap: () => _addCustomModel(provider),
                                child: Text(
                                  '+ 自定义',
                                  style: Theme.of(context).textTheme.labelMedium
                                      ?.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: palette.accent,
                                      ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Container(
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: palette.border.withValues(alpha: 0.75),
                          ),
                        ),
                        child: models.isEmpty
                            ? Padding(
                                padding: const EdgeInsets.all(20),
                                child: Column(
                                  children: <Widget>[
                                    Text(
                                      '暂无已启用模型',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                            color: palette.text,
                                          ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '点击上方「同步模型」从端点拉取，或手动添加自定义模型。',
                                      textAlign: TextAlign.center,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: palette.textTertiary,
                                          ),
                                    ),
                                  ],
                                ),
                              )
                            : Column(
                                children: <Widget>[
                                  for (
                                    var i = 0;
                                    i < models.length;
                                    i++
                                  ) ...<Widget>[
                                    if (i > 0)
                                      Divider(
                                        height: 1,
                                        indent: 14,
                                        endIndent: 14,
                                        color: palette.border.withValues(
                                          alpha: 0.45,
                                        ),
                                      ),
                                    InkWell(
                                      onTap: () async {
                                        final changed =
                                            await showModelAiModelParamsSheet(
                                              context: context,
                                              clients: widget.clients,
                                              model: models[i],
                                              isChatModel:
                                                  models[i].providerId ==
                                                      data
                                                          .chatBinding
                                                          .providerId &&
                                                  models[i].modelId ==
                                                      data.chatBinding.modelId,
                                            );
                                        if (changed && mounted) {
                                          _reload(resetControllers: false);
                                        }
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                          14,
                                          11,
                                          10,
                                          11,
                                        ),
                                        child: Row(
                                          children: <Widget>[
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: <Widget>[
                                                  Text(
                                                    models[i].modelId,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .bodyMedium
                                                        ?.copyWith(
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color: palette.text,
                                                        ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    _modelMeta(models[i]),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .bodySmall
                                                        ?.copyWith(
                                                          color: palette
                                                              .textTertiary,
                                                        ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Switch.adaptive(
                                              value: true,
                                              activeTrackColor: palette.accent,
                                              onChanged:
                                                  _togglingModels.contains(
                                                    models[i].modelId,
                                                  )
                                                  ? null
                                                  : (val) =>
                                                        _toggleModelEnabled(
                                                          data,
                                                          provider,
                                                          models[i],
                                                          val,
                                                        ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                      ),
                      const SizedBox(height: 16),
                      InkWell(
                        onTap: _deleting
                            ? null
                            : () => _deleteProvider(data, provider),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          height: 48,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: palette.danger.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: _deleting
                              ? SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: palette.danger,
                                  ),
                                )
                              : Text(
                                  '删除此供应商',
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: palette.danger,
                                      ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _BalanceOverviewCard extends StatelessWidget {
  const _BalanceOverviewCard({
    required this.loading,
    required this.info,
    required this.onRefresh,
  });

  final bool loading;
  final ProviderBalanceInfo? info;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    final cardBg = Theme.of(context).colorScheme.surfaceContainerLow;
    final hasBalance =
        info != null &&
        info!.success &&
        (info!.balanceText?.isNotEmpty ?? false);
    final titlePrefix = info?.title ?? '账户余额';
    final windows = info?.windows ?? const <ProviderUsageWindow>[];
    final usageDetails = info?.usageDetails ?? const <ProviderUsageDetail>[];

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border.withValues(alpha: 0.75)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                OperitIcons.account_balance_wallet_outlined,
                size: 20,
                color: palette.textSecondary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            hasBalance && windows.isEmpty
                                ? '$titlePrefix ${info!.balanceText}'
                                : (loading ? '正在查询额度...' : titlePrefix),
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: palette.text,
                                ),
                          ),
                        ),
                        if (info?.planLabel?.isNotEmpty ?? false) ...<Widget>[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: palette.accent.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              info!.planLabel!,
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: palette.accent,
                                  ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      info == null
                          ? '点击右侧按钮获取实时额度'
                          : (info!.success
                                ? (info!.details ??
                                      info!.usageText ??
                                      '实时额度已更新')
                                : (info!.error ?? '查询失败')),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: loading ? null : onRefresh,
                child: Text(loading ? '刷新中...' : '刷新'),
              ),
            ],
          ),
          if (windows.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            for (var i = 0; i < windows.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(height: 8),
              _UsageWindowBar(window: windows[i]),
            ],
          ],
          if (usageDetails.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: <Widget>[
                for (final d in usageDetails)
                  Text(
                    '${d.label}: ${d.value}',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: palette.textSecondary,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _UsageWindowBar extends StatelessWidget {
  const _UsageWindowBar({required this.window});

  final ProviderUsageWindow window;

  String _formatReset(DateTime? dt) {
    if (dt == null) return '';
    final local = dt.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '重置 ${local.month}/${local.day} $hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    final pct = window.usedPercent.clamp(0, 100);
    final resetText = _formatReset(window.resetAt);
    final barColor = pct >= 90
        ? palette.danger
        : pct >= 70
        ? palette.warning
        : palette.accent;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                window.label,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: palette.text,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Text(
              resetText.isEmpty ? '已用 $pct%' : '已用 $pct% · $resetText',
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(color: palette.textSecondary),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: pct / 100.0,
            minHeight: 5,
            backgroundColor: palette.border.withValues(alpha: 0.45),
            valueColor: AlwaysStoppedAnimation<Color>(barColor),
          ),
        ),
      ],
    );
  }
}

class _HealthBanner extends StatelessWidget {
  const _HealthBanner({
    required this.testing,
    required this.latencyMs,
    required this.error,
    required this.onTest,
  });

  final bool testing;
  final int? latencyMs;
  final String? error;
  final VoidCallback onTest;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    final isOk = latencyMs != null && error == null;
    final isFail = error != null;
    final Color bgColor;
    final Color fgColor;
    final String text;
    if (testing) {
      bgColor = palette.inset;
      fgColor = palette.textSecondary;
      text = '正在测试端点连通性...';
    } else if (isOk) {
      bgColor = palette.success.withValues(alpha: 0.12);
      fgColor = palette.success;
      text = '● 连通性正常 · ${latencyMs}ms';
    } else if (isFail) {
      bgColor = palette.danger.withValues(alpha: 0.1);
      fgColor = palette.danger;
      text = '● $error';
    } else {
      bgColor = palette.inset;
      fgColor = palette.textSecondary;
      text = '● 点击右侧测试当前端点连通性';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: fgColor,
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: testing ? null : onTest,
            child: Text(
              testing ? '测速中' : (isOk || isFail ? '重新测速' : '测速'),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: isOk
                    ? palette.success
                    : (isFail ? palette.danger : palette.accent),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
