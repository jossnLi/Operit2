// ignore_for_file: file_names

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:operit2/core/proxy/generated/CoreProxyClients.g.dart';
import 'package:operit2/core/proxy/generated/CoreProxyModels.g.dart' as core;
import 'package:operit2/ui/components/model_ai/ModelAiIcons.dart';
import 'package:operit2/ui/components/model_ai/ModelAiSurfaces.dart';
import 'package:operit2/ui/features/settings/model/CodexLoginDialog.dart';
import 'package:operit2/ui/features/settings/model/ProviderLogo.dart';
import 'package:operit2/ui/features/settings/model_ai/ProviderAccountTypes.dart';
import 'package:operit2/ui/features/settings/model_ai/ModelAiDiagnosticsPage.dart';
import 'package:operit2/ui/features/settings/model_ai/ModelAiHomeData.dart';
import 'package:operit2/ui/features/settings/model_ai/ModelAiModelLibraryPage.dart';
import 'package:operit2/ui/features/settings/model_ai/ModelAiProviderEditorPage.dart';
import 'package:operit2/ui/features/settings/model_ai/ModelAiProviderModelsPage.dart';
import 'package:operit2/ui/features/settings/model_ai/ProviderAuthLoginDialog.dart';

/// Detail for one configured provider with read-only configuration and account
/// actions. Editing opens the dedicated full-screen provider editor.
///
/// The page leads with the model this provider currently feeds the conversation:
/// that is the question the user came to answer, and every other row is
/// reference data underneath it.
class ModelAiProviderDetailPage extends StatefulWidget {
  const ModelAiProviderDetailPage({
    super.key,
    required this.providerId,
    required this.clients,
    this.focusAccountTypeId,
  });

  final String providerId;
  final GeneratedCoreProxyClients clients;

  /// Set when the page was opened from the account list: the 账号 group is
  /// scrolled into view once, so the reason for the visit is on screen.
  final String? focusAccountTypeId;

  @override
  State<ModelAiProviderDetailPage> createState() =>
      _ModelAiProviderDetailPageState();
}

class _ModelAiProviderDetailPageState extends State<ModelAiProviderDetailPage> {
  Future<ModelAiHomeData>? _future;
  Future<String>? _usageFuture;
  Future<core.CodexSubscriptionUsage>? _subscriptionFuture;
  bool _confirmLogout = false;
  final GlobalKey _accountGroupKey = GlobalKey();
  bool _accountFocusHandled = false;

  @override
  void initState() {
    super.initState();
    _future = loadModelAiHomeData(widget.clients);
    _usageFuture = _loadUsageInfo();
  }

  /// Reads balance and local totals once when the page opens: money and usage are
  /// reference data like the endpoint, so they should not need a second tap.
  Future<String> _loadUsageInfo() {
    return widget.clients.preferencesModelConfigManager.getProviderUsageInfo(
      providerId: widget.providerId,
    );
  }

  void _reloadUsage() {
    setState(() {
      _usageFuture = _loadUsageInfo();
      _subscriptionFuture = null;
    });
  }

  void _reload() {
    setState(() {
      _confirmLogout = false;
      _future = loadModelAiHomeData(widget.clients);
      _usageFuture = _loadUsageInfo();
      _subscriptionFuture = null;
    });
  }

  core.ProviderProfile? _provider(ModelAiHomeData data) {
    for (final provider in data.providers) {
      if (provider.id == widget.providerId) {
        return provider;
      }
    }
    return null;
  }

