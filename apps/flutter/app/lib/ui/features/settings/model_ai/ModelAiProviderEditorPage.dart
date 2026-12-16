// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:operit2/core/proxy/generated/CoreProxyClients.g.dart';
import 'package:operit2/core/proxy/generated/CoreProxyModels.g.dart' as core;
import 'package:operit2/ui/components/model_ai/ModelAiSheetChrome.dart';
import 'package:operit2/ui/components/model_ai/ModelAiSurfaces.dart';
import 'package:operit2/ui/features/settings/model/ApiKeyPoolEditor.dart';
import 'package:operit2/ui/features/settings/model/CodexLoginDialog.dart';
import 'package:operit2/ui/features/settings/model/ProviderLogo.dart';
import 'package:operit2/ui/features/settings/model_ai/ProviderAccountTypes.dart';
import 'package:operit2/ui/features/settings/model_ai/ProviderAuthLoginDialog.dart';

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
    this.customIconRef,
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
  final String? customIconRef;
}

class _PlatformPreset {
  const _PlatformPreset({
    required this.label,
    required this.logoTypeId,
    required this.candidateTypeIds,
    required this.defaultEndpoint,
    this.isCustom = false,
  });

  final String label;
  final String logoTypeId;
  final List<String> candidateTypeIds;
  final String defaultEndpoint;
  final bool isCustom;
}

