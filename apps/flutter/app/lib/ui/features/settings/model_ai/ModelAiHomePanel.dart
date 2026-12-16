// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:operit2/core/bridge/ProxyCoreRuntimeBridge.dart';
import 'package:operit2/core/proxy/generated/CoreProxyClients.g.dart';
import 'package:operit2/core/proxy/generated/CoreProxyModels.g.dart' as core;
import 'package:operit2/ui/common/icons/operit_icons.dart';
import 'package:operit2/ui/components/model_ai/ModelAiSheetChrome.dart';
import 'package:operit2/ui/components/model_ai/ModelAiSurfaces.dart';
import 'package:operit2/ui/features/settings/model/CodexLoginDialog.dart';
import 'package:operit2/ui/features/settings/model/ProviderBalanceService.dart';
import 'package:operit2/ui/features/settings/model/ProviderLogo.dart';
import 'package:operit2/ui/features/settings/model_ai/ModelAiGenerationSettingsPage.dart';
import 'package:operit2/ui/features/settings/model_ai/ModelAiHomeData.dart';
import 'package:operit2/ui/features/settings/model_ai/ModelAiModelParamsSheet.dart';
import 'package:operit2/ui/features/settings/model_ai/ModelAiProviderDetailPage.dart';
import 'package:operit2/ui/features/settings/model_ai/ModelAiProviderEditorPage.dart';
import 'package:operit2/ui/features/settings/model_ai/ModelAiProviderModelsPage.dart';
import 'package:operit2/ui/features/settings/model_ai/ProviderAccountTypes.dart';
import 'package:operit2/ui/features/settings/model_ai/ProviderAuthLoginDialog.dart';

enum _ModelCapabilityFilter { all, vision, reasoning, toolCall }

