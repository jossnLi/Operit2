// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:operit2/core/bridge/ProxyCoreRuntimeBridge.dart';
import 'package:operit2/core/proxy/generated/CoreProxyClients.g.dart';
import 'package:operit2/core/proxy/generated/CoreProxyModels.g.dart' as core;
import 'package:operit2/ui/components/model_ai/ModelAiIcons.dart';
import 'package:operit2/ui/components/model_ai/ModelAiSurfaces.dart';
import 'package:operit2/ui/theme/OperitGlassSurface.dart';
import 'package:operit2/ui/theme/OperitSurfaceScrim.dart';
import 'package:operit2/ui/features/settings/model/ProviderLogo.dart';
import 'package:operit2/ui/features/settings/model_ai/ModelAiGenerationSettingsPage.dart';
import 'package:operit2/ui/features/settings/model_ai/ModelAiHomeData.dart';
import 'package:operit2/ui/features/settings/model_ai/ModelAiModelLibraryPage.dart';
import 'package:operit2/ui/features/settings/model_ai/ModelAiProviderDetailPage.dart';
import 'package:operit2/ui/features/settings/model_ai/ModelAiProviderEditorPage.dart';
import 'package:operit2/ui/features/settings/model_ai/ProviderAccountTypes.dart';
import 'package:operit2/ui/features/settings/model_ai/ModelAiProviderDeleteFlow.dart';
import 'package:operit2/ui/features/settings/model/CodexLoginDialog.dart';
import 'package:operit2/ui/features/settings/model_ai/ProviderAuthLoginDialog.dart';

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

  /// One page for both function mapping and the history budget: they answer the
  /// same question ("how does generation behave?") and were almost always
  /// opened one after the other.
  Future<void> _openGeneration(ModelAiHomeData data) async {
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

  /// Opens the actions behind a connected account that has no provider yet.
  ///
  /// This is the only page such an account can reach, so it has to carry both
  /// ways out: turn it into a provider, or stop being connected at all.
  Future<void> _openPendingAccountMenu(
    ModelAiHomeData data,
    core.ProviderAuthProviderView authProvider,
  ) async {
    final expired = _accountIsExpired(data, authProvider.providerTypeId);
    final account = accountFor(data.accounts, authProvider.providerTypeId, '');
    final email = account?.email ?? '';
    final choice = await showModalBottomSheet<_AccountSheetChoice>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) => _AccountSheet(
        title: authProvider.displayName,
        message: email.isEmpty
            ? '账号已连接，但还没有供应商配置。'
            : '账号已连接（$email），但还没有供应商配置。',
        actions: <Widget>[
          _AccountSheetAction(
            label: '取消',
            onTap: () => Navigator.of(sheetContext).pop(),
          ),
        ],
        children: <Widget>[
          _AccountSheetRow(
            title: expired ? '重新登录' : '去添加供应商',
            subtitle: expired ? '登录已过期，重新授权后才能继续使用' : '预填类型与端点，直接使用这个账号',
            onTap: () => Navigator.of(sheetContext).pop(
              expired ? _AccountSheetChoice.signIn : _AccountSheetChoice.add,
            ),
          ),
          _AccountSheetRow(
            title: '退出登录',
            titleColor: ModelAiPalette.of(context).danger,
            subtitle: '清除本机保存的账号令牌',
            onTap: () =>
                Navigator.of(sheetContext).pop(_AccountSheetChoice.signOut),
          ),
        ],
      ),
    );
    if (!mounted || choice == null) {
      return;
    }
    switch (choice) {
      case _AccountSheetChoice.add:
        await _createProvider(data, account: authProvider);
      case _AccountSheetChoice.signIn:
        await _openAccountLogin(authProvider, reauthenticate: true);
      case _AccountSheetChoice.signOut:
        await _confirmSignOut(data, authProvider);
    }
  }

  /// Confirms before clearing an account credential.
  ///
  /// The credential is account-level: every provider of that type loses it at
  /// once, so the sheet says so instead of quietly breaking the other configs.
  Future<void> _confirmSignOut(
    ModelAiHomeData data,
    core.ProviderAuthProviderView? authProvider,
  ) async {
    if (authProvider == null) {
      return;
    }
    final provider = authProvider;
    final account = accountFor(data.accounts, provider.providerTypeId, '');
    final email = account?.email ?? '';
    final siblings = data.providers
        .where(
          (item) =>
              sharesAccountFlow(item.providerTypeId, provider.providerTypeId),
        )
        .length;
    final message = <String>[
      if (email.isNotEmpty) '会清除本机保存的 $email 令牌。',
      '退出后这条账号无法继续发请求，直到重新登录或填入 API Key。',
      if (siblings > 1) '这个账号下还有 ${siblings - 1} 条同类配置，会一起失效。',
    ].join('');
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) => _AccountSheet(
        title: '退出 ${provider.displayName} 的账号？',
        message: message,
        actions: <Widget>[
          _AccountSheetAction(
            label: '取消',
            onTap: () => Navigator.of(sheetContext).pop(false),
          ),
          _AccountSheetAction(
            label: '退出登录',
            danger: true,
            onTap: () => Navigator.of(sheetContext).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    await _signOutAccount(provider);
  }

  /// Clears one provider's account credential from the list itself.
  ///
  /// Without this an account that is connected but has no provider is a dead
  /// end: it can be seen but never removed, so a stale login looks permanent.
  Future<void> _signOutAccount(
    core.ProviderAuthProviderView authProvider,
  ) async {
    try {
      await widget.clients.servicesProviderAuthService.logout(
        providerTypeId: authProvider.providerTypeId,
        providerId: '',
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('退出登录失败：$error')));
      }
      return;
    }
    if (!mounted) {
      return;
    }
    _reload();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('已退出 ${authProvider.displayName} 账号')),
    );
  }

  /// Removes one configured provider after releasing any bound functions.
  Future<void> _deleteProvider(
    ModelAiHomeData data,
    core.ProviderProfile provider,
  ) async {
    final boundFunctions = modelAiBoundFunctionTypes(
      data.functionBindings,
      provider.id,
    );
    if (boundFunctions.isNotEmpty) {
      final canDetach = !boundFunctions.contains(core.FunctionType.chat);
      final detach = await ModelAiDeleteProviderDialog.showBlocked(
        context: context,
        functionTypes: boundFunctions,
        canDetach: canDetach,
      );
      if (detach != true || !mounted) {
        return;
      }
      try {
        for (final functionType in boundFunctions) {
          if (functionType == core.FunctionType.chat) {
            continue;
          }
          await widget.clients.preferencesFunctionalConfigManager
              .setFunctionFollowChat(functionType: functionType);
        }
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('解除功能占用失败：$error')));
        }
        return;
      }
    }
    if (!mounted) {
      return;
    }
    final confirmed = await ModelAiDeleteProviderDialog.showConfirm(
      context: context,
      providerName: provider.name,
      modelCount: provider.models.length,
    );
    if (confirmed != true || !mounted) {
      return;
    }
    try {
      await widget.clients.preferencesModelConfigManager.deleteProvider(
        providerId: provider.id,
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('删除供应商失败：$error')));
      }
      return;
    }
    if (!mounted) {
      return;
    }
    _reload();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('已删除供应商「${provider.name}」')));
  }

  Future<void> _createProvider(
    ModelAiHomeData data, {
    core.ProviderAuthProviderView? account,
  }) async {
    final catalog = await widget.clients.preferencesModelConfigManager
        .getProviderCatalogEntries();
    if (!mounted) {
      return;
    }
    core.ProviderCatalogEntry? entry;
    if (account != null) {
      for (final item in catalog) {
        if (sharesAccountFlow(item.providerTypeId, account.providerTypeId)) {
          entry = item;
          break;
        }
      }
    }
    final result = await ModelAiProviderEditorPage.show(
      context: context,
      catalogEntries: catalog,
      occupiedProviderNames: <String>{
        for (final provider in data.providers) provider.name,
      },
      clients: widget.clients,
      prefillProviderTypeId: account == null
          ? null
          : catalogProviderTypeId(account.providerTypeId),
      prefillEndpoint: entry?.defaultEndpoint,
      prefillName: account?.displayName,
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
      createdProviderId = null;
      _reload();
    } catch (error) {
      // Creation is two writes; when the second one fails the first is undone so
      // the list never keeps a keyless shell the person did not ask for.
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
                ModelAiSectionLabel(
                  title: '供应商',
                  action: ModelAiTextAction(
                    label: '添加',
                    onPressed: () => _createProvider(data),
                  ),
                ),
                _Group(children: _providerRows(context, data)),
                const ModelAiSectionLabel(title: '生成'),
                _Group(
                  children: <Widget>[
                    _GroupRow(
                      icon: ModelAiIcons.functionMapping,
                      title: '生成设置',
                      subtitle: '功能映射与历史上下文',
                      onTap: () => _openGeneration(data),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const _FootNote('账号是供应商的凭据状态：登录、退出与有效期都在供应商里改。'),
              ],
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _providerRows(BuildContext context, ModelAiHomeData data) {
    final pending = _pendingAccounts(data);
    if (data.providers.isEmpty && pending.isEmpty) {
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
          accountLabel: _accountStatusLabel(data, provider),
          accountWarning: _accountIsExpired(data, provider.providerTypeId),
          onTap: () => _openProvider(provider),
          onDelete: () => _deleteProvider(data, provider),
          onSignOut: _providerUsesAccount(data, provider)
              ? () => _confirmSignOut(
                  data,
                  _authProviderFor(data, provider.providerTypeId),
                )
              : null,
        ),
      if (pending.isNotEmpty) ...<Widget>[
        const _PendingAccountsLabel(),
        for (final provider in pending)
          _PendingAccountRow(
            provider: provider,
            expired: _accountIsExpired(data, provider.providerTypeId),
            onAdd: () => _createProvider(data, account: provider),
            onTap: _accountIsExpired(data, provider.providerTypeId)
                ? () => _openAccountLogin(provider, reauthenticate: true)
                : () => _createProvider(data, account: provider),
            onMenu: () => _openPendingAccountMenu(data, provider),
          ),
      ],
    ];
  }

  /// Accounts that are signed in but have no provider of their own yet.
  ///
  /// They stay in the list so a login is never invisible work, but they are not
  /// a top-level section: an account without a configuration can only become
  /// one thing — a provider.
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

  core.ProviderAuthProviderView? _authProviderFor(
    ModelAiHomeData data,
    String providerTypeId,
  ) {
    for (final item in data.authProviders) {
      if (sharesAccountFlow(item.providerTypeId, providerTypeId)) {
        return item;
      }
    }
    return null;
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

  /// Whether this configured row actually runs on the signed-in account.
  ///
  /// A stored key wins, so a signed-in account of the same type must not be
  /// advertised as the credential in use.
  bool _providerUsesAccount(
    ModelAiHomeData data,
    core.ProviderProfile provider,
  ) {
    return provider.apiKey.trim().isEmpty &&
        !provider.useMultipleApiKeys &&
        _hasAccount(data, provider.providerTypeId, provider.id);
  }

  /// Second-line status for a configured provider, or null when it has none.
  String? _accountStatusLabel(
    ModelAiHomeData data,
    core.ProviderProfile provider,
  ) {
    if (provider.apiKey.trim().isNotEmpty || provider.useMultipleApiKeys) {
      return null;
    }
    final account = accountFor(
      data.accounts,
      provider.providerTypeId,
      provider.id,
    );
    if (account == null || !account.signedIn) {
      return null;
    }
    return account.needsReauthentication ? '登录已过期' : '账号已连接';
  }

  Future<void> _openAccountLogin(
    core.ProviderAuthProviderView provider, {
    String providerId = '',
    bool reauthenticate = false,
  }) async {
    if (provider.providerTypeId == 'OPENAI_CODEX') {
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
      provider: provider,
      providerId: providerId,
      reauthenticate: reauthenticate,
    );
    if (result != null && mounted) {
      _reload();
    }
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
}

/// Quiet footer note: explains where the removed destinations went.
class _FootNote extends StatelessWidget {
  const _FootNote(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: ModelAiPalette.of(context).textTertiary,
          height: 1.5,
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
    final palette = ModelAiPalette.of(context);
    final config = data.currentConfig;
    final summary = data.currentSummary;
    final modelName = config?.modelId ?? data.chatBinding.modelId;
    final providerName = config?.providerName ?? '未选择供应商';
    final providerTypeId = config?.apiProviderTypeId ?? '';
    final configured = modelName.isNotEmpty;
    // The current model is a panel like every other group on the page, not a
    // filled primary block: a saturated card was the only saturated thing left
    // once the rest of the page moved onto the frosted tint.
    final foreground = palette.text;
    final secondary = palette.textSecondary;
    final capabilities = <String>[
      if (summary?.capabilities.directImage == true) '视觉',
      if (summary?.capabilities.toolCall == true) '工具调用',
      if (summary?.capabilities.directAudio == true) '语音',
    ];
    final contextLabel = _formatContext(summary?.context.maxContextLength);
    return OperitGlassSurface(
      color: OperitSurfaceScrim.panelTint(context),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: OperitSurfaceScrim.panelBorder(context)),
      layer: OperitGlassSurfaceLayer.card,
      child: Padding(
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
                      color: palette.inset.withValues(alpha: 0.42),
                      border: Border.all(
                        color: palette.border.withValues(alpha: 0.32),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: ColorFiltered(
                      colorFilter: ColorFilter.mode(secondary, BlendMode.srcIn),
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
                            color: secondary,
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
                          border: Border.all(
                            color: palette.border.withValues(alpha: 0.42),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(ModelAiIcons.sort, size: 13, color: secondary),
                            const SizedBox(width: 5),
                            Text(
                              configured ? '更换' : '设置',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: secondary,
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
                      color: secondary.withValues(alpha: 0.8),
                    ),
                  ),
                ),
                if (contextLabel != null)
                  Text(
                    '$contextLabel 上下文',
                    style: TextStyle(
                      fontSize: 11,
                      letterSpacing: 0.2,
                      color: secondary.withValues(alpha: 0.66),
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
    return OperitGlassSurface(
      color: OperitSurfaceScrim.panelTint(context),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: OperitSurfaceScrim.panelBorder(context)),
      layer: OperitGlassSurfaceLayer.card,
      child: Column(children: rows),
    );
  }
}

/// Hairline row with a bare 18px glyph and an optional trailing value.
class _GroupRow extends StatelessWidget {
  const _GroupRow({
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final String title;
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
    this.accountLabel,
    this.accountWarning = false,
    this.onDelete,
    this.onSignOut,
  });

  final core.ProviderProfile provider;
  final String modelLine;
  final bool isDefault;
  final VoidCallback onTap;

  /// 「账号已连接」/「登录已过期」, or null when this type has no credential.
  final String? accountLabel;
  final bool accountWarning;
  final VoidCallback? onDelete;
  final VoidCallback? onSignOut;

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
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            modelLine,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.3,
                              color: palette.textTertiary,
                            ),
                          ),
                        ),
                        if (accountLabel != null) ...<Widget>[
                          const SizedBox(width: 7),
                          Text(
                            '|',
                            style: TextStyle(
                              fontSize: 10,
                              color: palette.border.withValues(alpha: 0.9),
                            ),
                          ),
                          const SizedBox(width: 7),
                          Container(
                            width: 4,
                            height: 4,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: accountWarning
                                  ? palette.warning
                                  : palette.success,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            accountLabel!,
                            style: TextStyle(
                              fontSize: 10.3,
                              fontWeight: FontWeight.w500,
                              color: accountWarning
                                  ? palette.warning
                                  : palette.success,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              if (onDelete != null || onSignOut != null)
                PopupMenuButton<_ProviderRowAction>(
                  tooltip: '供应商操作',
                  padding: EdgeInsets.zero,
                  position: PopupMenuPosition.under,
                  icon: Icon(
                    ModelAiIcons.more,
                    size: 16,
                    color: palette.textTertiary.withValues(alpha: 0.75),
                  ),
                  onSelected: (action) {
                    switch (action) {
                      case _ProviderRowAction.signOut:
                        onSignOut?.call();
                      case _ProviderRowAction.delete:
                        onDelete?.call();
                    }
                  },
                  itemBuilder: (context) =>
                      <PopupMenuEntry<_ProviderRowAction>>[
                        if (onSignOut != null)
                          PopupMenuItem<_ProviderRowAction>(
                            value: _ProviderRowAction.signOut,
                            height: 40,
                            child: const Text(
                              '退出账号',
                              style: TextStyle(fontSize: 13.5),
                            ),
                          ),
                        if (onDelete != null)
                          PopupMenuItem<_ProviderRowAction>(
                            value: _ProviderRowAction.delete,
                            height: 40,
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  ModelAiIcons.deleteProvider,
                                  size: 16,
                                  color: Theme.of(context).colorScheme.error,
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  '删除供应商',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                ),
              const SizedBox(width: 2),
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

/// Row-level menu actions for one configured provider.
enum _ProviderRowAction { delete, signOut }

/// What the person chose in the connected-but-unconfigured account sheet.
enum _AccountSheetChoice { add, signIn, signOut }

/// Quiet label that separates configured providers from signed-in accounts
/// that still have no provider of their own.
class _PendingAccountsLabel extends StatelessWidget {
  const _PendingAccountsLabel();

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 11, 14, 7),
      child: Row(
        children: <Widget>[
          Text(
            '已登录，还没有配置',
            style: TextStyle(fontSize: 10.5, color: palette.textTertiary),
          ),
          const Spacer(),
          Text(
            '点行即建',
            style: TextStyle(
              fontSize: 10,
              color: palette.textTertiary.withValues(alpha: 0.78),
            ),
          ),
        ],
      ),
    );
  }
}

/// One signed-in account that has nowhere to send a request yet.
///
/// It reads as a provider row because that is the only thing it can become;
/// the trailing menu is what keeps it from being a dead end.
class _PendingAccountRow extends StatelessWidget {
  const _PendingAccountRow({
    required this.provider,
    required this.expired,
    required this.onAdd,
    required this.onTap,
    required this.onMenu,
  });

  final core.ProviderAuthProviderView provider;
  final bool expired;
  final VoidCallback onAdd;
  final VoidCallback onTap;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 54),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
          child: Row(
            children: <Widget>[
              ProviderLogo(
                providerTypeId: provider.providerTypeId,
                fallbackName: provider.displayName,
                size: 29,
                preserveBrandColor: true,
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Text(
                      provider.displayName,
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
                      expired ? '登录已过期 · 需重新登录' : '账号已连接 · 待添加供应商',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.3,
                        color: expired ? palette.warning : palette.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: onAdd,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 34),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  foregroundColor: palette.textSecondary,
                ),
                child: const Text(
                  '添加',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                ),
              ),
              PopupMenuButton<_PendingAccountAction>(
                tooltip: '账号操作',
                padding: EdgeInsets.zero,
                position: PopupMenuPosition.under,
                icon: Icon(
                  ModelAiIcons.more,
                  size: 16,
                  color: palette.textTertiary.withValues(alpha: 0.75),
                ),
                onSelected: (action) {
                  switch (action) {
                    case _PendingAccountAction.add:
                      onAdd();
                    case _PendingAccountAction.signOut:
                      onMenu();
                  }
                },
                itemBuilder: (context) =>
                    <PopupMenuEntry<_PendingAccountAction>>[
                      PopupMenuItem<_PendingAccountAction>(
                        value: _PendingAccountAction.add,
                        height: 40,
                        child: const Text(
                          '去添加供应商',
                          style: TextStyle(fontSize: 13.5),
                        ),
                      ),
                      PopupMenuItem<_PendingAccountAction>(
                        value: _PendingAccountAction.signOut,
                        height: 40,
                        child: Text(
                          '退出登录',
                          style: TextStyle(
                            fontSize: 13.5,
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _PendingAccountAction { add, signOut }

/// One short sheet body: a title, one line of context, optional rows, actions.
///
/// Used for the two account dead ends (pick a provider, no provider yet) so the
/// phrasing never has to compete with a login form.
class _AccountSheet extends StatelessWidget {
  const _AccountSheet({
    required this.title,
    required this.message,
    this.children = const <Widget>[],
    this.actions = const <Widget>[],
  });

  final String title;
  final String message;
  final List<Widget> children;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: Container(
          decoration: BoxDecoration(
            color: palette.background,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: palette.border.withValues(alpha: 0.7)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: palette.text,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                message,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.5,
                  color: palette.textSecondary,
                ),
              ),
              if (children.isNotEmpty) ...<Widget>[
                const SizedBox(height: 14),
                for (final child in children) child,
              ],
              if (actions.isNotEmpty) ...<Widget>[
                const SizedBox(height: 16),
                Row(
                  children: <Widget>[
                    for (var i = 0; i < actions.length; i++) ...<Widget>[
                      if (i > 0) const SizedBox(width: 10),
                      Expanded(child: actions[i]),
                    ],
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// One tappable choice inside [_AccountSheet].
class _AccountSheetRow extends StatelessWidget {
  const _AccountSheetRow({
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.titleColor,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color? titleColor;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: palette.border.withValues(alpha: 0.6)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: titleColor ?? palette.text,
              ),
            ),
            if (subtitle.isNotEmpty) ...<Widget>[
              const SizedBox(height: 3),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.3, color: palette.textTertiary),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Sheet action button; the primary one is filled with the page ink.
class _AccountSheetAction extends StatelessWidget {
  const _AccountSheetAction({
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final String label;
  final VoidCallback onTap;

  /// Destructive actions keep the outline but take the page's error ink.
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    final color = danger ? palette.danger : palette.text;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: Colors.transparent,
          border: Border.all(
            color: danger
                ? palette.danger.withValues(alpha: 0.38)
                : palette.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ),
    );
  }
}