/// Full-screen Add / Edit Provider page matching the redesigned layout.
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
  static const List<_PlatformPreset> _presets = <_PlatformPreset>[
    _PlatformPreset(
      label: 'OpenAI',
      logoTypeId: 'OPENAI',
      candidateTypeIds: <String>['OPENAI', 'OPENAI_RESPONSES'],
      defaultEndpoint: 'https://api.openai.com/v1',
    ),
    _PlatformPreset(
      label: 'Claude',
      logoTypeId: 'ANTHROPIC',
      candidateTypeIds: <String>['ANTHROPIC', 'ANTHROPIC_CLAUDE'],
      defaultEndpoint: 'https://api.anthropic.com/v1',
    ),
    _PlatformPreset(
      label: 'Gemini',
      logoTypeId: 'GOOGLE',
      candidateTypeIds: <String>['GOOGLE', 'GEMINI_GENERIC'],
      defaultEndpoint: 'https://generativelanguage.googleapis.com/v1beta',
    ),
    _PlatformPreset(
      label: 'DeepSeek',
      logoTypeId: 'DEEPSEEK',
      candidateTypeIds: <String>['DEEPSEEK'],
      defaultEndpoint: 'https://api.deepseek.com/v1',
    ),
    _PlatformPreset(
      label: 'OpenRouter',
      logoTypeId: 'OPENROUTER',
      candidateTypeIds: <String>['OPENROUTER'],
      defaultEndpoint: 'https://openrouter.ai/api/v1',
    ),
    _PlatformPreset(
      label: '自定义端点',
      logoTypeId: 'OPENAI_GENERIC',
      candidateTypeIds: <String>[
        'OPENAI_GENERIC',
        'OPENAI_RESPONSES_GENERIC',
        'ANTHROPIC_GENERIC',
        'GEMINI_GENERIC',
      ],
      defaultEndpoint: '',
      isCustom: true,
    ),
  ];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _endpointController;
  late final TextEditingController _apiKeyController;
  late final TextEditingController _headersController;

  String? _providerTypeId;
  String? _customIconRef;
  bool _accountMode = false;
  bool _obscureKey = true;
  bool _useKeyPool = false;
  late List<core.ApiKeyInfo> _keyPool;
  late int _requestLimit;
  late int _maxConcurrency;
  bool _testingConnection = false;
  String? _testMessage;
  bool _testSuccess = true;
  bool _authLoading = false;
  List<core.ProviderAuthStatus> _statuses = const <core.ProviderAuthStatus>[];
  List<core.ProviderAuthProviderView> _authProviders =
      const <core.ProviderAuthProviderView>[];

  @override
  void initState() {
    super.initState();
    final provider = widget.provider;
    _customIconRef = ProviderCustomIconStore.instance.iconFor(provider?.id);
    ProviderCustomIconStore.instance.ensureLoaded(
      runtimeStorage: widget.clients.repositoryRuntimeStorageRepository,
    );
    _providerTypeId =
        provider?.providerTypeId ??
        widget.prefillProviderTypeId ??
        _resolvePresetTypeId(_presets.first);
    final entry = _catalogFor(_providerTypeId);
    _nameController = TextEditingController(
      text:
          provider?.name ??
          widget.prefillName ??
          entry?.displayName ??
          'OpenAI',
    );
    _endpointController = TextEditingController(
      text:
          provider?.endpoint ??
          widget.prefillEndpoint ??
          entry?.defaultEndpoint ??
          'https://api.openai.com/v1',
    );
    _apiKeyController = TextEditingController(text: provider?.apiKey ?? '');
    _headersController = TextEditingController(
      text: provider?.customHeaders ?? '{}',
    );
    _useKeyPool = provider?.useMultipleApiKeys ?? false;
    _keyPool = List<core.ApiKeyInfo>.from(
      provider?.apiKeyPool ?? const <core.ApiKeyInfo>[],
    );
    _requestLimit = provider?.requestLimitPerMinute ?? 0;
    _maxConcurrency = provider?.maxConcurrentRequests ?? 1;
    _accountMode =
        provider != null &&
        provider.apiKey.trim().isEmpty &&
        !provider.useMultipleApiKeys;
    _loadAuthStatus();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _endpointController.dispose();
    _apiKeyController.dispose();
    _headersController.dispose();
    super.dispose();
  }

  core.ProviderCatalogEntry? _catalogFor(String? typeId) {
    if (typeId == null) {
      return null;
    }
    for (final entry in widget.catalogEntries) {
      if (entry.providerTypeId == typeId) {
        return entry;
      }
    }
    return null;
  }

  String _resolvePresetTypeId(_PlatformPreset preset) {
    for (final candidate in preset.candidateTypeIds) {
      if (widget.catalogEntries.any((e) => e.providerTypeId == candidate)) {
        return candidate;
      }
    }
    return preset.candidateTypeIds.first;
  }

  Future<void> _loadAuthStatus() async {
    try {
      final providers = await widget.clients.servicesProviderAuthService
          .providers();
      final statuses = await widget.clients.servicesProviderAuthService
          .statuses();
      if (mounted) {
        setState(() {
          _authProviders = providers;
          _statuses = statuses;
        });
      }
    } catch (_) {
      // Optional auth metadata.
    }
  }

  void _selectTypeId(
    String typeId, {
    String? fallbackName,
    String? fallbackEndpoint,
  }) {
    final entry = _catalogFor(typeId);
    final oldEntry = _catalogFor(_providerTypeId);
    setState(() {
      _providerTypeId = typeId;
      _testMessage = null;
      final currentName = _nameController.text.trim();
      if (currentName.isEmpty ||
          currentName == oldEntry?.displayName ||
          _presets.any((p) => p.label == currentName)) {
        _nameController.text = entry?.displayName ?? fallbackName ?? '';
      }
      final nextEndpoint = (entry?.defaultEndpoint ?? '').trim().isNotEmpty
          ? entry!.defaultEndpoint
          : (fallbackEndpoint ?? '');
      _endpointController.text = nextEndpoint;
    });
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (text.isEmpty || !mounted) {
      return;
    }
    setState(() => _apiKeyController.text = text);
  }

  void _restoreDefaultEndpoint() {
    final entry = _catalogFor(_providerTypeId);
    var def = entry?.defaultEndpoint.trim() ?? '';
    if (def.isEmpty) {
      for (final p in _presets) {
        if (p.candidateTypeIds.contains(_providerTypeId)) {
          def = p.defaultEndpoint;
          break;
        }
      }
    }
    setState(() => _endpointController.text = def);
  }

  core.ProviderAuthProviderView? _matchingAuthProvider() {
    final typeId = _providerTypeId;
    if (typeId == null) {
      return null;
    }
    for (final item in _authProviders) {
      if (sharesAccountFlow(item.providerTypeId, typeId)) {
        return item;
      }
    }
    return null;
  }

  core.ProviderAuthStatus? _matchingAuthStatus() {
    final typeId = _providerTypeId;
    if (typeId == null) {
      return null;
    }
    final pid = widget.provider?.id ?? '';
    for (final status in _statuses) {
      if (sharesAccountFlow(status.providerTypeId, typeId) &&
          (status.providerId == pid || status.providerId.isEmpty)) {
        return status;
      }
    }
    return null;
  }

  Future<void> _authorizeAccount() async {
    final authProvider = _matchingAuthProvider();
    if (authProvider == null || _authLoading) {
      return;
    }
    setState(() => _authLoading = true);
    try {
      final result = authProvider.providerTypeId == 'OPENAI_CODEX'
          ? await showCodexLoginDialog(
              context: context,
              clients: widget.clients,
              providerId: widget.provider?.id ?? '',
            )
          : await showProviderAuthLoginDialog(
              context: context,
              clients: widget.clients,
              provider: authProvider,
              providerId: widget.provider?.id ?? '',
            );
      if (result != null && mounted) {
        await _loadAuthStatus();
      }
    } finally {
      if (mounted) {
        setState(() => _authLoading = false);
      }
    }
  }

  Future<void> _openMorePlatformsPicker() async {
    final chosen = await showModalBottomSheet<core.ProviderCatalogEntry>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) => _MorePlatformsPickerSheet(
        entries: widget.catalogEntries,
        selectedTypeId: _providerTypeId ?? '',
      ),
    );
    if (chosen != null && mounted) {
      _selectTypeId(
        chosen.providerTypeId,
        fallbackName: chosen.displayName,
        fallbackEndpoint: chosen.defaultEndpoint,
      );
    }
  }

  Future<void> _openKeyPoolEditor() async {
    var draftEnabled = _useKeyPool;
    var draftEntries = List<core.ApiKeyInfo>.from(_keyPool);
    final baseProvider = widget.provider;
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (pageContext) => StatefulBuilder(
          builder: (context, setModalState) {
            final palette = ModelAiPalette.of(context);
            return ModelAiPageScaffold(
              title: 'API Key 池',
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(pageContext).pop(true),
                  child: Text(
                    '完成',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: palette.accent,
                    ),
                  ),
                ),
              ],
              body: SafeArea(
                top: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                      children: <Widget>[
                        ApiKeyPoolEditor(
                          enabled: draftEnabled,
                          entries: draftEntries,
                          singleKey: _apiKeyController.text,
                          onEnabledChanged: (val) =>
                              setModalState(() => draftEnabled = val),
                          onChanged: (list) =>
                              setModalState(() => draftEntries = list),
                          onTestEntry: baseProvider == null
                              ? null
                              : (entry) async {
                                  final hasEntry = draftEntries.any(
                                    (item) => item.id == entry.id,
                                  );
                                  final probePool = hasEntry
                                      ? <core.ApiKeyInfo>[
                                          for (final item in draftEntries)
                                            item.id == entry.id ? entry : item,
                                        ]
                                      : <core.ApiKeyInfo>[
                                          ...draftEntries,
                                          entry,
                                        ];
                                  final probeProvider =
                                      core.ProviderProfile.fromJson(<String, Object?>{
                                        ...baseProvider.toJson(),
                                        'name': _nameController.text.trim(),
                                        'endpoint': _endpointController.text
                                            .trim(),
                                        'useMultipleApiKeys': true,
                                        'apiKeyPool': probePool
                                            .map((item) => item.toJson())
                                            .toList(),
                                      });
                                  return widget.clients.application
                                      .testProviderApiKey(
                                        provider: probeProvider,
                                        keyId: entry.id,
                                      );
                                },
                          onResetHealth: baseProvider == null
                              ? null
                              : () => widget
                                    .clients
                                    .preferencesModelConfigManager
                                    .clearProviderApiKeyFailures(
                                      providerId: baseProvider.id,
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
      ),
    );
    if (saved == true && mounted) {
      setState(() {
        _keyPool = draftEntries;
        _useKeyPool = draftEnabled;
      });
    }
  }

  Future<void> _testConnection() async {
    if (_testingConnection) {
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    final provider = widget.provider;
    if (provider != null) {
      setState(() {
        _testingConnection = true;
        _testMessage = null;
      });
      try {
        final models = await widget.clients.preferencesModelConfigManager
            .getAllModelSummaries();
        final first = models
            .where((m) => m.providerId == provider.id)
            .firstOrNull;
        if (first == null) {
          if (mounted) {
            setState(() {
              _testSuccess = true;
              _testMessage = '端点与凭据格式已验证，保存后可在详情页拉取模型测速';
            });
          }
          return;
        }
        final watch = Stopwatch()..start();
        final report = await widget.clients.application.testModelConnection(
          providerId: provider.id,
          modelId: first.modelId,
        );
        watch.stop();
        final ok = report.items.any((i) => i.success);
        if (mounted) {
          setState(() {
            _testSuccess = ok;
            _testMessage = ok
                ? '连通性正常 · ${watch.elapsedMilliseconds}ms'
                : '连接测试未通过，请检查端点或密钥';
          });
        }
      } catch (error) {
        if (mounted) {
          setState(() {
            _testSuccess = false;
            _testMessage = '测试失败：$error';
          });
        }
      } finally {
        if (mounted) {
          setState(() => _testingConnection = false);
        }
      }
      return;
    }

    // For a brand new provider not yet persisted, validate key/endpoint presence.
    final hasKey =
        _accountMode ||
        _apiKeyController.text.trim().isNotEmpty ||
        _keyPool.isNotEmpty;
    setState(() {
      _testSuccess = hasKey;
      _testMessage = hasKey
          ? '配置格式校验通过，点击「保存并拉取模型」完成连接'
          : '请先填写 API Key 或切换至账号授权登录';
    });
  }

  Future<void> _pickCustomIcon() async {
    final chosen = await showProviderIconPickerSheet(
      context: context,
      currentRef: _customIconRef,
      runtimeStorage: widget.clients.repositoryRuntimeStorageRepository,
    );
    if (chosen == null || !mounted) return;
    setState(() {
      _customIconRef = chosen.isEmpty ? null : chosen;
    });
  }

  void _save() {
    if (_providerTypeId == null) {
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).pop(
      ModelAiProviderEditResult(
        name: _nameController.text.trim(),
        providerTypeId: _providerTypeId!,
        endpoint: _endpointController.text.trim(),
        apiKey: _accountMode ? '' : _apiKeyController.text.trim(),
        useMultipleApiKeys: !_accountMode && _useKeyPool,
        apiKeyPool: _accountMode ? const <core.ApiKeyInfo>[] : _keyPool,
        customHeaders: _headersController.text.trim().isEmpty
            ? '{}'
            : _headersController.text.trim(),
        requestLimitPerMinute: _requestLimit,
        maxConcurrentRequests: _maxConcurrency,
        customIconRef: _customIconRef,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    final editing = widget.provider != null;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = dark
        ? palette.group
        : Theme.of(context).colorScheme.surfaceContainerLow;
    final authStatus = _matchingAuthStatus();
    final authSupported = _matchingAuthProvider() != null;

    return ModelAiInkSurface(
      child: Scaffold(
        backgroundColor: palette.background,
        appBar: AppBar(
          backgroundColor: palette.background,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.close_rounded),
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: Text(
            editing ? '编辑供应商凭据' : '添加供应商',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: palette.text,
            ),
          ),
        ),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Text(
                          '选择平台',
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: palette.textSecondary,
                              ),
                        ),
                        if (widget.catalogEntries.length > _presets.length)
                          GestureDetector(
                            onTap: _openMorePlatformsPicker,
                            child: Text(
                              '更多平台 ›',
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
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                            childAspectRatio: 1.52,
                          ),
                      itemCount: _presets.length,
                      itemBuilder: (context, index) {
                        final preset = _presets[index];
                        final selected = preset.isCustom
                            ? !_presets
                                  .where((p) => !p.isCustom)
                                  .any(
                                    (p) => p.candidateTypeIds.contains(
                                      _providerTypeId,
                                    ),
                                  )
                            : preset.candidateTypeIds.contains(_providerTypeId);
                        return GestureDetector(
                          onTap: () => _selectTypeId(
                            _resolvePresetTypeId(preset),
                            fallbackName: preset.label,
                            fallbackEndpoint: preset.defaultEndpoint,
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              color: selected
                                  ? palette.accent.withValues(alpha: 0.08)
                                  : cardBg,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: selected
                                    ? palette.accent
                                    : palette.border.withValues(alpha: 0.75),
                                width: selected ? 1.5 : 1,
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: <Widget>[
                                if (preset.isCustom)
                                  Icon(
                                    Icons.code_rounded,
                                    size: 22,
                                    color: selected
                                        ? palette.accent
                                        : palette.textSecondary,
                                  )
                                else
                                  ProviderLogo(
                                    providerTypeId: preset.logoTypeId,
                                    fallbackName: preset.label,
                                    size: 22,
                                    preserveBrandColor: true,
                                  ),
                                const SizedBox(height: 6),
                                Text(
                                  preset.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.labelMedium
                                      ?.copyWith(
                                        fontWeight: selected
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color: selected
                                            ? palette.accent
                                            : palette.text,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    Text(
                      '认证方式',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: palette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      height: 38,
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: palette.inset,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: _AuthTab(
                              label: 'API Key',
                              selected: !_accountMode,
                              dark: dark,
                              onTap: () => setState(() => _accountMode = false),
                            ),
                          ),
                          Expanded(
                            child: _AuthTab(
                              label: '账号授权登录',
                              selected: _accountMode,
                              dark: dark,
                              onTap: () => setState(() => _accountMode = true),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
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
                          InkWell(
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(16),
                            ),
                            onTap: _pickCustomIcon,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                14,
                                12,
                                14,
                                12,
                              ),
                              child: Row(
                                children: <Widget>[
                                  ProviderLogo(
                                    providerId: widget.provider?.id,
                                    overrideIconRef: _customIconRef,
                                    providerTypeId:
                                        _providerTypeId ?? 'OPENAI_GENERIC',
                                    fallbackName: _nameController.text.isEmpty
                                        ? 'AI'
                                        : _nameController.text,
                                    size: 38,
                                    preserveBrandColor: true,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          '供应商图标',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          _customIconRef == null
                                              ? '使用平台默认图标 · 点击自定义'
                                              : '已自定义图标 · 点击更换',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: palette.textTertiary,
                                              ),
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
                          Divider(
                            height: 1,
                            indent: 14,
                            endIndent: 14,
                            color: palette.border.withValues(alpha: 0.5),
                          ),
                          _FormRow(
                            label: '显示名称',
                            child: TextFormField(
                              controller: _nameController,
                              decoration: const InputDecoration(
                                isDense: true,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                hintText: '例如：OpenAI',
                              ),
                              validator: (v) {
                                final name = v?.trim() ?? '';
                                if (name.isEmpty) {
                                  return '请填写显示名称';
                                }
                                if (widget.occupiedProviderNames.contains(
                                  name,
                                )) {
                                  return '该名称已存在';
                                }
                                return null;
                              },
                            ),
                          ),
                          if (!_accountMode) ...<Widget>[
                            Divider(
                              height: 1,
                              indent: 14,
                              endIndent: 14,
                              color: palette.border.withValues(alpha: 0.5),
                            ),
                            _FormRow(
                              label: 'API Key',
                              actionLabel: '从剪贴板粘贴',
                              onAction: _pasteFromClipboard,
                              child: TextFormField(
                                controller: _apiKeyController,
                                obscureText: _obscureKey,
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 13,
                                ),
                                decoration: InputDecoration(
                                  isDense: true,
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  hintText: 'sk-proj-••••••••••••••••',
                                  suffixIcon: IconButton(
                                    padding: EdgeInsets.zero,
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () => setState(
                                      () => _obscureKey = !_obscureKey,
                                    ),
                                    icon: Icon(
                                      _obscureKey
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                      size: 18,
                                      color: palette.textTertiary,
                                    ),
                                  ),
                                  suffixIconConstraints: const BoxConstraints(
                                    minWidth: 32,
                                    minHeight: 32,
                                  ),
                                ),
                              ),
                            ),
                            Divider(
                              height: 1,
                              indent: 14,
                              endIndent: 14,
                              color: palette.border.withValues(alpha: 0.5),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(14, 8, 12, 8),
                              child: Row(
                                children: <Widget>[
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          '启用 API Key 池',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '多 Key 轮询与异常自动切换',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: palette.textTertiary,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Switch.adaptive(
                                    value: _useKeyPool,
                                    onChanged: (value) {
                                      setState(() {
                                        _useKeyPool = value;
                                        if (value &&
                                            _keyPool.isEmpty &&
                                            _apiKeyController.text
                                                .trim()
                                                .isNotEmpty) {
                                          _keyPool.add(
                                            core.ApiKeyInfo(
                                              id: 'key_${DateTime.now().millisecondsSinceEpoch}',
                                              key: _apiKeyController.text
                                                  .trim(),
                                              name: 'Key 1',
                                              isEnabled: true,
                                              availabilityStatus: core
                                                  .ApiKeyAvailabilityStatus
                                                  .untested,
                                              usageCount: 0,
                                              lastUsed: 0,
                                              errorCount: 0,
                                            ),
                                          );
                                        }
                                      });
                                    },
                                  ),
                                ],
                              ),
                            ),
                            if (_useKeyPool) ...<Widget>[
                              Divider(
                                height: 1,
                                indent: 14,
                                endIndent: 14,
                                color: palette.border.withValues(alpha: 0.5),
                              ),
                              InkWell(
                                onTap: _openKeyPoolEditor,
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    14,
                                    12,
                                    14,
                                    12,
                                  ),
                                  child: Row(
                                    children: <Widget>[
                                      Expanded(
                                        child: Text(
                                          _keyPool.isEmpty
                                              ? '管理 Key 池 · 尚未添加 Key'
                                              : '管理 Key 池 · 已添加 ${_keyPool.length} 个 Key',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: palette.textSecondary,
                                                fontWeight: FontWeight.w500,
                                              ),
                                        ),
                                      ),
                                      Text(
                                        '添加 / 管理',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: palette.accent,
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                      const SizedBox(width: 2),
                                      Icon(
                                        Icons.chevron_right_rounded,
                                        size: 18,
                                        color: palette.accent,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                            Divider(
                              height: 1,
                              indent: 14,
                              endIndent: 14,
                              color: palette.border.withValues(alpha: 0.5),
                            ),
                            _FormRow(
                              label: 'API 端点',
                              actionLabel: '恢复默认',
                              onAction: _restoreDefaultEndpoint,
                              child: TextFormField(
                                controller: _endpointController,
                                keyboardType: TextInputType.url,
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 13,
                                ),
                                decoration: const InputDecoration(
                                  isDense: true,
                                  border: InputBorder.none,
                                  hintText: 'https://api.openai.com/v1',
                                ),
                                validator: (v) {
                                  final ep = v?.trim() ?? '';
                                  if (ep.isEmpty) {
                                    return '请填写 API 端点';
                                  }
                                  if (!ep.startsWith('http://') &&
                                      !ep.startsWith('https://')) {
                                    return '需要以 http:// 或 https:// 开头';
                                  }
                                  return null;
                                },
                              ),
                            ),
                          ] else ...<Widget>[
                            Divider(
                              height: 1,
                              indent: 14,
                              endIndent: 14,
                              color: palette.border.withValues(alpha: 0.5),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                children: <Widget>[
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          authSupported
                                              ? (authStatus?.signedIn == true
                                                    ? '账号已连接 (${authStatus?.email ?? "已授权"})'
                                                    : '尚未登录授权账号')
                                              : '当前平台暂不支持账号授权登录',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          authSupported
                                              ? '通过官方 OAuth 登录获取安全访问令牌'
                                              : '请切换回 API Key 方式填入密钥',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: palette.textTertiary,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (authSupported)
                                    FilledButton.tonal(
                                      onPressed: _authLoading
                                          ? null
                                          : _authorizeAccount,
                                      child: Text(
                                        authStatus?.signedIn == true
                                            ? '重新授权'
                                            : '立即登录',
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        '保存后将自动从端点拉取可用模型列表，也可在供应商详情页配置多 Key 轮询或手动添加自定义模型。',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: palette.textTertiary,
                          height: 1.45,
                        ),
                      ),
                    ),
                    if (_testMessage != null) ...<Widget>[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color:
                              (_testSuccess ? palette.success : palette.danger)
                                  .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _testMessage!,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: _testSuccess
                                    ? palette.success
                                    : palette.danger,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            decoration: BoxDecoration(
              color: palette.background,
              border: Border(
                top: BorderSide(color: palette.border.withValues(alpha: 0.6)),
              ),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  flex: 10,
                  child: SizedBox(
                    height: 44,
                    child: TextButton(
                      onPressed: _testingConnection ? null : _testConnection,
                      style: TextButton.styleFrom(
                        backgroundColor: palette.inset,
                        foregroundColor: palette.text,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: _testingConnection
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text(
                              '测试连接',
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
                      onPressed: _save,
                      style: FilledButton.styleFrom(
                        backgroundColor: palette.accent,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        editing ? '保存修改' : '保存并拉取模型',
                        style: const TextStyle(fontWeight: FontWeight.w600),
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
  }
}

class _AuthTab extends StatelessWidget {
  const _AuthTab({
    required this.label,
    required this.selected,
    required this.dark,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool dark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? (dark ? palette.group : Colors.white)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          boxShadow: selected && !dark
              ? <BoxShadow>[
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 2,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? palette.text : palette.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _FormRow extends StatelessWidget {
  const _FormRow({
    required this.label,
    required this.child,
    this.actionLabel,
    this.onAction,
  });

  final String label;
  final Widget child;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                label,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: palette.textSecondary,
                ),
              ),
              if (actionLabel != null && onAction != null)
                GestureDetector(
                  onTap: onAction,
                  child: Text(
                    actionLabel!,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: palette.accent,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          child,
        ],
      ),
    );
  }
}

class _MorePlatformsPickerSheet extends StatefulWidget {
  const _MorePlatformsPickerSheet({
    required this.entries,
    required this.selectedTypeId,
  });

  final List<core.ProviderCatalogEntry> entries;
  final String selectedTypeId;

  @override
  State<_MorePlatformsPickerSheet> createState() =>
      _MorePlatformsPickerSheetState();
}

class _MorePlatformsPickerSheetState extends State<_MorePlatformsPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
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

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final rowBg = dark ? palette.background : const Color(0xFFFFFFFF);
    final activeRowBg = dark ? palette.accentTint : const Color(0xFFF5F8FC);
    final borderColor = dark ? palette.border : const Color(0xFFECEEF2);

    final filtered = widget.entries.where((e) {
      if (_query.isEmpty) return true;
      return e.displayName.toLowerCase().contains(_query) ||
          e.providerTypeId.toLowerCase().contains(_query) ||
          e.defaultEndpoint.toLowerCase().contains(_query);
    }).toList(growable: false);

    return ModelAiSheetShell(
      title: '选择供应商平台',
      searchController: _searchController,
      searchHint: '搜索平台名称或协议',
      child: filtered.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 36),
              child: Center(
                child: Text(
                  '没有匹配的平台',
                  style: TextStyle(fontSize: 13.5, color: palette.textTertiary),
                ),
              ),
            )
          : ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              children: <Widget>[
                Container(
                  decoration: BoxDecoration(
                    color: rowBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: borderColor),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: <Widget>[
                      for (var i = 0; i < filtered.length; i++) ...<Widget>[
                        if (i > 0)
                          Divider(
                            height: 1,
                            color: dark
                                ? palette.border
                                : const Color(0xFFF1F3F5),
                          ),
                        _buildRow(
                          context: context,
                          palette: palette,
                          dark: dark,
                          rowBg: rowBg,
                          activeRowBg: activeRowBg,
                          entry: filtered[i],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildRow({
    required BuildContext context,
    required ModelAiPalette palette,
    required bool dark,
    required Color rowBg,
    required Color activeRowBg,
    required core.ProviderCatalogEntry entry,
  }) {
    final selected = entry.providerTypeId == widget.selectedTypeId;
    return Material(
      color: selected ? activeRowBg : rowBg,
      child: InkWell(
        onTap: () => Navigator.of(context).pop(entry),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(
            children: <Widget>[
              ModelAiRadioCircle(selected: selected),
              const SizedBox(width: 11),
              ProviderLogo(
                providerTypeId: entry.providerTypeId,
                fallbackName: entry.displayName,
                size: 22,
                preserveBrandColor: true,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      entry.displayName,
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
                    const SizedBox(height: 2),
                    Text(
                      entry.defaultEndpoint.isEmpty
                          ? '自定义端点'
                          : entry.defaultEndpoint,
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