/// Two-tab hub for Models & Providers (`模型` / `供应商`).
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
  int _tabIndex = 0; // 0 = 模型, 1 = 供应商
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  _ModelCapabilityFilter _filter = _ModelCapabilityFilter.all;
  final Set<String> _collapsedProviders = <String>{};
  final Map<String, int?> _latencyMs = <String, int?>{};
  final Set<String> _testingProviders = <String>{};
  final Map<String, ProviderBalanceInfo> _balances =
      <String, ProviderBalanceInfo>{};
  final Set<String> _loadingBalances = <String>{};
  String? _settingChatKey;

  @override
  void initState() {
    super.initState();
    ProviderCustomIconStore.instance.ensureLoaded(
      runtimeStorage: widget.clients.repositoryRuntimeStorageRepository,
    );
    _future = loadModelAiHomeData(widget.clients);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _reload() {
    setState(() {
      _balances.clear();
      _future = loadModelAiHomeData(widget.clients);
    });
  }

  bool _supportsBalanceQuery(
    ModelAiHomeData data,
    core.ProviderProfile provider,
  ) {
    final codexSignedIn =
        provider.providerTypeId.trim().toUpperCase() == 'OPENAI_CODEX' &&
        _hasAccount(data, provider.providerTypeId, provider.id) &&
        !_accountIsExpired(data, provider.providerTypeId);
    return ProviderBalanceService.supportsBalanceOrUsage(
      provider,
      codexSignedIn: codexSignedIn,
    );
  }

  Future<void> _fetchBalance(core.ProviderProfile provider) async {
    if (_loadingBalances.contains(provider.id)) return;
    setState(() => _loadingBalances.add(provider.id));
    try {
      final info = await ProviderBalanceService.instance
          .fetchProviderBalanceOrUsage(widget.clients, provider);
      if (mounted) {
        setState(() => _balances[provider.id] = info);
      }
    } finally {
      if (mounted) {
        setState(() => _loadingBalances.remove(provider.id));
      }
    }
  }

  void _scheduleMissingBalances(ModelAiHomeData data) {
    for (final provider in data.providers) {
      if (_supportsBalanceQuery(data, provider) &&
          !_balances.containsKey(provider.id) &&
          !_loadingBalances.contains(provider.id)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _fetchBalance(provider);
        });
      }
    }
  }

  Future<void> _openContextBudget(ModelAiHomeData data) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => ModelAiGenerationSettingsPage(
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

  Future<void> _openProvider(
    core.ProviderProfile provider, {
    String? focusAccountTypeId,
  }) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => ModelAiProviderDetailPage(
          providerId: provider.id,
          clients: widget.clients,
          focusAccountTypeId: focusAccountTypeId,
        ),
      ),
    );
    if (mounted) {
      _reload();
    }
  }

  Future<void> _syncProviderModels(core.ProviderProfile provider) async {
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

  Future<void> _createProvider(
    ModelAiHomeData data, {
    core.ProviderAuthProviderView? account,
    String? prefillProviderTypeId,
  }) async {
    final catalog = await widget.clients.preferencesModelConfigManager
        .getProviderCatalogEntries();
    if (!mounted) {
      return;
    }
    final targetTypeId = account != null
        ? catalogProviderTypeId(account.providerTypeId)
        : prefillProviderTypeId;
    core.ProviderCatalogEntry? entry;
    if (targetTypeId != null) {
      for (final item in catalog) {
        if (item.providerTypeId == targetTypeId) {
          entry = item;
          break;
        }
      }
    }
    final occupied = data.providers.map((p) => p.name.trim()).toSet();
    final result = await ModelAiProviderEditorPage.show(
      context: context,
      catalogEntries: catalog,
      occupiedProviderNames: occupied,
      clients: widget.clients,
      prefillProviderTypeId: targetTypeId,
      prefillEndpoint: entry?.defaultEndpoint,
      prefillName: account?.displayName ?? entry?.displayName,
    );
    if (result == null || !mounted) {
      return;
    }
    String? createdProviderId;
    try {
      final providerId = await widget.clients.preferencesModelConfigManager
          .createProvider(
            name: result.name,
            providerTypeId: result.providerTypeId,
            endpoint: result.endpoint,
          );
      createdProviderId = providerId;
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
      if (result.customIconRef != null && result.customIconRef!.isNotEmpty) {
        await ProviderCustomIconStore.instance.setCustomIconRef(
          provider.id,
          result.customIconRef,
          runtimeStorage: widget.clients.repositoryRuntimeStorageRepository,
        );
      }
      createdProviderId = null;
      _reload();
    } catch (error) {
      final rollbackTarget = createdProviderId;
      var rolledBack = true;
      if (rollbackTarget != null) {
        try {
          await widget.clients.preferencesModelConfigManager.deleteProvider(
            providerId: rollbackTarget,
          );
        } catch (_) {
          rolledBack = false;
        }
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              rolledBack
                  ? '添加供应商失败：$error'
                  : '添加供应商失败：$error（「${result.name}」已留下，可在列表里删除）',
            ),
          ),
        );
      }
    }
  }

  Future<void> _setAsChatModel(core.ProviderModelSummary model) async {
    final key = '${model.providerId}:${model.modelId}';
    setState(() => _settingChatKey = key);
    try {
      await widget.clients.preferencesFunctionalConfigManager
          .setModelForFunction(
            functionType: core.FunctionType.chat,
            providerId: model.providerId,
            modelId: model.modelId,
          );
      if (mounted) {
        _reload();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('设置主对话模型失败：$error')));
      }
    } finally {
      if (mounted) {
        setState(() => _settingChatKey = null);
      }
    }
  }

  Future<void> _openModelParams(
    ModelAiHomeData data,
    core.ProviderModelSummary model,
  ) async {
    final isChat =
        model.providerId == data.chatBinding.providerId &&
        model.modelId == data.chatBinding.modelId;
    final changed = await showModelAiModelParamsSheet(
      context: context,
      clients: widget.clients,
      model: model,
      isChatModel: isChat,
    );
    if (changed && mounted) {
      _reload();
    }
  }

  Future<void> _pickSceneModel(
    ModelAiHomeData data,
    core.FunctionType type,
    String title,
  ) async {
    final current = data.functionBindings[type];
    final choice = await showModalBottomSheet<_SceneSelection>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) => _SceneModelPickerSheet(
        data: data,
        type: type,
        title: title,
        current: current,
      ),
    );
    if (choice == null || !mounted) {
      return;
    }
    try {
      if (choice.followChat) {
        await widget.clients.preferencesFunctionalConfigManager
            .setFunctionFollowChat(functionType: type);
      } else if (choice.model != null) {
        await widget.clients.preferencesFunctionalConfigManager
            .setModelForFunction(
              functionType: type,
              providerId: choice.model!.providerId,
              modelId: choice.model!.modelId,
            );
      }
      if (mounted) {
        _reload();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('更新场景默认模型失败：$error')));
      }
    }
  }

  Future<void> _testProviderSpeed(
    ModelAiHomeData data,
    core.ProviderProfile provider,
  ) async {
    if (_testingProviders.contains(provider.id)) {
      return;
    }
    final models = data.summaries
        .where((m) => m.providerId == provider.id)
        .toList(growable: false);
    if (models.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${provider.name} 暂无已启用模型，请先同步模型')),
      );
      return;
    }
    setState(() => _testingProviders.add(provider.id));
    final watch = Stopwatch()..start();
    try {
      final report = await widget.clients.application.testModelConnection(
        providerId: provider.id,
        modelId: models.first.modelId,
      );
      watch.stop();
      final ok = report.items.any((item) => item.success);
      if (mounted) {
        setState(() {
          _latencyMs[provider.id] = ok ? watch.elapsedMilliseconds : -1;
        });
        if (!ok) {
          final msg = report.items
              .where((i) => !i.success && (i.error?.isNotEmpty ?? false))
              .map((i) => i.error!)
              .firstOrNull;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(msg ?? '${provider.name} 测速失败')),
          );
        }
      }
    } catch (error) {
      watch.stop();
      if (mounted) {
        setState(() => _latencyMs[provider.id] = -1);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('测速失败：$error')));
      }
    } finally {
      if (mounted) {
        setState(() => _testingProviders.remove(provider.id));
      }
    }
  }

  Future<void> _openAccountLogin(
    core.ProviderAuthProviderView provider, {
    String providerId = '',
    bool reauthenticate = false,
  }) async {
    final result = provider.providerTypeId == 'OPENAI_CODEX'
        ? await showCodexLoginDialog(
            context: context,
            clients: widget.clients,
            providerId: providerId,
          )
        : await showProviderAuthLoginDialog(
            context: context,
            clients: widget.clients,
            provider: provider,
            providerId: providerId,
          );
    if (result != null && mounted) {
      _reload();
    }
  }

  List<core.ProviderAuthProviderView> _pendingAccounts(ModelAiHomeData data) {
    return <core.ProviderAuthProviderView>[
      for (final authProvider in data.authProviders)
        if (_hasAccount(data, authProvider.providerTypeId) &&
            !data.providers.any(
              (provider) => sharesAccountFlow(
                provider.providerTypeId,
                authProvider.providerTypeId,
              ),
            ))
          authProvider,
    ];
  }

  bool _hasAccount(
    ModelAiHomeData data,
    String providerTypeId, [
    String providerId = '',
  ]) {
    final account = accountFor(data.accounts, providerTypeId, providerId);
    return account != null &&
        (account.signedIn || account.needsReauthentication);
  }

  bool _accountIsExpired(ModelAiHomeData data, String providerTypeId) {
    final account = accountFor(data.accounts, providerTypeId, '');
    return account != null && account.signedIn && account.needsReauthentication;
  }

  String _providerAuthBadge(
    ModelAiHomeData data,
    core.ProviderProfile provider,
  ) {
    if (provider.useMultipleApiKeys) {
      return 'API Key 池 · ${provider.apiKeyPool.length}';
    }
    if (provider.apiKey.trim().isNotEmpty) {
      return 'API Key';
    }
    final account = accountFor(
      data.accounts,
      provider.providerTypeId,
      provider.id,
    );
    if (account != null && account.signedIn) {
      return account.needsReauthentication ? '登录已过期' : 'OAuth 已连接';
    }
    return '未配置凭据';
  }

  String _providerHeaderBadge(
    ModelAiHomeData data,
    core.ProviderProfile provider,
    int count,
  ) {
    if (provider.useMultipleApiKeys) {
      return 'API Key · $count';
    }
    if (provider.apiKey.trim().isNotEmpty) {
      return 'API Key · $count';
    }
    final account = accountFor(
      data.accounts,
      provider.providerTypeId,
      provider.id,
    );
    if (account != null && account.signedIn) {
      return account.needsReauthentication
          ? '登录已过期 · $count'
          : '账号已连接 · $count';
    }
    return '$count 个模型';
  }

  List<core.ProviderModelSummary> _filteredModels(ModelAiHomeData data) {
    final q = _query.trim().toLowerCase();
    return data.summaries
        .where((m) {
          if (q.isNotEmpty) {
            final match =
                m.modelId.toLowerCase().contains(q) ||
                m.providerName.toLowerCase().contains(q);
            if (!match) {
              return false;
            }
          }
          return switch (_filter) {
            _ModelCapabilityFilter.all => true,
            _ModelCapabilityFilter.vision => m.capabilities.directImage,
            _ModelCapabilityFilter.reasoning => m.thinking.supported,
            _ModelCapabilityFilter.toolCall => m.capabilities.toolCall,
          };
        })
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    return ModelAiInkSurface(
      child: FutureBuilder<ModelAiHomeData>(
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
          return _buildBody(context, snapshot.data!);
        },
      ),
    );
  }

  Widget _buildBody(BuildContext context, ModelAiHomeData data) {
    final palette = ModelAiPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: ModelAiMetrics.maxContentWidth,
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: _SegmentedTabs(
                      selectedIndex: _tabIndex,
                      modelCount: data.summaries.length,
                      providerCount: data.providers.length,
                      onChanged: (idx) => setState(() => _tabIndex = idx),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Tooltip(
                    message: '添加供应商',
                    child: InkWell(
                      onTap: () => _createProvider(data),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: palette.inset,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.add_rounded,
                          size: 22,
                          color: palette.text,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: _tabIndex == 0
              ? _buildModelsTab(context, data)
              : _buildProvidersTab(context, data),
        ),
      ],
    );
  }

  Widget _buildModelsTab(BuildContext context, ModelAiHomeData data) {
    final palette = ModelAiPalette.of(context);
    final filtered = _filteredModels(data);
    final grouped = <String, List<core.ProviderModelSummary>>{};
    for (final m in filtered) {
      grouped
          .putIfAbsent(m.providerId, () => <core.ProviderModelSummary>[])
          .add(m);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: <Widget>[
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: ModelAiMetrics.maxContentWidth,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      '场景默认模型',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: palette.textSecondary,
                      ),
                    ),
                    GestureDetector(
                      onTap: () => _openContextBudget(data),
                      child: Text(
                        '上下文预算 ›',
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: palette.accent,
                            ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _SceneDefaultsGrid(
                  data: data,
                  onPick: (type, title) => _pickSceneModel(data, type, title),
                ),
                const SizedBox(height: 14),
                _SearchBar(
                  controller: _searchController,
                  onChanged: (v) => setState(() => _query = v),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: <Widget>[
                      _FilterChipButton(
                        label: '全部',
                        selected: _filter == _ModelCapabilityFilter.all,
                        onTap: () => setState(
                          () => _filter = _ModelCapabilityFilter.all,
                        ),
                      ),
                      const SizedBox(width: 8),
                      _FilterChipButton(
                        label: '视觉',
                        selected: _filter == _ModelCapabilityFilter.vision,
                        onTap: () => setState(
                          () => _filter = _ModelCapabilityFilter.vision,
                        ),
                      ),
                      const SizedBox(width: 8),
                      _FilterChipButton(
                        label: '推理',
                        selected: _filter == _ModelCapabilityFilter.reasoning,
                        onTap: () => setState(
                          () => _filter = _ModelCapabilityFilter.reasoning,
                        ),
                      ),
                      const SizedBox(width: 8),
                      _FilterChipButton(
                        label: '工具调用',
                        selected: _filter == _ModelCapabilityFilter.toolCall,
                        onTap: () => setState(
                          () => _filter = _ModelCapabilityFilter.toolCall,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                if (filtered.isEmpty)
                  _EmptyModelsCard(
                    hasAnyProviders: data.providers.isNotEmpty,
                    onAddProvider: () => _createProvider(data),
                    onSwitchProviders: () => setState(() => _tabIndex = 1),
                  )
                else
                  for (final provider in data.providers)
                    if (grouped.containsKey(provider.id)) ...<Widget>[
                      _ProviderModelsGroupCard(
                        provider: provider,
                        models: grouped[provider.id]!,
                        badgeText: _providerHeaderBadge(
                          data,
                          provider,
                          grouped[provider.id]!.length,
                        ),
                        collapsed: _collapsedProviders.contains(provider.id),
                        chatBinding: data.chatBinding,
                        settingChatKey: _settingChatKey,
                        onToggleCollapse: () => setState(() {
                          if (!_collapsedProviders.add(provider.id)) {
                            _collapsedProviders.remove(provider.id);
                          }
                        }),
                        onOpenParams: (m) => _openModelParams(data, m),
                        onSetChat: _setAsChatModel,
                      ),
                      const SizedBox(height: 12),
                    ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildProvidersTab(BuildContext context, ModelAiHomeData data) {
    final palette = ModelAiPalette.of(context);
    final pending = _pendingAccounts(data);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: <Widget>[
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: ModelAiMetrics.maxContentWidth,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (final provider in data.providers) ...<Widget>[
                  Builder(
                    builder: (context) {
                      _scheduleMissingBalances(data);
                      return _ProviderCard(
                        provider: provider,
                        modelCount: data.modelCountFor(provider.id),
                        authBadge: _providerAuthBadge(data, provider),
                        isOAuthConnected:
                            provider.apiKey.trim().isEmpty &&
                            !provider.useMultipleApiKeys &&
                            _hasAccount(
                              data,
                              provider.providerTypeId,
                              provider.id,
                            ) &&
                            !_accountIsExpired(data, provider.providerTypeId),
                        testing: _testingProviders.contains(provider.id),
                        latencyMs: _latencyMs[provider.id],
                        supportsBalance: _supportsBalanceQuery(data, provider),
                        loadingBalance: _loadingBalances.contains(provider.id),
                        balanceInfo: _balances[provider.id],
                        onRefreshBalance: () => _fetchBalance(provider),
                        onOpenDetail: () => _openProvider(provider),
                        onTestSpeed: () => _testProviderSpeed(data, provider),
                        onSyncModels: () => _syncProviderModels(provider),
                        onOpenCredentials: () => _openProvider(provider),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                ],
                if (pending.isNotEmpty) ...<Widget>[
                  Padding(
                    padding: const EdgeInsets.only(top: 4, bottom: 8),
                    child: Text(
                      '已登录待配置账号',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: palette.textSecondary,
                      ),
                    ),
                  ),
                  for (final authProvider in pending) ...<Widget>[
                    _PendingAccountBanner(
                      provider: authProvider,
                      expired: _accountIsExpired(
                        data,
                        authProvider.providerTypeId,
                      ),
                      onTap:
                          _accountIsExpired(data, authProvider.providerTypeId)
                          ? () => _openAccountLogin(
                              authProvider,
                              reauthenticate: true,
                            )
                          : () => _createProvider(data, account: authProvider),
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
                const SizedBox(height: 4),
                Text(
                  '快速添加供应商',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: palette.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _QuickAddChip(
                        label: '+ DeepSeek / Kimi',
                        onTap: () => _createProvider(
                          data,
                          prefillProviderTypeId: 'DEEPSEEK',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _QuickAddChip(
                        label: '+ OpenAI 兼容端点',
                        onTap: () => _createProvider(
                          data,
                          prefillProviderTypeId: 'OPENAI_GENERIC',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SceneSelection {
  const _SceneSelection({this.followChat = false, this.model});
  final bool followChat;
  final core.ProviderModelSummary? model;
}

class _SegmentedTabs extends StatelessWidget {
  const _SegmentedTabs({
    required this.selectedIndex,
    required this.modelCount,
    required this.providerCount,
    required this.onChanged,
  });

  final int selectedIndex;
  final int modelCount;
  final int providerCount;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: 40,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: palette.inset,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            child: _SegmentItem(
              label: '模型',
              count: modelCount,
              selected: selectedIndex == 0,
              dark: dark,
              onTap: () => onChanged(0),
            ),
          ),
          Expanded(
            child: _SegmentItem(
              label: '供应商',
              count: providerCount,
              selected: selectedIndex == 1,
              dark: dark,
              onTap: () => onChanged(1),
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentItem extends StatelessWidget {
  const _SegmentItem({
    required this.label,
    required this.count,
    required this.selected,
    required this.dark,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final bool dark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? (dark ? palette.group : Colors.white)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          boxShadow: selected && !dark
              ? <BoxShadow>[
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 3,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected ? palette.text : palette.textSecondary,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: palette.border.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '$count',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: palette.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SceneDefaultsGrid extends StatelessWidget {
  const _SceneDefaultsGrid({required this.data, required this.onPick});

  final ModelAiHomeData data;
  final void Function(core.FunctionType type, String title) onPick;

  @override
  Widget build(BuildContext context) {
    final items = <(core.FunctionType, String)>[
      (core.FunctionType.chat, '主对话'),
      (core.FunctionType.summary, '上下文摘要'),
      (core.FunctionType.titleGeneration, '标题命名'),
      (core.FunctionType.memory, '记忆整理'),
    ];
    return Column(
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: _SceneCard(
                data: data,
                type: items[0].$1,
                title: items[0].$2,
                highlight: true,
                onTap: () => onPick(items[0].$1, items[0].$2),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _SceneCard(
                data: data,
                type: items[1].$1,
                title: items[1].$2,
                highlight: false,
                onTap: () => onPick(items[1].$1, items[1].$2),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            Expanded(
              child: _SceneCard(
                data: data,
                type: items[2].$1,
                title: items[2].$2,
                highlight: false,
                onTap: () => onPick(items[2].$1, items[2].$2),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _SceneCard(
                data: data,
                type: items[3].$1,
                title: items[3].$2,
                highlight: false,
                onTap: () => onPick(items[3].$1, items[3].$2),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SceneCard extends StatelessWidget {
  const _SceneCard({
    required this.data,
    required this.type,
    required this.title,
    required this.highlight,
    required this.onTap,
  });

  final ModelAiHomeData data;
  final core.FunctionType type;
  final String title;
  final bool highlight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    final binding = data.functionBindings[type];
    final isFollow =
        type != core.FunctionType.chat &&
        (binding == null || binding.followsChat || binding.modelId.isEmpty);

    core.ProviderModelSummary? summary;
    if (!isFollow && binding != null) {
      for (final m in data.summaries) {
        if (m.providerId == binding.providerId &&
            m.modelId == binding.modelId) {
          summary = m;
          break;
        }
      }
    }

    final modelText = isFollow
        ? '跟随主对话'
        : (binding?.modelId.isNotEmpty == true ? binding!.modelId : '未配置');

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: highlight
              ? palette.accent.withValues(alpha: 0.06)
              : Theme.of(context).colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: highlight
                ? palette.accent.withValues(alpha: 0.45)
                : palette.border.withValues(alpha: 0.75),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  title,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: highlight ? palette.accent : palette.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 16,
                  color: palette.textTertiary,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: <Widget>[
                if (summary != null) ...<Widget>[
                  ProviderLogo(
                    providerId: summary.providerId,
                    providerTypeId: summary.providerTypeId,
                    fallbackName: summary.providerName,
                    size: 15,
                    preserveBrandColor: true,
                  ),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Text(
                    modelText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: isFollow ? FontWeight.w500 : FontWeight.w600,
                      color: isFollow ? palette.textSecondary : palette.text,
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

class _SearchBar extends StatelessWidget {
  const _SearchBar({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: palette.inset,
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Icon(Icons.search_rounded, size: 18, color: palette.textTertiary),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              style: Theme.of(context).textTheme.bodyMedium,
              decoration: InputDecoration(
                isDense: true,
                filled: false,
                contentPadding: EdgeInsets.zero,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                hintText: '搜索模型名称或供应商...',
                hintStyle: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: palette.textTertiary),
              ),
            ),
          ),
          if (controller.text.isNotEmpty)
            GestureDetector(
              onTap: () {
                controller.clear();
                onChanged('');
              },
              child: Icon(
                Icons.close_rounded,
                size: 16,
                color: palette.textTertiary,
              ),
            ),
        ],
      ),
    );
  }
}

class _FilterChipButton extends StatelessWidget {
  const _FilterChipButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? palette.text : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: selected ? palette.text : palette.border),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: selected ? palette.background : palette.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _ProviderModelsGroupCard extends StatelessWidget {
  const _ProviderModelsGroupCard({
    required this.provider,
    required this.models,
    required this.badgeText,
    required this.collapsed,
    required this.chatBinding,
    required this.settingChatKey,
    required this.onToggleCollapse,
    required this.onOpenParams,
    required this.onSetChat,
  });

  final core.ProviderProfile provider;
  final List<core.ProviderModelSummary> models;
  final String badgeText;
  final bool collapsed;
  final core.FunctionModelBinding chatBinding;
  final String? settingChatKey;
  final VoidCallback onToggleCollapse;
  final ValueChanged<core.ProviderModelSummary> onOpenParams;
  final ValueChanged<core.ProviderModelSummary> onSetChat;

  String _metaLine(core.ProviderModelSummary model) =>
      _formatModelMetaLine(model);

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border.withValues(alpha: 0.75)),
      ),
      child: Column(
        children: <Widget>[
          InkWell(
            onTap: onToggleCollapse,
            borderRadius: BorderRadius.vertical(
              top: const Radius.circular(16),
              bottom: Radius.circular(collapsed ? 16 : 0),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
              child: Row(
                children: <Widget>[
                  ProviderLogo(
                    providerId: provider.id,
                    providerTypeId: provider.providerTypeId,
                    fallbackName: provider.name,
                    size: 20,
                    preserveBrandColor: true,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      provider.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: palette.text,
                      ),
                    ),
                  ),
                  Text(
                    badgeText,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: palette.textTertiary,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    collapsed
                        ? Icons.keyboard_arrow_right_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 18,
                    color: palette.textTertiary,
                  ),
                ],
              ),
            ),
          ),
          if (!collapsed)
            for (var i = 0; i < models.length; i++) ...<Widget>[
              Divider(
                height: 1,
                indent: 14,
                endIndent: 14,
                color: palette.border.withValues(alpha: 0.45),
              ),
              _ModelRowItem(
                model: models[i],
                metaLine: _metaLine(models[i]),
                isChatModel:
                    models[i].providerId == chatBinding.providerId &&
                    models[i].modelId == chatBinding.modelId,
                settingChat:
                    settingChatKey ==
                    '${models[i].providerId}:${models[i].modelId}',
                onTapRow: () => onOpenParams(models[i]),
                onSetChat: () => onSetChat(models[i]),
              ),
            ],
        ],
      ),
    );
  }
}

class _ModelRowItem extends StatelessWidget {
  const _ModelRowItem({
    required this.model,
    required this.metaLine,
    required this.isChatModel,
    required this.settingChat,
    required this.onTapRow,
    required this.onSetChat,
  });

  final core.ProviderModelSummary model;
  final String metaLine;
  final bool isChatModel;
  final bool settingChat;
  final VoidCallback onTapRow;
  final VoidCallback onSetChat;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return InkWell(
      onTap: onTapRow,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          model.modelId,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: palette.text,
                              ),
                        ),
                      ),
                      if (isChatModel) ...<Widget>[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: palette.accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '主对话',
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
                  const SizedBox(height: 3),
                  Text(
                    metaLine,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: palette.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            if (isChatModel)
              GestureDetector(
                onTap: onTapRow,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: palette.accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '参数 ›',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: palette.accent,
                    ),
                  ),
                ),
              )
            else
              GestureDetector(
                onTap: settingChat ? null : onSetChat,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: palette.border),
                  ),
                  child: settingChat
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          '设为主对话',
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                fontWeight: FontWeight.w500,
                                color: palette.text,
                              ),
                        ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ProviderCard extends StatelessWidget {
  const _ProviderCard({
    required this.provider,
    required this.modelCount,
    required this.authBadge,
    required this.isOAuthConnected,
    required this.testing,
    required this.latencyMs,
    required this.supportsBalance,
    required this.loadingBalance,
    required this.balanceInfo,
    required this.onRefreshBalance,
    required this.onOpenDetail,
    required this.onTestSpeed,
    required this.onSyncModels,
    required this.onOpenCredentials,
  });

  final core.ProviderProfile provider;
  final int modelCount;
  final String authBadge;
  final bool isOAuthConnected;
  final bool testing;
  final int? latencyMs;
  final bool supportsBalance;
  final bool loadingBalance;
  final ProviderBalanceInfo? balanceInfo;
  final VoidCallback onRefreshBalance;
  final VoidCallback onOpenDetail;
  final VoidCallback onTestSpeed;
  final VoidCallback onSyncModels;
  final VoidCallback onOpenCredentials;

  String _hostOf(String endpoint) {
    final uri = Uri.tryParse(endpoint.trim());
    if (uri != null && uri.host.isNotEmpty) {
      return uri.host;
    }
    return endpoint.trim().isEmpty ? '未配置端点' : endpoint.trim();
  }

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border.withValues(alpha: 0.75)),
      ),
      child: Column(
        children: <Widget>[
          InkWell(
            onTap: onOpenDetail,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
              child: Row(
                children: <Widget>[
                  ProviderLogo(
                    providerId: provider.id,
                    providerTypeId: provider.providerTypeId,
                    fallbackName: provider.name,
                    size: 32,
                    preserveBrandColor: true,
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
                                provider.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleSmall
                                    ?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: palette.text,
                                    ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: isOAuthConnected
                                    ? palette.success.withValues(alpha: 0.14)
                                    : palette.inset,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                isOAuthConnected ? '● $authBadge' : authBadge,
                                style: Theme.of(context).textTheme.labelSmall
                                    ?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: isOAuthConnected
                                          ? palette.success
                                          : palette.textSecondary,
                                    ),
                              ),
                            ),
                            if (supportsBalance) ...<Widget>[
                              const SizedBox(width: 6),
                              GestureDetector(
                                onTap: loadingBalance ? null : onRefreshBalance,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: balanceInfo?.success == true
                                        ? palette.accent.withValues(alpha: 0.12)
                                        : palette.inset,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    _balanceChipLabel(
                                      provider: provider,
                                      loading: loadingBalance,
                                      info: balanceInfo,
                                    ),
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          fontWeight: FontWeight.w600,
                                          color: balanceInfo?.success == true
                                              ? palette.accent
                                              : palette.textSecondary,
                                        ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${_hostOf(provider.endpoint)} · $modelCount 个模型',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: palette.textTertiary),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: palette.textTertiary,
                  ),
                ],
              ),
            ),
          ),
          Divider(height: 1, color: palette.border.withValues(alpha: 0.55)),
          IntrinsicHeight(
            child: Row(
              children: <Widget>[
                Expanded(
                  child: _CardFooterAction(
                    icon: Icons.show_chart_rounded,
                    label: testing
                        ? '测速中...'
                        : (latencyMs == null
                              ? '测速'
                              : (latencyMs! < 0 ? '连接异常' : '${latencyMs}ms')),
                    color: latencyMs != null && latencyMs! >= 0
                        ? palette.success
                        : (latencyMs == -1
                              ? palette.danger
                              : palette.textSecondary),
                    onTap: onTestSpeed,
                  ),
                ),
                VerticalDivider(
                  width: 1,
                  color: palette.border.withValues(alpha: 0.55),
                ),
                Expanded(
                  child: _CardFooterAction(
                    icon: Icons.sync_rounded,
                    label: '同步模型',
                    color: palette.textSecondary,
                    onTap: onSyncModels,
                  ),
                ),
                VerticalDivider(
                  width: 1,
                  color: palette.border.withValues(alpha: 0.55),
                ),
                Expanded(
                  child: _CardFooterAction(
                    icon: Icons.vpn_key_outlined,
                    label: '凭据',
                    color: palette.textSecondary,
                    onTap: onOpenCredentials,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CardFooterAction extends StatelessWidget {
  const _CardFooterAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 5),
            Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PendingAccountBanner extends StatelessWidget {
  const _PendingAccountBanner({
    required this.provider,
    required this.expired,
    required this.onTap,
  });

  final core.ProviderAuthProviderView provider;
  final bool expired;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: palette.border.withValues(alpha: 0.75)),
        ),
        child: Row(
          children: <Widget>[
            ProviderLogo(
              providerTypeId: provider.providerTypeId,
              fallbackName: provider.displayName,
              size: 24,
              preserveBrandColor: true,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                expired
                    ? '${provider.displayName} 登录已过期，点击重新授权'
                    : '${provider.displayName} 已授权，点击添加供应商',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: expired ? palette.warning : palette.text,
                ),
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: palette.textTertiary,
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickAddChip extends StatelessWidget {
  const _QuickAddChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: palette.border.withValues(alpha: 0.8),
            style: BorderStyle.solid,
          ),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: palette.text,
          ),
        ),
      ),
    );
  }
}

class _EmptyModelsCard extends StatelessWidget {
  const _EmptyModelsCard({
    required this.hasAnyProviders,
    required this.onAddProvider,
    required this.onSwitchProviders,
  });

  final bool hasAnyProviders;
  final VoidCallback onAddProvider;
  final VoidCallback onSwitchProviders;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border.withValues(alpha: 0.7)),
      ),
      child: Column(
        children: <Widget>[
          Text(
            hasAnyProviders ? '没有符合筛选条件的模型' : '还没有配置任何模型',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: palette.text,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            hasAnyProviders
                ? '可以清空搜索关键词或切换供应商同步模型列表'
                : '先添加一个 AI 供应商，保存后即可拉取可用模型',
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: palette.textSecondary),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: hasAnyProviders ? onSwitchProviders : onAddProvider,
            child: Text(hasAnyProviders ? '前往供应商页同步' : '添加供应商'),
          ),
        ],
      ),
    );
  }
}

String _formatModelMetaLine(core.ProviderModelSummary model) {
  final tokens = model.context.maxContextLength;
  final ctx = tokens >= 1000000
      ? '${(tokens / 1000000).toStringAsFixed(tokens % 1000000 == 0 ? 0 : 1)}M'
      : '${(tokens / 1000).round()}K';
  final tags = <String>[
    ctx,
    if (model.capabilities.directImage) '视觉',
    if (model.thinking.supported) '推理',
    if (model.capabilities.toolCall) '工具',
    if (model.capabilities.directAudio) '语音',
  ];
  return tags.join(' · ');
}

class _SceneModelPickerSheet extends StatefulWidget {
  const _SceneModelPickerSheet({
    required this.data,
    required this.type,
    required this.title,
    required this.current,
  });

  final ModelAiHomeData data;
  final core.FunctionType type;
  final String title;
  final core.FunctionModelBinding? current;

  @override
  State<_SceneModelPickerSheet> createState() => _SceneModelPickerSheetState();
}

class _SceneModelPickerSheetState extends State<_SceneModelPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _collapsedProviders = <String>{};
  String _query = '';

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      final next = _searchController.text.trim().toLowerCase();
      if (next != _query) setState(() => _query = next);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Color _dotColor(String providerTypeId, String providerId) {
    final hash = (providerTypeId + providerId).hashCode.abs();
    const palette = <Color>[
      Color(0xFF34507B),
      Color(0xFF3B82F6),
      Color(0xFF10B981),
      Color(0xFF8B5CF6),
      Color(0xFFF59E0B),
    ];
    return palette[hash % palette.length];
  }

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = dark ? palette.group : const Color(0xFFF9FAFB);
    final rowBg = dark ? palette.background : const Color(0xFFFFFFFF);
    final activeRowBg = dark ? palette.accentTint : const Color(0xFFF5F8FC);
    final borderColor = dark ? palette.border : const Color(0xFFECEEF2);

    final filtered = widget.data.summaries.where((m) {
      if (_query.isEmpty) return true;
      return m.modelId.toLowerCase().contains(_query) ||
          m.providerName.toLowerCase().contains(_query);
    }).toList(growable: false);

    final groups = <String, List<core.ProviderModelSummary>>{};
    for (final m in filtered) {
      groups
          .putIfAbsent(m.providerId, () => <core.ProviderModelSummary>[])
          .add(m);
    }

    final followsChat = widget.current == null || widget.current!.followsChat;

    return ModelAiSheetShell(
      title: '选择「${widget.title}」默认模型',
      searchController: _searchController,
      searchHint: '搜索模型或供应商',
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        children: <Widget>[
          if (widget.type != core.FunctionType.chat) ...<Widget>[
            Container(
              decoration: BoxDecoration(
                color: followsChat ? activeRowBg : rowBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              clipBehavior: Clip.antiAlias,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => Navigator.of(
                    context,
                  ).pop(const _SceneSelection(followChat: true)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    child: Row(
                      children: <Widget>[
                        ModelAiRadioCircle(selected: followsChat),
                        const SizedBox(width: 11),
                        Icon(
                          Icons.link_rounded,
                          size: 18,
                          color: dark
                              ? palette.accent
                              : const Color(0xFF34507B),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                '跟随主对话',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: followsChat
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  color: palette.text,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                widget.data.chatBinding.modelId.isEmpty
                                    ? '自动使用主对话配置'
                                    : '当前主对话：${widget.data.chatBinding.modelId}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: palette.textTertiary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (groups.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Center(
                child: Text(
                  '没有匹配的模型',
                  style: TextStyle(fontSize: 13.5, color: palette.textTertiary),
                ),
              ),
            )
          else
            for (final entry in groups.entries) ...<Widget>[
              _buildProviderCard(
                context: context,
                palette: palette,
                dark: dark,
                cardBg: cardBg,
                rowBg: rowBg,
                activeRowBg: activeRowBg,
                borderColor: borderColor,
                providerId: entry.key,
                models: entry.value,
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }

  Widget _buildProviderCard({
    required BuildContext context,
    required ModelAiPalette palette,
    required bool dark,
    required Color cardBg,
    required Color rowBg,
    required Color activeRowBg,
    required Color borderColor,
    required String providerId,
    required List<core.ProviderModelSummary> models,
  }) {
    final first = models.first;
    final collapsed =
        _query.isEmpty && _collapsedProviders.contains(providerId);
    final dotColor = _dotColor(first.providerTypeId, providerId);

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: <Widget>[
          Material(
            color: cardBg,
            child: InkWell(
              onTap: () {
                setState(() {
                  if (!_collapsedProviders.remove(providerId)) {
                    _collapsedProviders.add(providerId);
                  }
                });
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                child: Row(
                  children: <Widget>[
                    ProviderLogo(
                      providerId: first.providerId,
                      providerTypeId: first.providerTypeId,
                      fallbackName: first.providerName,
                      size: 20,
                      preserveBrandColor: true,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Row(
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              first.providerName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: palette.text,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${models.length}',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: palette.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: dark ? palette.inset : const Color(0xFFECEEF2),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        collapsed
                            ? OperitIcons.keyboard_arrow_down_rounded
                            : OperitIcons.keyboard_arrow_up_rounded,
                        size: 16,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (!collapsed)
            for (var i = 0; i < models.length; i++) ...<Widget>[
              Divider(
                height: 1,
                color: i == 0
                    ? borderColor
                    : (dark ? palette.border : const Color(0xFFF1F3F5)),
              ),
              _buildModelRow(
                context: context,
                palette: palette,
                dark: dark,
                rowBg: rowBg,
                activeRowBg: activeRowBg,
                dotColor: dotColor,
                model: models[i],
              ),
            ],
        ],
      ),
    );
  }

  Widget _buildModelRow({
    required BuildContext context,
    required ModelAiPalette palette,
    required bool dark,
    required Color rowBg,
    required Color activeRowBg,
    required Color dotColor,
    required core.ProviderModelSummary model,
  }) {
    final selected =
        widget.current != null &&
        !widget.current!.followsChat &&
        widget.current!.providerId == model.providerId &&
        widget.current!.modelId == model.modelId;

    return Material(
      color: selected ? activeRowBg : rowBg,
      child: InkWell(
        onTap: () =>
            Navigator.of(context).pop(_SceneSelection(model: model)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: <Widget>[
              ModelAiRadioCircle(selected: selected),
              const SizedBox(width: 11),
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            model.modelId,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: selected
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              color: palette.text,
                            ),
                          ),
                        ),
                        if (selected) ...<Widget>[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: dark
                                  ? palette.accentTint
                                  : const Color(0xFFEBF0F7),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '当前',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: dark
                                    ? palette.accent
                                    : const Color(0xFF34507B),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _formatModelMetaLine(model),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: palette.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _balanceChipLabel({
  required core.ProviderProfile provider,
  required bool loading,
  required ProviderBalanceInfo? info,
}) {
  final isCodex =
      provider.providerTypeId.trim().toUpperCase() == 'OPENAI_CODEX';
  if (loading) {
    return isCodex ? '用量查询中...' : '余额查询中...';
  }
  if (info?.success == true && (info!.balanceText?.isNotEmpty ?? false)) {
    if (isCodex || info.windows.isNotEmpty || info.title == '订阅用量') {
      return '用量 ${info.balanceText}';
    }
    return '余额 ${info.balanceText}';
  }
  return isCodex ? '查用量' : '查余额';
}
