// ignore_for_file: file_names

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:operit2/core/proxy/generated/CoreProxyClients.g.dart';
import 'package:operit2/core/proxy/generated/CoreProxyModels.g.dart' as core;
import 'package:operit2/ui/components/forms/OperitFieldRow.dart';
import 'package:operit2/ui/components/model_ai/ModelAiIcons.dart';
import 'package:operit2/ui/components/model_ai/ModelAiSurfaces.dart';
import 'package:operit2/ui/features/settings/components/ApiKeyTextField.dart';
import 'package:operit2/ui/features/settings/model/ApiKeyPoolEditor.dart';
import 'package:operit2/ui/features/settings/model/ProviderBalanceService.dart';
import 'package:operit2/ui/features/settings/model/ProviderLogo.dart';
import 'package:operit2/ui/features/settings/model_ai/ProviderAccountTypes.dart';
import 'package:operit2/ui/features/settings/model/CodexLoginDialog.dart';
import 'package:operit2/ui/features/settings/model_ai/ProviderAuthLoginDialog.dart';
import 'package:operit2/ui/theme/OperitInputDecoration.dart';

/// Values returned by the provider editor and written by the caller.
class ModelAiProviderEditResult {
  const ModelAiProviderEditResult({
    required this.name,
    required this.providerTypeId,
    required this.endpoint,
    required this.apiKey,
    required this.useMultipleApiKeys,
    required this.apiKeyPool,
    required this.customHeaders,
    required this.requestLimitPerMinute,
    required this.maxConcurrentRequests,
  });

  final String name;
  final String providerTypeId;
  final String endpoint;
  final String apiKey;
  final bool useMultipleApiKeys;
  final List<core.ApiKeyInfo> apiKeyPool;
  final String customHeaders;
  final int requestLimitPerMinute;
  final int maxConcurrentRequests;
}

/// New full-screen provider editor used by the model and AI module.
///
/// The page reads top-down as one document: the provider type is a compact
/// two-column picker, every text field is a single-line row (label on the left,
/// value on the right) and advanced options collapse into one line so the main
/// action never scrolls out of reach.
class ModelAiProviderEditorPage extends StatefulWidget {
  const ModelAiProviderEditorPage({
    super.key,
    required this.catalogEntries,
    required this.occupiedProviderNames,
    required this.clients,
    this.provider,
    this.prefillProviderTypeId,
    this.prefillEndpoint,
    this.prefillName,
  });

  final List<core.ProviderCatalogEntry> catalogEntries;
  final Set<String> occupiedProviderNames;
  final GeneratedCoreProxyClients clients;
  final core.ProviderProfile? provider;

  /// Seeds the type picker when the editor is opened from a signed-in account
  /// that has no provider yet, so nobody has to re-pick what they just
  /// authorized.
  final String? prefillProviderTypeId;
  final String? prefillEndpoint;
  final String? prefillName;

  static Future<ModelAiProviderEditResult?> show({
    required BuildContext context,
    required List<core.ProviderCatalogEntry> catalogEntries,
    required Set<String> occupiedProviderNames,
    required GeneratedCoreProxyClients clients,
    core.ProviderProfile? provider,
    String? prefillProviderTypeId,
    String? prefillEndpoint,
    String? prefillName,
  }) {
    return Navigator.of(context).push<ModelAiProviderEditResult>(
      MaterialPageRoute<ModelAiProviderEditResult>(
        fullscreenDialog: true,
        builder: (context) => ModelAiProviderEditorPage(
          catalogEntries: catalogEntries,
          occupiedProviderNames: occupiedProviderNames,
          clients: clients,
          provider: provider,
          prefillProviderTypeId: prefillProviderTypeId,
          prefillEndpoint: prefillEndpoint,
          prefillName: prefillName,
        ),
      ),
    );
  }

  @override
  State<ModelAiProviderEditorPage> createState() =>
      _ModelAiProviderEditorPageState();
}

class _ModelAiProviderEditorPageState extends State<ModelAiProviderEditorPage> {
  static const String _codexEndpoint =
      'https://chatgpt.com/backend-api/codex/responses';

  /// Width of the label column shared by every single-line field.
  static const double _labelWidth = 64;

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _endpointController;
  late final TextEditingController _apiKeyController;
  late final TextEditingController _headersController;
  late final TextEditingController _requestLimitController;
  late final TextEditingController _concurrencyController;
  String? _providerTypeId;
  late bool _useKeyPool;
  late List<core.ApiKeyInfo> _keyPool;
  bool _advancedOpen = false;
  bool _showValidation = false;
  bool _balanceLoading = false;
  ProviderBalanceInfo? _balanceInfo;
  bool _authLoading = false;
  String? _signedInAccount;
  core.ProviderAuthStatus? _account;
  List<core.ProviderAuthStatus> _statuses = const <core.ProviderAuthStatus>[];

  /// Which of the two credential sources this configuration uses. The two are
  /// exclusive: choosing an account never leaves an API Key field on screen.
  bool _accountMode = false;
  bool? _pendingAccountMode;
  bool _confirmCredentialSwitch = false;