  Future<void> _openEditor(core.ProviderProfile provider) async {
    final catalog = await widget.clients.preferencesModelConfigManager
        .getProviderCatalogEntries();
    final current = await loadModelAiHomeData(widget.clients);
    if (!mounted) {
      return;
    }
    final result = await ModelAiProviderEditorPage.show(
      context: context,
      catalogEntries: catalog,
      occupiedProviderNames: <String>{
        for (final item in current.providers)
          if (item.id != provider.id) item.name,
      },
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
          currentKeyIndex: provider.currentKeyIndex,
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
        ).showSnackBar(SnackBar(content: Text('保存失败：$error')));
      }
    }
  }

  Future<void> _setChatModel(core.ProviderModelSummary model) async {
    try {
      await widget.clients.preferencesFunctionalConfigManager
          .setModelForFunction(
            functionType: core.FunctionType.chat,
            providerId: model.providerId,
            modelId: model.modelId,
          );
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('已设为对话模型：${model.modelId}')));
        _reload();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('设置失败：$error')));
      }
    }
  }

  Future<void> _openModels(core.ProviderProfile provider) async {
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

  Future<void> _openLibrary(ModelAiHomeData data) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => ModelAiModelLibraryPage(
          models: data.summaries,
          clients: widget.clients,
        ),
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
    if (mounted) {
      _reload();
    }
  }

  core.ProviderAuthProviderView? _accountProvider(
    ModelAiHomeData data,
    String providerTypeId,
  ) {
    for (final provider in data.authProviders) {
      if (sharesAccountFlow(provider.providerTypeId, providerTypeId)) {
        return provider;
      }
    }
    return null;
  }

  Future<void> _login(
    core.ProviderAuthProviderView account, {
    String providerId = '',
  }) async {
    if (account.providerTypeId == 'OPENAI_CODEX') {
      final result = await showCodexLoginDialog(
        context: context,
        clients: widget.clients,
        providerId: providerId,
      );
      if (result != null && mounted) {
        _reload();
      }
      return;
    }
    final result = await showProviderAuthLoginDialog(
      context: context,
      clients: widget.clients,
      provider: account,
      providerId: providerId,
    );
    if (result != null && mounted) {
      _reload();
    }
  }

  Future<void> _performLogout(core.ProviderProfile provider) async {
    await widget.clients.servicesProviderAuthService.logout(
      providerTypeId: provider.providerTypeId,
      providerId: provider.id,
    );
    if (mounted) {
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ModelAiPageScaffold(
      title: '供应商详情',
      body: FutureBuilder<ModelAiHomeData>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Padding(
              padding: const EdgeInsets.all(24),
              child: ModelAiInlineError(
                message: '无法读取供应商配置：${snapshot.error}',
                onRetry: _reload,
              ),
            );
          }
          final data = snapshot.data!;
          final provider = _provider(data);
          if (provider == null) {
            return const Center(child: Text('供应商已被删除'));
          }
          final account = accountFor(
            data.accounts,
            provider.providerTypeId,
            provider.id,
          );
          final accountProvider = _accountProvider(
            data,
            provider.providerTypeId,
          );
          final models = data.summaries
              .where((summary) => summary.providerId == provider.id)
              .toList(growable: false);
          // A provider with no stored key runs on the account; one with a key is
          // an API-key provider even when the same account type is signed in.
          final accountMode =
              account?.signedIn == true &&
              provider.apiKey.trim().isEmpty &&
              !provider.useMultipleApiKeys;
          if (!_accountFocusHandled &&
              widget.focusAccountTypeId != null &&
              sharesAccountFlow(
                widget.focusAccountTypeId!,
                provider.providerTypeId,
              )) {
            _accountFocusHandled = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              final target = _accountGroupKey.currentContext;
              if (!mounted || target == null) {
                return;
              }
              Scrollable.ensureVisible(
                target,
                alignment: 0.06,
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
              );
            });
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              ModelAiMetrics.pagePadding,
              6,
              ModelAiMetrics.pagePadding,
              30,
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
                      _hero(context, provider, account),
                      const SizedBox(height: 14),
                      _chatStrip(context, data, provider),
                      _groupLabel(context, '连接'),
                      ModelAiSection(
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: <Widget>[
                            _kvRow(
                              context,
                              label: '凭据',
                              value: provider.useMultipleApiKeys
                                  ? 'API Key 池 · ${provider.apiKeyPool.length} 个'
                                  : accountMode
                                  ? '账号登录'
                                  : '单个 API Key',
                              trailing: accountMode
                                  ? _statusDot(context, '已连接')
                                  : null,
                            ),
                            _usageTile(
                              context,
                              provider,
                              accountMode: accountMode,
                            ),
                            _rowDivider(context),
                            _kvRow(
                              context,
                              label: '接口地址',
                              value: provider.endpoint.isEmpty
                                  ? '供应商默认端点'
                                  : provider.endpoint,
                              mono: provider.endpoint.isNotEmpty,
                            ),
                            _rowDivider(context),
                            _kvRow(
                              context,
                              label: '请求限制',
                              value:
                                  '${provider.requestLimitPerMinute} 次/分钟 · 并发 ${provider.maxConcurrentRequests}',
                            ),
                            _rowDivider(context),
                            _linkRow(
                              context,
                              label: '连接检查',
                              onTap: () => _openDiagnostics(data),
                            ),
                          ],
                        ),
                      ),
                      _groupLabel(
                        context,
                        '模型',
                        trailing: '${models.length} 个 · 管理 ›',
                        onTrailingTap: () => _openModels(provider),
                      ),
                      ModelAiSection(
                        padding: EdgeInsets.zero,
                        child: models.isEmpty
                            ? Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  10,
                                  14,
                                  10,
                                  14,
                                ),
                                child: Text(
                                  '尚未配置模型',
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color: ModelAiPalette.of(
                                          context,
                                        ).textTertiary,
                                      ),
                                ),
                              )
                            : Column(
                                children: <Widget>[
                                  for (
                                    var index = 0;
                                    index < models.length;
                                    index++
                                  ) ...<Widget>[
                                    if (index > 0) _rowDivider(context),
                                    _modelRow(context, data, models[index]),
                                  ],
                                ],
                              ),
                      ),
                      if (accountMode) ...<Widget>[
                        KeyedSubtree(
                          key: _accountGroupKey,
                          child: _groupLabel(context, '账号'),
                        ),
                        ModelAiSection(
                          padding: EdgeInsets.zero,
                          child: Column(
                            children: <Widget>[
                              if (accountProvider != null)
                                _accountRow(
                                  context,
                                  label: '使用账号授权',
                                  value: account?.signedIn == true
                                      ? (account!.email.isEmpty
                                            ? '已连接'
                                            : account.email)
                                      : '未登录',
                                  valueColor: account?.signedIn == true
                                      ? ModelAiPalette.of(context).success
                                      : null,
                                  onTap: () => _login(
                                    accountProvider,
                                    providerId: provider.id,
                                  ),
                                ),
                              if (account?.signedIn == true) ...<Widget>[
                                _rowDivider(context),
                                _accountRow(
                                  context,
                                  label: '凭据',
                                  value: '账号令牌 · 无需 API Key',
                                ),
                                if (account!.expiresAtMillis > 0) ...<Widget>[
                                  _rowDivider(context),
                                  _accountRow(
                                    context,
                                    label: '登录有效期',
                                    value: _expiryLabel(
                                      account.expiresAtMillis,
                                    ),
                                  ),
                                ],
                                if (accountProvider != null)
                                  _rowDivider(context),
                                _accountRow(
                                  context,
                                  label: '退出登录',
                                  value: '清除本机凭据',
                                  danger: true,
                                  onTap: () =>
                                      setState(() => _confirmLogout = true),
                                ),
                              ],
                              if (accountProvider == null)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    10,
                                    14,
                                    10,
                                    14,
                                  ),
                                  child: Text(
                                    '此供应商使用 API Key，无需登录账号',
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(
                                          color: ModelAiPalette.of(
                                            context,
                                          ).textTertiary,
                                        ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (_confirmLogout) ...<Widget>[
                          const SizedBox(height: 12),
                          ModelAiInlineConfirm(
                            title: '退出 ${provider.name} 账号',
                            message:
                                '会从本机移除账号凭据，这条供应商在重新登录或填入 API Key 前无法发请求；供应商与模型配置仍会保留。',
                            confirmLabel: '退出账号',
                            onCancel: () =>
                                setState(() => _confirmLogout = false),
                            onConfirm: () => _performLogout(provider),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _hero(
    BuildContext context,
    core.ProviderProfile provider,
    core.ProviderAuthStatus? account,
  ) {
    final palette = ModelAiPalette.of(context);
    final credential =
        account?.signedIn == true &&
            provider.apiKey.trim().isEmpty &&
            !provider.useMultipleApiKeys
        ? '账号登录'
        : 'API Key 模式';
    return Padding(
      padding: const EdgeInsets.only(left: 2, right: 2, top: 4),
      child: Row(
        children: <Widget>[
          ProviderLogo(
            providerTypeId: provider.providerTypeId,
            fallbackName: provider.name,
            size: 30,
            showBackdrop: false,
            preserveBrandColor: !providerLogoUsesSurfaceColor(
              provider.providerTypeId,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  provider.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.2,
                    color: palette.text,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${provider.providerTypeId} · $credential',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 0.1,
                    color: palette.textTertiary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          GestureDetector(
            onTap: () => _openEditor(provider),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: palette.border.withValues(alpha: 0.9),
                ),
              ),
              child: Text(
                '编辑',
                style: TextStyle(fontSize: 12, color: palette.textSecondary),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chatStrip(
    BuildContext context,
    ModelAiHomeData data,
    core.ProviderProfile provider,
  ) {
    final palette = ModelAiPalette.of(context);
    final binding = data.chatBinding;
    final usesThisProvider = binding.providerId == provider.id;
    final label = binding.modelId.isEmpty
        ? '未设置'
        : (usesThisProvider ? binding.modelId : '${binding.modelId}（其他供应商）');
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
      decoration: BoxDecoration(
        color: palette.text,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '当前对话模型',
                  style: TextStyle(
                    fontSize: 10,
                    letterSpacing: 0.2,
                    color: palette.background.withValues(alpha: 0.52),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.1,
                    color: palette.background,
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: () => _openLibrary(data),
            child: Row(
              children: <Widget>[
                Text(
                  '切换',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: palette.background.withValues(alpha: 0.82),
                  ),
                ),
                Icon(
                  ModelAiIcons.chevron,
                  size: 13,
                  color: palette.background.withValues(alpha: 0.55),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _groupLabel(
    BuildContext context,
    String label, {
    String? trailing,
    VoidCallback? onTrailingTap,
  }) {
    final palette = ModelAiPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 18, 0, 8),
      child: Row(
        children: <Widget>[
          Text(
            label,
            style: TextStyle(
              fontSize: 12.4,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.3,
              color: palette.textSecondary,
            ),
          ),
          const Spacer(),
          if (trailing != null)
            GestureDetector(
              onTap: onTrailingTap,
              child: Text(
                trailing,
                style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 0.2,
                  color: palette.textTertiary,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _kvRow(
    BuildContext context, {
    required String label,
    required String value,
    bool mono = false,
    Widget? trailing,
  }) {
    final palette = ModelAiPalette.of(context);
    return SizedBox(
      height: 42,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 60,
              child: Text(
                label,
                style: TextStyle(fontSize: 11.8, color: palette.textTertiary),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: mono ? 11.3 : 12.2,
                  fontFamily: mono ? 'monospace' : null,
                  letterSpacing: mono ? -0.1 : 0,
                  color: palette.text,
                ),
              ),
            ),
            if (trailing != null) ...<Widget>[
              const SizedBox(width: 8),
              trailing,
            ],
          ],
        ),
      ),
    );
  }

  /// Shows the provider's remaining credit under 凭据, read when the page opens.
  ///
  /// 「余额」与「用量」：进页面即读，不需要用户再点一次。
  ///
  /// 余额只在供应商目录项声明了余额接口时出现；用量对所有供应商都显示，账号
  /// 订阅的供应商优先显示订阅窗口的已用比例，其余读本机 token 账本。
  Widget _usageTile(
    BuildContext context,
    core.ProviderProfile provider, {
    required bool accountMode,
  }) {
    return FutureBuilder<String>(
      future: _usageFuture,
      builder: (context, snapshot) {
        final loading = snapshot.connectionState != ConnectionState.done;
        final usage = loading ? null : _parseUsage(snapshot.data);
        final subscription =
            accountMode && provider.providerTypeId == 'OPENAI_CODEX';
        final children = <Widget>[];
        if (usage?.balanceDeclared ?? false) {
          children.add(_rowDivider(context));
          children.add(
            _infoRow(
              context,
              label: '余额',
              value: _balanceText(usage, loading, provider.providerTypeId),
              strong: !loading && usage?.amount != null,
              loading: loading,
              onTap: loading ? null : _reloadUsage,
            ),
          );
        }
        children.add(_rowDivider(context));
        children.add(
          subscription
              ? _subscriptionRow(context)
              : _infoRow(
                  context,
                  label: '用量',
                  value: _localUsageText(usage, loading),
                  strong: !loading && (usage?.hasLocal ?? false),
                  loading: loading,
                  onTap: loading ? null : _reloadUsage,
                ),
        );
        return Column(children: children);
      },
    );
  }

  /// Subscription windows for an account-signed provider, falling back to words
  /// rather than a blank row when the account cannot report them.
  Widget _subscriptionRow(BuildContext context) {
    final future = _subscriptionFuture ??= widget
        .clients
        .servicesCodexOAuthService
        .subscriptionUsage(providerId: widget.providerId);
    return FutureBuilder<core.CodexSubscriptionUsage>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return _infoRow(context, label: '订阅用量', value: '读取中', loading: true);
        }
        final usage = snapshot.data;
        if (snapshot.hasError || usage == null || !usage.signedIn) {
          return _infoRow(
            context,
            label: '订阅用量',
            value: '账号未返回用量 · 点这里重试',
            onTap: _reloadUsage,
          );
        }
        final windows = usage.windows
            .take(2)
            .map((window) => '${window.label} ${window.usedPercent}%')
            .join(' · ');
        return _infoRow(
          context,
          label: '订阅用量',
          value: windows.isEmpty
              ? usage.planType
              : '${usage.planType} · $windows',
          strong: true,
          onTap: _reloadUsage,
        );
      },
    );
  }

  /// One label/value row in the 连接 section; a loading row keeps a small spinner.
  Widget _infoRow(
    BuildContext context, {
    required String label,
    required String value,
    bool strong = false,
    bool loading = false,
    VoidCallback? onTap,
  }) {
    final palette = ModelAiPalette.of(context);
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 42,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: <Widget>[
              SizedBox(
                width: 60,
                child: Text(
                  label,
                  style: TextStyle(fontSize: 11.8, color: palette.textTertiary),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.left,
                  style: TextStyle(
                    fontSize: 12.2,
                    fontWeight: strong ? FontWeight.w600 : FontWeight.w400,
                    letterSpacing: -0.1,
                    color: strong ? palette.text : palette.textTertiary,
                  ),
                ),
              ),
              if (loading) ...<Widget>[
                const SizedBox(width: 8),
                SizedBox(
                  width: 9,
                  height: 9,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.3,
                    color: palette.textTertiary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Balance wording: the amount when read, a retry hint when the provider failed,
  /// and nothing when the catalog declares no balance endpoint.
  String _balanceText(
    _ProviderUsage? usage,
    bool loading,
    String providerTypeId,
  ) {
    if (loading) {
      return '读取中';
    }
    if (usage == null || usage.balanceError != null) {
      return '未读到 · 点这里重试';
    }
    final amount = usage.amount;
    if (amount == null) {
      return '';
    }
    var currency = (usage.currency ?? '').trim().toUpperCase();
    if (currency.isEmpty) {
      // The catalog omits the currency where the account is single-currency.
      currency = providerTypeId.toUpperCase().contains('SILICONFLOW')
          ? 'CNY'
          : 'USD';
    }
    switch (currency) {
      case 'CNY':
      case 'RMB':
        return '¥ $amount';
      case 'USD':
        return '\$ $amount';
      default:
        return '$amount $currency';
    }
  }

  /// Local ledger wording: requests and tokens this provider actually served.
  String _localUsageText(_ProviderUsage? usage, bool loading) {
    if (loading) {
      return '读取中';
    }
    if (usage == null) {
      return '未读到 · 点这里重试';
    }
    if (!usage.hasLocal) {
      return '本机暂无使用记录';
    }
    final tokens = _formatTokenCount(usage.inputTokens + usage.outputTokens);
    return '本机 ${usage.requests} 次 · $tokens tokens';
  }

  /// Parses the usage payload; `null` when the core answered with something else.
  _ProviderUsage? _parseUsage(String? raw) {
    if (raw == null || raw.isEmpty) {
      return null;
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      return null;
    }
    if (decoded is! Map) {
      return null;
    }
    final balance = decoded['balance'];
    final local = decoded['local'];
    final amount = balance is Map ? '${balance['amount'] ?? ''}'.trim() : '';
    final error = decoded['balanceError']?.toString().trim();
    int readInt(Object? source, String key) {
      if (source is! Map) {
        return 0;
      }
      final value = source[key];
      return value is num ? value.toInt() : 0;
    }

    return _ProviderUsage(
      balanceDeclared: decoded['balanceDeclared'] == true,
      amount: amount.isEmpty ? null : amount,
      currency: balance is Map ? '${balance['currency'] ?? ''}'.trim() : null,
      balanceError: error == null || error.isEmpty ? null : error,
      requests: readInt(local, 'requests'),
      inputTokens: readInt(local, 'inputTokens'),
      outputTokens: readInt(local, 'outputTokens'),
    );
  }

  String _formatTokenCount(int tokens) {
    if (tokens >= 1000000) {
      return '${(tokens / 1000000).toStringAsFixed(1)}M';
    }
    if (tokens >= 1000) {
      return '${(tokens / 1000).toStringAsFixed(1)}K';
    }
    return '$tokens';
  }

  Widget _statusDot(BuildContext context, String label) {
    final palette = ModelAiPalette.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 5,
          height: 5,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: palette.success,
          ),
        ),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(fontSize: 10.5, color: palette.success)),
      ],
    );
  }

  Widget _linkRow(
    BuildContext context, {
    required String label,
    required VoidCallback onTap,
  }) {
    final palette = ModelAiPalette.of(context);
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 42,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: <Widget>[
              SizedBox(
                width: 60,
                child: Text(
                  label,
                  style: TextStyle(fontSize: 11.8, color: palette.textTertiary),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '检查可用性与延迟',
                  style: TextStyle(fontSize: 12.2, color: palette.textTertiary),
                ),
              ),
              Icon(ModelAiIcons.chevron, size: 14, color: palette.textTertiary),
            ],
          ),
        ),
      ),
    );
  }

  Widget _accountRow(
    BuildContext context, {
    required String label,
    VoidCallback? onTap,
    String? value,
    Color? valueColor,
    bool danger = false,
  }) {
    final palette = ModelAiPalette.of(context);
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 46,
        child: Padding(
          // 左边距只留在标签一侧，右侧交给箭头位，值才能顶到卡片右缘。
          padding: const EdgeInsets.only(left: 10),
          child: Row(
            children: <Widget>[
              // 标签不参与 flex：Flexible 和 Expanded 一起分宽度时，标签没
              // 用完的那份会留在行尾，值就贴不到卡片右缘，四行还各差一截。
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 140),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.8,
                    color: danger ? palette.danger : palette.text,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  value ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: danger
                        ? palette.danger
                        : valueColor ?? palette.textTertiary,
                  ),
                ),
              ),
              // 每一行都留出同样的箭头位：有没有箭头，四行值的右缘都在同一条
              // 竖线上，不会有的贴边、有的缩进一截。
              SizedBox(
                width: 19,
                child: !danger && onTap != null
                    ? Align(
                        alignment: Alignment.centerRight,
                        child: Icon(
                          ModelAiIcons.chevron,
                          size: 15,
                          color: palette.textTertiary,
                        ),
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 「12 月 9 日到期」: an expiry the person can act on instead of a token
  /// millisecond count.
  String _expiryLabel(int expiresAtMillis) {
    final time = DateTime.fromMillisecondsSinceEpoch(expiresAtMillis);
    final local = time.toLocal();
    return '${local.month} 月 ${local.day} 日到期';
  }

  Widget _rowDivider(BuildContext context) {
    return Divider(
      height: 1,
      thickness: 1,
      indent: 10,
      endIndent: 10,
      color: ModelAiPalette.of(context).border.withValues(alpha: 0.42),
    );
  }

  Widget _modelRow(
    BuildContext context,
    ModelAiHomeData data,
    core.ProviderModelSummary model,
  ) {
    final palette = ModelAiPalette.of(context);
    final current =
        data.chatBinding.providerId == model.providerId &&
        data.chatBinding.modelId == model.modelId;
    final parts = <String>[
      if (model.context.maxContextLength > 0)
        _formatContext(model.context.maxContextLength),
      if (model.capabilities.directImage) '视觉',
      if (model.capabilities.directAudio) '语音',
      if (model.capabilities.toolCall) '工具',
    ];
    return InkWell(
      onTap: current ? null : () => _setChatModel(model),
      child: SizedBox(
        height: 50,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  model.modelId,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.6,
                    letterSpacing: -0.05,
                    fontWeight: current ? FontWeight.w600 : FontWeight.w500,
                    color: palette.text,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              for (var index = 0; index < parts.length; index++) ...<Widget>[
                if (index > 0)
                  Container(
                    width: 2,
                    height: 2,
                    margin: const EdgeInsets.symmetric(horizontal: 5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: palette.textTertiary.withValues(alpha: 0.5),
                    ),
                  ),
                Text(
                  parts[index],
                  style: TextStyle(
                    fontSize: 11.3,
                    letterSpacing: 0.1,
                    color: palette.textTertiary,
                  ),
                ),
              ],
              if (current) ...<Widget>[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: palette.text,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '对话中',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.2,
                      color: palette.background,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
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

/// One provider's money and consumption read from the core.
class _ProviderUsage {
  const _ProviderUsage({
    required this.balanceDeclared,
    required this.amount,
    required this.currency,
    required this.balanceError,
    required this.requests,
    required this.inputTokens,
    required this.outputTokens,
  });

  /// Whether the provider's catalog entry declares a balance endpoint at all.
  final bool balanceDeclared;
  final String? amount;
  final String? currency;
  final String? balanceError;
  final int requests;
  final int inputTokens;
  final int outputTokens;

  bool get hasLocal => requests > 0;
}