  @override
  void initState() {
    super.initState();
    final provider = widget.provider;
    _nameController = TextEditingController(
      text: provider?.name ?? widget.prefillName ?? '',
    );
    _endpointController = TextEditingController(text: provider?.endpoint ?? '');
    _apiKeyController = TextEditingController(text: provider?.apiKey ?? '');
    _headersController = TextEditingController(
      text: provider?.customHeaders ?? '{}',
    );
    _requestLimitController = TextEditingController(
      text: (provider?.requestLimitPerMinute ?? 0).toString(),
    );
    _concurrencyController = TextEditingController(
      text: (provider?.maxConcurrentRequests ?? 1).toString(),
    );
    _useKeyPool = provider?.useMultipleApiKeys ?? false;
    _keyPool = List<core.ApiKeyInfo>.of(
      provider?.apiKeyPool ?? const <core.ApiKeyInfo>[],
    );
    _providerTypeId =
        provider?.providerTypeId ??
        widget.prefillProviderTypeId ??
        _fallbackTypeId;
    if (provider == null) {
      final catalog = _catalogFor(_providerTypeId);
      _endpointController.text =
          widget.prefillEndpoint ?? catalog?.defaultEndpoint ?? '';
    } else if (_isCodex) {
      _endpointController.text = _codexEndpoint;
    }
    // An existing configuration with no stored key can only have been running
    // on an account; opening it must show that mode, not a blank key field.
    _accountMode =
        widget.provider != null &&
        !_isCodex &&
        !_isLocal &&
        _accountSupported &&
        _apiKeyController.text.trim().isEmpty &&
        _keyPool.isEmpty;
    // 账号是账号级状态，与这条供应商配置无关；进入页面就必须读一次，
    // 否则已登录的账号永远显示「未登录」并逼着再填一遍 API Key。
    _loadAccountStatus();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _endpointController.dispose();
    _apiKeyController.dispose();
    _headersController.dispose();
    _requestLimitController.dispose();
    _concurrencyController.dispose();
    super.dispose();
  }

  String? get _fallbackTypeId {
    for (final entry in widget.catalogEntries) {
      if (entry.providerTypeId == 'DEEPSEEK') {
        return entry.providerTypeId;
      }
    }
    return widget.catalogEntries.isEmpty
        ? null
        : widget.catalogEntries.first.providerTypeId;
  }

  core.ProviderCatalogEntry? _catalogFor(String? id) {
    if (id == null) {
      return null;
    }
    for (final entry in widget.catalogEntries) {
      if (entry.providerTypeId == id) {
        return entry;
      }
    }
    return null;
  }

  core.ProviderCatalogEntry? get _catalog => _catalogFor(_providerTypeId);

  bool get _isCodex => _providerTypeId == 'OPENAI_CODEX';
  bool get _isLocal => _providerTypeId == 'LOCAL_MODEL';

  bool get _accountSupported =>
      _providerTypeId != null &&
      (const <String>{
            'ANTHROPIC',
            'ANTHROPIC_GENERIC',
            'ANTHROPIC_CLAUDE',
            'MOONSHOT',
            'XAI',
            'OPENROUTER',
          }.contains(_providerTypeId) ||
          _isCodex);

  void _selectProviderType(String providerTypeId) {
    if (providerTypeId == _providerTypeId) {
      return;
    }
    final catalog = _catalogFor(providerTypeId);
    setState(() {
      _providerTypeId = providerTypeId;
      _endpointController.text = providerTypeId == 'OPENAI_CODEX'
          ? _codexEndpoint
          : catalog?.defaultEndpoint ?? '';
      _useKeyPool = false;
      _account = null;
    });
    _loadAccountStatus();
  }

  Future<void> _loadAccountStatus() async {
    final providerTypeId = _providerTypeId;
    if (providerTypeId == null) {
      return;
    }
    try {
      final statuses = await widget.clients.servicesProviderAuthService
          .statuses();
      if (!mounted || _providerTypeId != providerTypeId) {
        return;
      }
      final ownerId = widget.provider?.id ?? '';
      core.ProviderAuthStatus? found;
      core.ProviderAuthStatus? unowned;
      for (final item in statuses) {
        if (!sharesAccountFlow(item.providerTypeId, providerTypeId)) {
          continue;
        }
        if (item.providerId == ownerId) {
          found = item;
          break;
        }
        if (item.providerId.isEmpty) {
          unowned ??= item;
        }
      }
      found ??= unowned;
      setState(() {
        _statuses = statuses;
        _account = found;
        if (found != null && found.signedIn && !found.needsReauthentication) {
          _signedInAccount ??= found.email.isEmpty ? '已登录' : found.email;
        }
      });
    } catch (_) {
      // 读不到状态就保持「未登录」，不影响手动填 Key 的路径。
    }
  }

  Future<void> _logoutAccount() async {
    final providerTypeId = _accountSupported
        ? _providerTypeId
        : _accountTypeForEndpoint(_endpointController.text);
    if (providerTypeId == null || _authLoading) {
      return;
    }
    setState(() => _authLoading = true);
    try {
      await widget.clients.servicesProviderAuthService.logout(
        providerTypeId: accountProviderTypeId(providerTypeId),
        providerId: widget.provider?.id ?? '',
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _account = null;
        _signedInAccount = null;
      });
      await _loadAccountStatus();
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('已退出该账号，授权凭据已清除')));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('退出登录失败：$error')));
      }
    } finally {
      if (mounted) {
        setState(() => _authLoading = false);
      }
    }
  }

  /// 这条配置目前是否靠账号凭据就能发起请求（不需要 API Key）。
  bool get _usesAccountCredential {
    if (_isCodex || _isLocal) {
      return false;
    }
    final account = _linkedAccount;
    return account != null &&
        account.signedIn &&
        !account.needsReauthentication;
  }

  /// 配置类型本身支持账号时用自己那份；兼容端点按域名认领对应账号。
  core.ProviderAuthStatus? get _linkedAccount {
    if (_accountSupported) {
      return _account;
    }
    final type = _accountTypeForEndpoint(_endpointController.text);
    if (type == null) {
      return null;
    }
    for (final item in _statuses) {
      if (sharesAccountFlow(item.providerTypeId, type)) {
        return item;
      }
    }
    return null;
  }

  static String? _accountTypeForEndpoint(String endpoint) {
    final value = endpoint.toLowerCase();
    if (value.contains('api.x.ai')) {
      return 'XAI';
    }
    if (value.contains('openrouter.ai')) {
      return 'OPENROUTER';
    }
    if (value.contains('api.moonshot') || value.contains('api.kimi.com')) {
      return 'MOONSHOT';
    }
    return null;
  }

  /// Official endpoints used while an account is the credential source.
  ///
  /// The catalog supplies these for every shipped type; the map only covers
  /// generic entries whose catalog default is empty.
  static const Map<String, String> _accountEndpoints = <String, String>{
    'XAI': 'https://api.x.ai/v1',
    'OPENROUTER': 'https://openrouter.ai/api/v1',
    'MOONSHOT': 'https://api.moonshot.cn/v1',
    'ANTHROPIC': 'https://api.anthropic.com/v1',
    'ANTHROPIC_GENERIC': 'https://api.anthropic.com/v1',
    'ANTHROPIC_CLAUDE': 'https://api.anthropic.com/v1',
  };

  String? get _accountEndpoint {
    final catalogDefault = _catalog?.defaultEndpoint.trim() ?? '';
    if (catalogDefault.isNotEmpty) {
      return catalogDefault;
    }
    return _accountEndpoints[_providerTypeId];
  }

  bool get _accountSignedIn {
    final account = _linkedAccount;
    return account != null &&
        account.signedIn &&
        !account.needsReauthentication;
  }

  String get _accountDisplayName => _catalog?.displayName ?? '账号';

  void _selectCredentialMode(bool account) {
    if (account == _accountMode) {
      return;
    }
    final hasLocalKey =
        _apiKeyController.text.trim().isNotEmpty || _keyPool.isNotEmpty;
    final wouldClear = account
        ? hasLocalKey
        : (_linkedAccount?.signedIn ?? false);
    if (widget.provider != null && wouldClear) {
      setState(() {
        _pendingAccountMode = account;
        _confirmCredentialSwitch = true;
      });
      return;
    }
    _applyCredentialMode(account);
  }

  /// Applies the chosen mode and removes the credential the other mode owned.
  void _applyCredentialMode(bool account) {
    final hadAccount = _linkedAccount?.signedIn ?? false;
    setState(() {
      _accountMode = account;
      _pendingAccountMode = null;
      _confirmCredentialSwitch = false;
      _useKeyPool = false;
      _balanceInfo = null;
      if (account) {
        _apiKeyController.clear();
        _keyPool = <core.ApiKeyInfo>[];
        final endpoint = _accountEndpoint;
        if (endpoint != null && endpoint.isNotEmpty) {
          _endpointController.text = endpoint;
        }
      } else {
        _endpointController.text = _catalog?.defaultEndpoint ?? '';
      }
    });
    _formKey.currentState?.reset();
    if (!account && hadAccount) {
      // Switching to a key signs the account out of this machine, so a later
      // request cannot silently keep using the account it was told to drop.
      _logoutAccount();
    }
  }

  Widget _credentialModeSwitch(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return Container(
      height: 38,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: palette.inset,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _credentialSegment(
              context,
              label: 'API Key',
              selected: !_accountMode,
              onTap: () => _selectCredentialMode(false),
            ),
          ),
          const SizedBox(width: 3),
          Expanded(
            child: _credentialSegment(
              context,
              label: '账号登录',
              selected: _accountMode,
              onTap: () => _selectCredentialMode(true),
            ),
          ),
        ],
      ),
    );
  }

  Widget _credentialSegment(
    BuildContext context, {
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final palette = ModelAiPalette.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? palette.background : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected ? palette.border : Colors.transparent,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.2,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              color: selected ? palette.text : palette.textTertiary,
            ),
          ),
        ),
      ),
    );
  }

  String _accountExpiryLabel() {
    final expires = _linkedAccount?.expiresAtMillis ?? 0;
    if (expires <= 0) {
      return '长期有效';
    }
    final date = DateTime.fromMillisecondsSinceEpoch(expires);
    return '${date.month} 月 ${date.day} 日到期';
  }

  Future<void> _openAccountAuth() async {
    final providerTypeId = _providerTypeId;
    if (providerTypeId == null || _authLoading) {
      return;
    }
    setState(() => _authLoading = true);
    try {
      final providers = await widget.clients.servicesProviderAuthService
          .providers();
      core.ProviderAuthProviderView? account;
      for (final item in providers) {
        if (sharesAccountFlow(item.providerTypeId, providerTypeId)) {
          account = item;
          break;
        }
      }
      if (account == null) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('该供应商暂不支持账号授权')));
        }
        return;
      }
      if (!mounted) {
        return;
      }
      setState(() => _authLoading = false);
      if (account.providerTypeId == 'OPENAI_CODEX') {
        // Codex needs its own listener on the fixed 1455 callback and its
        // login has to land on this provider instance.
        final codexResult = await showCodexLoginDialog(
          context: context,
          clients: widget.clients,
          providerId: widget.provider?.id ?? '',
        );
        if (codexResult != null && mounted) {
          setState(() => _signedInAccount = codexResult.email);
        }
        await _loadAccountStatus();
        return;
      }
      final result = await showProviderAuthLoginDialog(
        context: context,
        clients: widget.clients,
        provider: account,
        providerId: widget.provider?.id ?? '',
        reauthenticate: _account?.needsReauthentication ?? false,
      );
      if (result != null && mounted) {
        setState(() => _signedInAccount = result.email);
      }
      await _loadAccountStatus();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('账号授权失败：$error')));
      }
    } finally {
      if (mounted) {
        setState(() => _authLoading = false);
      }
    }
  }

  Future<void> _fetchBalance() async {
    if (_accountMode) {
      // An account has subscription usage, not a console balance.
      return;
    }
    final providerTypeId = _providerTypeId;
    if (providerTypeId == null || _balanceLoading) {
      return;
    }
    final apiKey = _useKeyPool && _keyPool.isNotEmpty
        ? _keyPool.first.key
        : _apiKeyController.text;
    if (apiKey.trim().isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('先填写 API Key，再查询余额')));
      return;
    }
    setState(() {
      _balanceLoading = true;
      _balanceInfo = null;
    });
    try {
      final info = await ProviderBalanceService.instance.fetchBalance(
        providerTypeId: providerTypeId,
        apiKey: apiKey,
        endpoint: _endpointController.text.trim().isEmpty
            ? null
            : _endpointController.text.trim(),
      );
      if (mounted) {
        setState(() => _balanceInfo = info);
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _balanceInfo = ProviderBalanceInfo(
            success: false,
            error: '$error',
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _balanceLoading = false);
      }
    }
  }

  void _save() {
    if (_providerTypeId == null) {
      setState(() => _showValidation = true);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('请先选择供应商类型')));
      return;
    }
    setState(() => _showValidation = true);
    final formValid = _formKey.currentState?.validate() ?? false;
    if (!formValid) {
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    final requestLimit = int.tryParse(_requestLimitController.text.trim()) ?? 0;
    final concurrency = int.tryParse(_concurrencyController.text.trim()) ?? 1;
    Navigator.of(context).pop(
      ModelAiProviderEditResult(
        name: _nameController.text.trim(),
        providerTypeId: _providerTypeId!,
        endpoint: _isCodex
            ? _codexEndpoint
            : _isLocal
            ? ''
            : _endpointController.text.trim(),
        apiKey: _accountMode ? '' : _apiKeyController.text,
        useMultipleApiKeys:
            !_isCodex && !_isLocal && !_accountMode && _useKeyPool,
        apiKeyPool: _accountMode ? const <core.ApiKeyInfo>[] : _keyPool,
        customHeaders: _headersController.text.trim().isEmpty
            ? '{}'
            : _headersController.text.trim(),
        requestLimitPerMinute: requestLimit < 0 ? 0 : requestLimit,
        maxConcurrentRequests: concurrency < 1 ? 1 : concurrency,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.provider != null;
    return ModelAiPageScaffold(
      title: editing ? '编辑供应商' : '添加供应商',
      bottomNavigationBar: ModelAiBottomBar(
        hint: _accountMode && !_accountSignedIn
            ? '完成账号登录后即可添加。'
            : editing
            ? '保存后立即应用新的连接参数；已有模型配置不会丢失。'
            : '凭据只保存在本机，添加后可继续管理模型。',
        child: ModelAiPrimaryAction(
          label: editing ? '保存修改' : '添加供应商',
          onPressed: _accountMode && !_accountSignedIn ? null : _save,
        ),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Form(
              key: _formKey,
              autovalidateMode: _showValidation
                  ? AutovalidateMode.onUserInteraction
                  : AutovalidateMode.disabled,
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(
                  ModelAiMetrics.pagePadding,
                  4,
                  ModelAiMetrics.pagePadding,
                  28,
                ),
                children: <Widget>[
                  _sectionLabel(context, '供应商类型'),
                  _typeGrid(context),
                  const SizedBox(height: 22),
                  _sectionLabel(context, '基本信息'),
                  _groupCard(
                    context,
                    children: <Widget>[
                      _inputRow(
                        context,
                        label: '配置名称',
                        controller: _nameController,
                        hint: '例如：DeepSeek 官方',
                        validator: (value) {
                          final name = value?.trim() ?? '';
                          if (name.isEmpty) {
                            return '请填写配置名称';
                          }
                          if (widget.occupiedProviderNames.contains(name)) {
                            return '该名称已被其他供应商使用';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 8),
                      if (!_accountMode) ...<Widget>[
                        _inputRow(
                          context,
                          label: 'API 地址',
                          controller: _endpointController,
                          hint: 'https://api.example.com/v1',
                          keyboardType: TextInputType.url,
                          monospace: true,
                          readOnly: _isCodex || _isLocal,
                          validator: (value) {
                            if (_isLocal) {
                              return null;
                            }
                            final endpoint = value?.trim() ?? '';
                            if (endpoint.isEmpty) {
                              return '请填写 API 地址';
                            }
                            if (!endpoint.startsWith('http://') &&
                                !endpoint.startsWith('https://')) {
                              return '地址需要以 http:// 或 https:// 开头';
                            }
                            return null;
                          },
                          inputFormatters: <TextInputFormatter>[
                            FilteringTextInputFormatter.deny(RegExp(r'\s')),
                          ],
                        ),
                        if (_catalog != null &&
                            _catalog!.endpointOptions.isNotEmpty &&
                            !_isCodex) ...<Widget>[
                          const SizedBox(height: 10),
                          _endpointChoices(context, _catalog!),
                        ],
                      ],
                    ],
                  ),
                  const SizedBox(height: 22),
                  _sectionLabel(context, '凭据'),
                  _credentialCard(context),
                  const SizedBox(height: 22),
                  _sectionLabel(context, '高级'),
                  _advancedCard(context),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionLabel(BuildContext context, String text) {
    final palette = ModelAiPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: palette.textSecondary,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
      ),
    );
  }

  Widget _groupCard(BuildContext context, {required List<Widget> children}) {
    return ModelAiSection(
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }

  Widget _typeGrid(BuildContext context) {
    final entries = widget.catalogEntries;
    if (entries.isEmpty) {
      return const SizedBox.shrink();
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 10.0;
        final width = (constraints.maxWidth - spacing) / 2;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: <Widget>[
            for (final entry in entries)
              SizedBox(
                width: width < 120 ? 120 : width,
                height: 58,
                child: _typeTile(context, entry),
              ),
          ],
        );
      },
    );
  }

  Widget _typeTile(BuildContext context, core.ProviderCatalogEntry entry) {
    final palette = ModelAiPalette.of(context);
    final selected = entry.providerTypeId == _providerTypeId;
    final brandColor = !providerLogoUsesSurfaceColor(entry.providerTypeId);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _selectProviderType(entry.providerTypeId),
        child: Ink(
          decoration: BoxDecoration(
            color: selected
                ? palette.background
                : palette.inset.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? palette.accent : Colors.transparent,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: <Widget>[
                ProviderLogo(
                  providerTypeId: entry.providerTypeId,
                  fallbackName: entry.displayName,
                  size: 20,
                  showBackdrop: false,
                  preserveBrandColor: brandColor,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        entry.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: palette.text,
                          fontSize: 12.6,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                          letterSpacing: -0.1,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _typeMeta(entry),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: palette.textTertiary,
                          fontSize: 10,
                          height: 1.1,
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
    );
  }

  String _typeMeta(core.ProviderCatalogEntry entry) {
    if (entry.models.isNotEmpty) {
      return '${entry.models.length} 个模型';
    }
    if (entry.providerTypeId == 'LOCAL_MODEL') {
      return '无需凭据';
    }
    return '兼容端点';
  }

  Widget _credentialCard(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    if (_isLocal) {
      return _groupCard(
        context,
        children: <Widget>[
          _hint(context, ModelAiIcons.model, '本地模型直接连接设备上的推理服务，不需要 API Key。'),
        ],
      );
    }
    if (_isCodex) {
      return _groupCard(
        context,
        children: <Widget>[
          _hint(context, ModelAiIcons.account, 'Codex 使用订阅账号授权，无需填写 API Key。'),
          const SizedBox(height: 6),
          _rowDivider(context),
          _actionRow(
            context,
            title: '使用账号授权',
            value: _accountValue(),
            valueColor: _account?.needsReauthentication == true
                ? palette.danger
                : null,
            busy: _authLoading,
            onTap: _openAccountAuth,
          ),
          if (_usesAccountCredential) ...<Widget>[
            _rowDivider(context),
            _actionRow(
              context,
              title: '退出登录',
              value: '清除本机凭据',
              busy: _authLoading,
              onTap: _logoutAccount,
            ),
          ],
        ],
      );
    }
    final children = <Widget>[];
    if (_accountSupported) {
      children.add(_credentialModeSwitch(context));
      children.add(_rowDivider(context));
      final pending = _pendingAccountMode;
      if (_confirmCredentialSwitch && pending != null) {
        children.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 10, 0, 4),
            child: ModelAiInlineConfirm(
              title: pending ? '切换为账号登录？' : '切换为 API Key？',
              message: pending
                  ? '会清除本机保存的 API Key，这条供应商改用账号凭据；模型与其它设置不受影响。'
                  : '会退出该账号在本机的登录，这条供应商改用 API Key；模型与其它设置不受影响。',
              confirmLabel: '切换',
              onCancel: () => setState(() {
                _confirmCredentialSwitch = false;
                _pendingAccountMode = null;
              }),
              onConfirm: () => _applyCredentialMode(pending),
            ),
          ),
        );
        return _groupCard(context, children: children);
      }
    }
    if (_accountMode) {
      children.addAll(_accountCredentialRows(context));
      return _groupCard(context, children: children);
    }
    if (_useKeyPool) {
      children.add(
        _hint(context, ModelAiIcons.apiKey, 'Key 池已启用，可在下方高级设置中管理多个密钥。'),
      );
    } else {
      children.add(
        _inputRow(
          context,
          label: 'API Key',
          controller: _apiKeyController,
          hint: 'sk-…',
          apiKey: true,
          key: ValueKey<String?>('credential-key-${_providerTypeId ?? ''}'),
          validator: (value) {
            if ((value ?? '').trim().isNotEmpty) {
              return null;
            }
            return '请填写 API Key，或改用账号登录';
          },
        ),
      );
    }
    children.add(_rowDivider(context));
    children.add(
      _actionRow(
        context,
        title: '查询余额',
        value: _balanceLoading
            ? '查询中…'
            : _balanceInfo == null
            ? '未查询'
            : _balanceInfo!.success
            ? (_balanceInfo!.balanceText ?? '已返回')
            : '查询失败',
        valueColor: _balanceInfo != null && !_balanceInfo!.success
            ? palette.danger
            : null,
        busy: _balanceLoading,
        onTap: _fetchBalance,
      ),
    );
    if (_balanceInfo != null) {
      children.add(const SizedBox(height: 8));
      children.add(_balanceResult(context));
    }
    return _groupCard(context, children: children);
  }

  /// Rows shown while the account is the only credential source.
  List<Widget> _accountCredentialRows(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    final account = _linkedAccount;
    final signedIn = _accountSignedIn;
    return <Widget>[
      _actionRow(
        context,
        title: signedIn ? '使用账号授权' : '登录 $_accountDisplayName',
        value: _accountValue(),
        valueColor: account?.needsReauthentication == true
            ? palette.danger
            : null,
        busy: _authLoading,
        onTap: _openAccountAuth,
      ),
      if (signedIn) ...<Widget>[
        _rowDivider(context),
        _actionRow(context, title: '登录有效期', value: _accountExpiryLabel()),
        _rowDivider(context),
        _actionRow(
          context,
          title: '退出登录',
          value: '清除本机凭据',
          busy: _authLoading,
          onTap: _logoutAccount,
        ),
      ],
      _rowDivider(context),
      _inputRow(
        context,
        label: '接口地址',
        controller: _endpointController,
        monospace: true,
        readOnly: true,
      ),
      _hint(
        context,
        ModelAiIcons.apiKey,
        '账号模式使用官方端点，不可修改；换回 API Key 才恢复自定义地址。',
      ),
    ];
  }

  String _accountValue() {
    final account = _linkedAccount;
    if (account == null) {
      return _accountSupported ? '未登录' : '不支持';
    }
    if (!account.signedIn) {
      return '未登录';
    }
    if (account.needsReauthentication) {
      return '登录已过期';
    }
    return account.email.isEmpty ? '已登录' : account.email;
  }

  Widget _balanceResult(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    final info = _balanceInfo!;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: palette.inset.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            info.success ? info.title ?? '账户余额' : '查询失败',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: info.success ? palette.text : palette.danger,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            info.success
                ? <String?>[info.balanceText, info.usageText, info.details]
                      .whereType<String>()
                      .where((e) => e.trim().isNotEmpty)
                      .join(' · ')
                : info.error ?? '未返回余额信息',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: palette.textSecondary,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _advancedCard(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return ModelAiSection(
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => setState(() => _advancedOpen = !_advancedOpen),
              child: SizedBox(
                height: 44,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          '高级设置',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: palette.text,
                                fontSize: 12.8,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '请求头 · 限流 · Key 池',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: palette.textTertiary,
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(width: 2),
                      // Same glyph in both states, rotated when open, so the
                      // row keeps one optical weight instead of swapping icons.
                      AnimatedRotation(
                        turns: _advancedOpen ? 0.25 : 0,
                        duration: const Duration(milliseconds: 180),
                        curve: Curves.easeOutCubic,
                        child: Icon(
                          ModelAiIcons.chevron,
                          size: 16,
                          color: palette.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _advancedOpen
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(0, 10, 0, 2),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _rowDivider(context),
                        const SizedBox(height: 12),
                        _advancedLabel(
                          context,
                          title: '自定义请求头',
                          subtitle: '可选 · JSON 对象',
                        ),
                        const SizedBox(height: 8),
                        _textArea(
                          context,
                          label: '请求头',
                          controller: _headersController,
                          hint: '{"X-Org": "operit"}',
                          helperText: '留空表示不添加',
                          validator: _jsonValidator,
                        ),
                        const SizedBox(height: 16),
                        _advancedLabel(
                          context,
                          title: '请求限制',
                          subtitle: '避免触发供应商的频率限制',
                        ),
                        const SizedBox(height: 8),
                        _limitRow(
                          context,
                          label: '每分钟请求上限',
                          description: '0 表示不限制',
                          controller: _requestLimitController,
                          min: 0,
                          max: 600,
                          step: 10,
                          suffix: '次/分',
                        ),
                        const SizedBox(height: 8),
                        _limitRow(
                          context,
                          label: '最大并发',
                          description: '同时进行的请求数',
                          controller: _concurrencyController,
                          min: 1,
                          max: 16,
                          step: 1,
                          suffix: '个',
                        ),
                        if (!_isCodex && !_isLocal) ...<Widget>[
                          const SizedBox(height: 16),
                          ApiKeyPoolEditor(
                            singleKey: _apiKeyController.text,
                            onResetHealth: widget.provider == null
                                ? null
                                : () => widget
                                      .clients
                                      .preferencesModelConfigManager
                                      .clearProviderApiKeyFailures(
                                        providerId: widget.provider!.id,
                                      ),
                            enabled: _useKeyPool,
                            entries: _keyPool,
                            onEnabledChanged: (value) =>
                                setState(() => _useKeyPool = value),
                            onChanged: (entries) =>
                                setState(() => _keyPool = entries),
                            onTestingChanged: (_) {},
                            onTestEntry:
                                widget.provider?.models.isNotEmpty == true
                                ? (entry) => widget.clients.application
                                      .testProviderApiKey(
                                        provider: core.ProviderProfile(
                                          id: widget.provider!.id,
                                          name: _nameController.text.trim(),
                                          providerTypeId: _providerTypeId!,
                                          providerType:
                                              core.ApiProviderType.fromJson(
                                                _providerTypeId!,
                                              ),
                                          endpoint: _endpointController.text
                                              .trim(),
                                          apiKey: _apiKeyController.text,
                                          useMultipleApiKeys: _useKeyPool,
                                          apiKeyPool: _keyPool,
                                          currentKeyIndex:
                                              widget.provider!.currentKeyIndex,
                                          keyRotationMode:
                                              widget.provider!.keyRotationMode,
                                          customHeaders:
                                              _headersController.text,
                                          requestLimitPerMinute:
                                              int.tryParse(
                                                _requestLimitController.text
                                                    .trim(),
                                              ) ??
                                              0,
                                          maxConcurrentRequests:
                                              int.tryParse(
                                                _concurrencyController.text
                                                    .trim(),
                                              ) ??
                                              1,
                                          models: widget.provider!.models,
                                        ),
                                        keyId: entry.id,
                                      )
                                : null,
                          ),
                        ],
                      ],
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }

  Widget _rowDivider(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return Divider(
      height: 1,
      thickness: 1,
      color: palette.border.withValues(alpha: 0.35),
    );
  }

  Widget _actionRow(
    BuildContext context, {
    required String title,
    String? value,
    Color? valueColor,
    bool busy = false,
    VoidCallback? onTap,
  }) {
    final palette = ModelAiPalette.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: busy ? null : onTap,
        child: SizedBox(
          height: 44,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              children: <Widget>[
                Text(
                  title,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: palette.text,
                    fontSize: 12.8,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const Spacer(),
                if (busy)
                  SizedBox(
                    width: 13,
                    height: 13,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.8,
                      color: palette.textTertiary,
                    ),
                  )
                else if (value != null)
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 170),
                    child: Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: valueColor ?? palette.textTertiary,
                        fontSize: 11.4,
                      ),
                    ),
                  ),
                const SizedBox(width: 4),
                Icon(
                  ModelAiIcons.chevron,
                  size: 16,
                  color: palette.textTertiary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The shared settings field shell, tinted with this page's palette.
  ///
  /// The frame itself now lives in [OperitFieldRow]; only the colours are local
  /// so the provider editor keeps its accent without a second implementation.
  Widget _fieldRow({
    required String label,
    required Widget child,
    required double labelWidth,
    String? errorText,
    String? helperText,
    bool multiLine = false,
  }) {
    final palette = ModelAiPalette.of(context);
    return OperitFieldRow(
      label: label,
      labelWidth: labelWidth,
      errorText: errorText,
      helperText: helperText,
      multiLine: multiLine,
      accentColor: palette.accent,
      borderColor: palette.border.withValues(alpha: 0.5),
      labelColor: palette.textTertiary,
      errorColor: palette.danger,
      child: child,
    );
  }

  Widget _inputRow(
    BuildContext context, {
    required String label,
    TextEditingController? controller,
    String? hint,
    bool readOnly = false,
    bool monospace = false,
    bool apiKey = false,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    List<TextInputFormatter>? inputFormatters,
    Key? key,
  }) {
    return FormField<String>(
      key: key,
      initialValue: controller?.text ?? '',
      validator: (value) => validator?.call(controller?.text ?? value),
      builder: (field) {
        final Widget child = apiKey
            ? ApiKeyTextField(
                controller: controller!,
                labelText: '',
                decoration: operitSettingsFieldDecoration(hint: hint),
                onFocusChange: (_) => field.didChange(controller.text),
              )
            : _InlineField(
                controller: controller!,
                hint: hint,
                readOnly: readOnly,
                monospace: monospace,
                keyboardType: keyboardType,
                inputFormatters: inputFormatters,
                onChanged: field.didChange,
              );
        return _fieldRow(
          label: label,
          labelWidth: _labelWidth,
          errorText: field.errorText,
          child: child,
        );
      },
    );
  }

  Widget _textArea(
    BuildContext context, {
    required String label,
    required TextEditingController controller,
    String? hint,
    String? helperText,
    String? Function(String?)? validator,
  }) {
    return FormField<String>(
      initialValue: controller.text,
      validator: (value) => validator?.call(controller.text),
      builder: (field) {
        return _fieldRow(
          label: label,
          labelWidth: _labelWidth,
          errorText: field.errorText,
          multiLine: true,
          helperText: helperText,
          child: _InlineField(
            controller: controller,
            hint: hint,
            maxLines: 3,
            monospace: true,
            onChanged: field.didChange,
          ),
        );
      },
    );
  }

  Widget _endpointChoices(
    BuildContext context,
    core.ProviderCatalogEntry catalog,
  ) {
    final palette = ModelAiPalette.of(context);
    final current = _endpointController.text.trim();
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: <Widget>[
        for (final option in catalog.endpointOptions)
          ChoiceChip(
            selected: option.endpoint == current,
            showCheckmark: false,
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            label: Text(
              option.label.isEmpty ? option.endpoint : option.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: option.endpoint == current
                    ? palette.accent
                    : palette.textSecondary,
                fontSize: 10.5,
              ),
            ),
            backgroundColor: palette.inset.withValues(alpha: 0.45),
            selectedColor: palette.accentTint,
            side: BorderSide(
              color: option.endpoint == current
                  ? palette.accent.withValues(alpha: 0.35)
                  : palette.border.withValues(alpha: 0.4),
            ),
            onSelected: (_) => setState(() {
              _endpointController.text = option.endpoint;
            }),
          ),
      ],
    );
  }

  Widget _advancedLabel(
    BuildContext context, {
    required String title,
    required String subtitle,
  }) {
    final palette = ModelAiPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          title,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: palette.text,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: palette.textTertiary,
            height: 1.4,
          ),
        ),
      ],
    );
  }

  Widget _limitRow(
    BuildContext context, {
    required String label,
    required String description,
    required TextEditingController controller,
    required int min,
    required int max,
    required int step,
    required String suffix,
  }) {
    final palette = ModelAiPalette.of(context);
    final value = int.tryParse(controller.text.trim()) ?? min;
    final isUnlimited = min == 0 && value == 0;
    void apply(int next) {
      controller.text = next.clamp(min, max).toString();
      setState(() {});
    }

    Widget stepButton(IconData icon, VoidCallback? onPressed) {
      return IconButton(
        onPressed: onPressed,
        icon: Icon(icon, size: 17),
        color: palette.textSecondary,
        disabledColor: palette.textTertiary.withValues(alpha: 0.35),
        padding: EdgeInsets.zero,
        visualDensity: VisualDensity.compact,
        constraints: const BoxConstraints.tightFor(width: 34, height: 36),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: palette.inset.withValues(alpha: 0.38),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: palette.text,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: palette.textTertiary,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            height: 34,
            decoration: BoxDecoration(
              color: palette.background.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                stepButton(
                  ModelAiIcons.minus,
                  isUnlimited || value <= min
                      ? null
                      : () => apply(value - step),
                ),
                SizedBox(
                  width: 58,
                  child: Text(
                    isUnlimited ? '不限' : '$value$suffix',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: palette.text,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                stepButton(
                  ModelAiIcons.add,
                  value >= max
                      ? null
                      : () => apply(isUnlimited ? step : value + step),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _hint(BuildContext context, IconData icon, String text) {
    final palette = ModelAiPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 15, color: palette.textTertiary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: palette.textSecondary,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String? _jsonValidator(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) {
      return null;
    }
    try {
      final decoded = jsonDecode(text.startsWith('{') ? text : '{$text}');
      if (decoded is! Map) {
        return '请求头需要是 JSON 对象';
      }
      return null;
    } catch (_) {
      return '请求头格式不正确';
    }
  }
}

/// Borderless input used inside [OperitFieldRow].
class _InlineField extends StatelessWidget {
  const _InlineField({
    required this.controller,
    required this.onChanged,
    this.hint,
    this.readOnly = false,
    this.monospace = false,
    this.maxLines = 1,
    this.keyboardType,
    this.inputFormatters,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final String? hint;
  final bool readOnly;
  final bool monospace;
  final int maxLines;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return TextField(
      controller: controller,
      readOnly: readOnly,
      maxLines: maxLines,
      onChanged: onChanged,
      cursorColor: palette.accent,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: readOnly ? palette.textSecondary : palette.text,
        fontSize: 12.8,
        height: 1.35,
        fontFamily: monospace ? 'monospace' : null,
      ),
      keyboardType:
          keyboardType ?? (maxLines > 1 ? TextInputType.multiline : null),
      inputFormatters: inputFormatters,
      decoration: operitBorderlessInput(
        InputDecoration(
          isDense: true,
          // The surrounding shell already paints the field surface; the global
          // theme fill would add a second, lighter box inside it.
          filled: false,
          hintText: hint,
          hintStyle: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: palette.textTertiary,
            fontSize: 12.8,
          ),
          hintMaxLines: 1,
          contentPadding: EdgeInsets.zero,
        ),
      ),
    );
  }
}
