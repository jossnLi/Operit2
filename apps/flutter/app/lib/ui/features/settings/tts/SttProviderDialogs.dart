// ignore_for_file: file_names

part of 'TtsSettingsPanel.dart';

sealed class _SttConfigEditResult {
  const _SttConfigEditResult();
}

class _SttConfigSaved extends _SttConfigEditResult {
  const _SttConfigSaved(this.config);

  final core_proxy.SttConfig config;
}

/// Asking to delete from inside the editor keeps destructive actions off the
/// list rows while still being one tap away from the configuration itself.
class _SttConfigRemoved extends _SttConfigEditResult {
  const _SttConfigRemoved();
}

class _SttConfigPage extends StatefulWidget {
  const _SttConfigPage({
    required this.config,
    required this.providerCatalogEntries,
    required this.loadModels,
    this.loadAiProviders,
  });

  final core_proxy.SttConfig? config;
  final List<core_proxy.SttProviderCatalogEntry> providerCatalogEntries;
  final Future<List<core_proxy.AvailableSttModel>> Function(
    String providerTypeId,
  )
  loadModels;
  final Future<List<core_proxy.ProviderProfile>> Function()? loadAiProviders;

  /// Opens the STT provider editor and returns one validated configuration.
  static Future<_SttConfigEditResult?> show({
    required BuildContext context,
    required core_proxy.SttConfig? config,
    required List<core_proxy.SttProviderCatalogEntry> providerCatalogEntries,
    required Future<List<core_proxy.AvailableSttModel>> Function(
      String providerTypeId,
    )
    loadModels,
    Future<List<core_proxy.ProviderProfile>> Function()? loadAiProviders,
  }) {
    return Navigator.of(context).push<_SttConfigEditResult>(
      MaterialPageRoute<_SttConfigEditResult>(
        fullscreenDialog: true,
        builder: (context) => _SttConfigPage(
          config: config,
          providerCatalogEntries: providerCatalogEntries,
          loadModels: loadModels,
          loadAiProviders: loadAiProviders,
        ),
      ),
    );
  }

  /// Creates mutable STT provider dialog state.
  @override
  State<_SttConfigPage> createState() => _SttConfigPageState();
}

class _SttConfigPageState extends State<_SttConfigPage> {
  final _formKey = GlobalKey<FormState>();
  late String _providerType;
  late final TextEditingController _nameController;
  late final TextEditingController _endpointController;
  late final TextEditingController _apiKeyController;
  late final TextEditingController _modelController;
  late final TextEditingController _fileFieldController;
  late final TextEditingController _modelFieldController;
  late final TextEditingController _languageFieldController;
  late final TextEditingController _responsePathController;
  late final TextEditingController _headersController;
  List<core_proxy.AvailableSttModel> _availableModels = const [];
  bool _loadingModels = true;
  String? _modelLoadError;
  bool _reuseMode = false;
  bool _advancedExpanded = false;
  bool _loadingAiProviders = false;
  String? _aiProviderError;
  List<core_proxy.ProviderProfile> _aiProviders = const [];
  String? _selectedAiProviderId;

  /// Initializes controllers from one config or the first catalog entry.
  @override
  void initState() {
    super.initState();
    final config = widget.config;
    final catalog = config == null
        ? widget.providerCatalogEntries.first
        : _requiredSttProviderCatalog(
            widget.providerCatalogEntries,
            config.providerType,
          );
    _providerType = catalog.providerTypeId;
    _nameController = TextEditingController(
      text: config?.name ?? catalog.displayName,
    );
    _endpointController = TextEditingController(
      text: config?.endpoint ?? catalog.defaultEndpoint,
    );
    _apiKeyController = TextEditingController(text: config?.apiKey ?? '');
    _modelController = TextEditingController(
      text: config?.model ?? catalog.defaultModel,
    );
    _fileFieldController = TextEditingController(
      text: config?.fileFieldName ?? catalog.defaultFileFieldName,
    );
    _modelFieldController = TextEditingController(
      text: config?.modelFieldName ?? catalog.defaultModelFieldName,
    );
    _languageFieldController = TextEditingController(
      text: config?.languageFieldName ?? catalog.defaultLanguageFieldName,
    );
    _responsePathController = TextEditingController(
      text: config?.responseTextJsonPath ?? catalog.defaultResponseTextJsonPath,
    );
    _headersController = TextEditingController(
      text: _encodeJsonList(config?.headers ?? catalog.defaultHeaders),
    );
    _advancedExpanded = _providerType.trim().toUpperCase() == 'HTTP_STT';
    _loadAvailableModels();
  }

  /// Releases every STT provider text controller.
  @override
  void dispose() {
    _nameController.dispose();
    _endpointController.dispose();
    _apiKeyController.dispose();
    _modelController.dispose();
    _fileFieldController.dispose();
    _modelFieldController.dispose();
    _languageFieldController.dispose();
    _responsePathController.dispose();
    _headersController.dispose();
    super.dispose();
  }

  /// Loads catalog or installed models for the selected STT provider.
  Future<void> _loadAvailableModels() async {
    final requestedProviderType = _providerType;
    setState(() {
      _loadingModels = true;
      _modelLoadError = null;
    });
    try {
      final models = await widget.loadModels(requestedProviderType);
      if (!mounted || _providerType != requestedProviderType) {
        return;
      }
      setState(() {
        _availableModels = models;
        _loadingModels = false;
      });
    } catch (error) {
      if (!mounted || _providerType != requestedProviderType) {
        return;
      }
      setState(() {
        _availableModels = const [];
        _loadingModels = false;
        _modelLoadError = '$error';
      });
    }
  }

  /// Applies one provider catalog entry and refreshes its model list.
  void _selectProviderType(String providerType) {
    final catalog = _requiredSttProviderCatalog(
      widget.providerCatalogEntries,
      providerType,
    );
    setState(() {
      _providerType = catalog.providerTypeId;
      _nameController.text = catalog.displayName;
      _endpointController.text = catalog.defaultEndpoint;
      _apiKeyController.clear();
      _modelController.text = catalog.defaultModel;
      _fileFieldController.text = catalog.defaultFileFieldName;
      _modelFieldController.text = catalog.defaultModelFieldName;
      _languageFieldController.text = catalog.defaultLanguageFieldName;
      _responsePathController.text = catalog.defaultResponseTextJsonPath;
      _headersController.text = _encodeJsonList(catalog.defaultHeaders);
    });
    _loadAvailableModels();
  }

  List<ProviderCatalogChoice> get _providerChoices {
    return widget.providerCatalogEntries
        .map(
          (entry) => ProviderCatalogChoice(
            id: entry.providerTypeId,
            label: entry.displayName,
            subtitle: entry.providerTypeId,
            logoProviderTypeId: entry.providerTypeId,
          ),
        )
        .toList(growable: false);
  }

  ProviderCatalogChoice? get _selectedProviderChoice {
    for (final choice in _providerChoices) {
      if (choice.id == _providerType) {
        return choice;
      }
    }
    return null;
  }

  Future<void> _pickProviderType() async {
    final providerType = await showProviderCatalogChoicePicker(
      context: context,
      choices: _providerChoices,
      selectedId: _providerType,
      title: '选择 STT 供应商',
      note: '选定后会填入该服务的默认模型与请求字段映射。',
      fallbackId: 'HTTP_STT',
    );
    if (providerType == null || !mounted) {
      return;
    }
    _selectProviderType(providerType);
  }

  Future<void> _loadAiProvidersIfNeeded() async {
    final loader = widget.loadAiProviders;
    if (loader == null || _loadingAiProviders || _aiProviders.isNotEmpty) {
      return;
    }
    setState(() {
      _loadingAiProviders = true;
      _aiProviderError = null;
    });
    try {
      final list = await loader();
      if (!mounted) return;
      setState(() {
        _aiProviders = list;
        _loadingAiProviders = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingAiProviders = false;
        _aiProviderError = '$error';
      });
    }
  }

  void _applyAiProvider(core_proxy.ProviderProfile profile) {
    final reused = _buildSttReuseResult(profile, widget.providerCatalogEntries);
    _selectProviderType(reused.providerTypeId);
    setState(() {
      _selectedAiProviderId = profile.id;
      _nameController.text = reused.name;
      _endpointController.text = reused.endpoint;
      if (reused.apiKey.isNotEmpty) {
        _apiKeyController.text = reused.apiKey;
      }
      _advancedExpanded =
          reused.providerTypeId.trim().toUpperCase() == 'HTTP_STT';
    });
  }

  Future<void> _pasteApiKey() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (text.isNotEmpty && mounted) {
      setState(() => _apiKeyController.text = text);
    }
  }

  void _restoreDefaultEndpoint() {
    final catalog = _requiredSttProviderCatalog(
      widget.providerCatalogEntries,
      _providerType,
    );
    setState(() => _endpointController.text = catalog.defaultEndpoint);
  }

  List<_SpeechPlatformItem> _buildSttPlatformItems() {
    const preferredIds = <String>[
      'SILICONFLOW_STT',
      'OPENAI_COMPATIBLE',
      'DEEPSEEK_STT',
      'ZHIPU_STT',
      'LOCAL_MODEL',
      'HTTP_STT',
    ];
    final byId = <String, core_proxy.SttProviderCatalogEntry>{
      for (final e in widget.providerCatalogEntries)
        e.providerTypeId.trim().toUpperCase(): e,
    };
    final picked = <core_proxy.SttProviderCatalogEntry>[];
    for (final id in preferredIds) {
      final entry = byId[id];
      if (entry != null) picked.add(entry);
    }
    for (final entry in widget.providerCatalogEntries) {
      if (picked.length >= 6) break;
      if (!picked.any((e) => e.providerTypeId == entry.providerTypeId)) {
        picked.add(entry);
      }
    }
    final normalizedSelected = _providerType.trim().toUpperCase();
    if (picked.isNotEmpty &&
        !picked.any(
          (e) => e.providerTypeId.trim().toUpperCase() == normalizedSelected,
        )) {
      final current = byId[normalizedSelected];
      if (current != null) {
        picked[picked.length - 1] = current;
      }
    }
    return picked.map((entry) {
      final id = entry.providerTypeId.trim().toUpperCase();
      final IconData? icon;
      if (id == 'LOCAL_MODEL') {
        icon = OperitIcons.memory_rounded;
      } else if (id == 'HTTP_STT') {
        icon = OperitIcons.code_rounded;
      } else {
        icon = null;
      }
      final shortLabel = id == 'OPENAI_COMPATIBLE'
          ? 'OpenAI'
          : id == 'SILICONFLOW_STT'
          ? '硅基流动'
          : id == 'HTTP_STT'
          ? '自定义端点'
          : entry.displayName;
      return _SpeechPlatformItem(
        id: entry.providerTypeId,
        label: shortLabel,
        fallbackIcon: icon,
      );
    }).toList(growable: false);
  }

  /// Builds the STT provider configuration form.
  @override
  Widget build(BuildContext context) {
    final palette = _SpeechEditorPalette.of(context);
    final localModel = _isLocalSttProviderType(_providerType);
    final editing = widget.config != null;
    final canSave = !_loadingModels && _modelLoadError == null;
    return Scaffold(
      backgroundColor: palette.pageBg,
      appBar: AppBar(
        backgroundColor: palette.pageBg,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: IconButton(
          tooltip: '返回',
          onPressed: () => Navigator.of(context).pop(),
          icon: Icon(
            editing
                ? OperitIcons.chevron_left_rounded
                : OperitIcons.close_rounded,
            color: palette.text,
          ),
        ),
        title: Text(
          editing ? '编辑语音识别' : '添加语音识别',
          style: TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w600,
            color: palette.text,
          ),
        ),
      ),
      bottomNavigationBar: _SpeechBottomActionBar(
        primaryLabel: '保存',
        onPrimary: canSave ? _submit : null,
        secondaryLabel: editing ? '删除' : null,
        destructiveSecondary: editing,
        onSecondary: editing
            ? () => Navigator.of(context).pop(const _SttConfigRemoved())
            : null,
      ),
      body: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
                children: <Widget>[
                  if (!_reuseMode || localModel) ...<Widget>[
                    _SpeechSectionHeader(
                      title: '选择平台',
                      actionLabel:
                          widget.providerCatalogEntries.length > 6
                          ? '更多平台'
                          : null,
                      onAction:
                          widget.providerCatalogEntries.length > 6
                          ? _pickProviderType
                          : null,
                    ),
                    const SizedBox(height: 8),
                    _SpeechPlatformGrid(
                      items: _buildSttPlatformItems(),
                      selectedId: _providerType,
                      onSelected: (id) {
                        _selectProviderType(id);
                        setState(() {
                          _advancedExpanded =
                              id.trim().toUpperCase() == 'HTTP_STT';
                        });
                      },
                    ),
                  ],
                  if (!localModel && widget.loadAiProviders != null) ...<Widget>[
                    SizedBox(height: _reuseMode ? 0 : 14),
                    const _SpeechSectionHeader(title: '配置方式'),
                    const SizedBox(height: 8),
                    _SpeechModeSegment(
                      reuseMode: _reuseMode,
                      onChanged: (value) {
                        setState(() => _reuseMode = value);
                        if (value) _loadAiProvidersIfNeeded();
                      },
                    ),
                  ],
                  if (!localModel && _reuseMode) ...<Widget>[
                    const SizedBox(height: 14),
                    _SpeechSectionHeader(
                      title: '选择已有 AI 供应商 (${_aiProviders.length})',
                    ),
                    const SizedBox(height: 8),
                    _SpeechReuseProviderList(
                      loading: _loadingAiProviders,
                      error: _aiProviderError,
                      profiles: _aiProviders,
                      selectedProfileId: _selectedAiProviderId,
                      describeMatch: (p) {
                        final r = _buildSttReuseResult(
                          p,
                          widget.providerCatalogEntries,
                        );
                        final host = Uri.tryParse(p.endpoint.trim())?.host ?? '';
                        return host.isNotEmpty
                            ? '$host · 自动适配 ${r.providerTypeId}'
                            : '自动适配 ${r.providerTypeId}';
                      },
                      onSelect: _applyAiProvider,
                      onRetry: () {
                        setState(() => _aiProviderError = null);
                        _loadAiProvidersIfNeeded();
                      },
                    ),
                    const SizedBox(height: 14),
                    _SpeechSectionHeader(
                      title: '自动适配结果',
                      actionLabel: '切换类型',
                      onAction: _pickProviderType,
                    ),
                    const SizedBox(height: 8),
                  ] else
                    const SizedBox(height: 14),
                  _SpeechFormCard(
                    children: <Widget>[
                      _SpeechLabeledField(
                        label: '显示名称',
                        child: TextFormField(
                          controller: _nameController,
                          decoration: _speechInputDecoration(
                            context,
                            hintText: '供应商名称',
                          ),
                          validator: (v) => (v?.trim().isEmpty ?? true)
                              ? '供应商名称不能为空'
                              : null,
                        ),
                      ),
                      if (!localModel) ...<Widget>[
                        if (!_reuseMode)
                          _SpeechLabeledField(
                            label: 'API Key',
                            actionLabel: '从剪贴板粘贴',
                            onAction: _pasteApiKey,
                            child: _SpeechApiKeyInput(
                              controller: _apiKeyController,
                              labelText: 'API Key',
                            ),
                          ),
                        _SpeechLabeledField(
                          label: _reuseMode ? '识别端点' : 'API 端点',
                          actionLabel: _reuseMode ? null : '恢复默认',
                          onAction: _reuseMode ? null : _restoreDefaultEndpoint,
                          child: TextFormField(
                            controller: _endpointController,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontFamily: 'monospace',
                              color: palette.text,
                            ),
                            decoration: _speechInputDecoration(
                              context,
                              hintText: 'https://...',
                            ),
                            validator: (v) => (v?.trim().isEmpty ?? true)
                                ? 'Endpoint不能为空'
                                : null,
                          ),
                        ),
                      ],
                      _buildModelField(localModel),
                    ],
                  ),
                  if (!localModel) ...<Widget>[
                    const SizedBox(height: 12),
                    _SpeechAdvancedCollapseRow(
                      title: 'Multipart 与字段映射',
                      summary:
                          '${_fileFieldController.text.trim().isEmpty ? 'file' : _fileFieldController.text.trim()} · '
                          '${_modelFieldController.text.trim().isEmpty ? '无模型' : _modelFieldController.text.trim()} · '
                          '${_responsePathController.text.trim()}',
                      expanded: _advancedExpanded,
                      onToggle: () => setState(
                        () => _advancedExpanded = !_advancedExpanded,
                      ),
                      child: Column(
                        children: <Widget>[
                          _SpeechLabeledField(
                            label: '音频字段名',
                            child: TextFormField(
                              controller: _fileFieldController,
                              decoration: _speechInputDecoration(
                                context,
                                hintText: 'file',
                              ),
                              validator: (v) => (v?.trim().isEmpty ?? true)
                                  ? '音频字段名不能为空'
                                  : null,
                            ),
                          ),
                          _SpeechLabeledField(
                            label: '模型字段名（留空表示免模型）',
                            child: TextFormField(
                              controller: _modelFieldController,
                              onChanged: (_) => setState(() {}),
                              decoration: _speechInputDecoration(
                                context,
                                hintText: 'model',
                              ),
                            ),
                          ),
                          _SpeechLabeledField(
                            label: '语言字段名',
                            child: TextFormField(
                              controller: _languageFieldController,
                              decoration: _speechInputDecoration(
                                context,
                                hintText: 'language',
                              ),
                            ),
                          ),
                          _SpeechLabeledField(
                            label: '识别文本 JSONPath',
                            child: TextFormField(
                              controller: _responsePathController,
                              decoration: _speechInputDecoration(
                                context,
                                hintText: r'$.text',
                              ),
                              validator: (v) => (v?.trim().isEmpty ?? true)
                                  ? '识别文本 JSONPath不能为空'
                                  : null,
                            ),
                          ),
                          _SpeechLabeledField(
                            label: 'Headers JSON',
                            bottomGap: 0,
                            child: TextFormField(
                              controller: _headersController,
                              minLines: 2,
                              maxLines: 6,
                              decoration: _speechInputDecoration(
                                context,
                                hintText: '[]',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Builds an editable remote model field or an installed local model selector.
  Widget _buildModelField(bool localModel) {
    if (!localModel && _modelFieldController.text.trim().isEmpty) {
      return const Padding(
        padding: EdgeInsets.only(bottom: 10),
        child: Text('此接口无需指定模型'),
      );
    }
    if (_loadingModels) {
      return const Padding(
        padding: EdgeInsets.only(bottom: 10),
        child: SizedBox(
          height: 48,
          child: Center(child: M3LoadingIndicator(size: 24)),
        ),
      );
    }
    final loadError = _modelLoadError;
    if (loadError != null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                '模型列表加载失败：$loadError',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
            IconButton(
              onPressed: _loadAvailableModels,
              icon: const Icon(OperitIcons.refresh_rounded),
              tooltip: '重新加载模型',
            ),
          ],
        ),
      );
    }
    if (!localModel) {
      return _field(
        _modelController,
        '模型',
        requiredField: true,
        helperText: '填写供应商支持的模型 ID，也可从预设中选择',
        suffixIcon: _availableModels.isEmpty
            ? null
            : PopupMenuButton<String>(
                tooltip: '选择预设模型',
                icon: const Icon(OperitIcons.keyboard_arrow_down_rounded),
                onSelected: (model) => _modelController.text = model,
                itemBuilder: (context) => _availableModels
                    .map(
                      (model) => PopupMenuItem<String>(
                        value: model.model,
                        child: Text(model.displayName),
                      ),
                    )
                    .toList(growable: false),
              ),
      );
    }
    if (_availableModels.isEmpty) {
      return const Padding(
        padding: EdgeInsets.only(bottom: 10),
        child: OperitFieldRow(
          label: '模型',
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text('没有已安装的 STT 本地模型'),
          ),
        ),
      );
    }
    String? selectedModel;
    for (final model in _availableModels) {
      if (model.model == _modelController.text.trim()) {
        selectedModel = model.model;
      }
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: OperitFieldRow(
        label: '模型',
        child: OperitFormStyles.dropdownButtonFormField<String>(
          context,
          key: ValueKey<String?>(selectedModel),
          initialValue: selectedModel,
          isExpanded: true,
          decoration: operitSettingsFieldDecoration(),
          items: _availableModels
              .map(
                (model) => DropdownMenuItem<String>(
                  value: model.model,
                  child: Text(
                    model.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              )
              .toList(growable: false),
          onChanged: (value) {
            if (value != null) {
              _modelController.text = value;
            }
          },
          validator: (value) => value == null ? '请选择模型' : null,
        ),
      ),
    );
  }

  /// Builds one reusable STT text form field.
  Widget _field(
    TextEditingController controller,
    String label, {
    bool requiredField = false,
    int minLines = 1,
    String? helperText,
    Widget? suffixIcon,
    ValueChanged<String>? onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: OperitFieldRow(
        label: label,
        multiLine: minLines > 1,
        helperText: helperText,
        child: TextFormField(
          controller: controller,
          onChanged: onChanged,
          decoration: operitSettingsFieldDecoration(
            hint: label,
            suffixIcon: suffixIcon,
          ),
          minLines: minLines,
          maxLines: minLines == 1 ? 1 : 8,
          validator: (value) {
            if (requiredField && (value?.trim().isEmpty ?? true)) {
              return '$label不能为空';
            }
            return null;
          },
        ),
      ),
    );
  }

  /// Validates and returns one STT provider configuration.
  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    final localModel = _isLocalSttProviderType(_providerType);
    if ((localModel || _modelFieldController.text.trim().isNotEmpty) &&
        _modelController.text.trim().isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('请选择 STT 模型')));
      return;
    }
    late final List<core_proxy.SttHttpHeader> headers;
    try {
      headers = localModel
          ? const <core_proxy.SttHttpHeader>[]
          : _decodeSttHeaders(_headersController.text.trim());
    } catch (error) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('$error')));
      return;
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final existing = widget.config;
    Navigator.of(context).pop(
      _SttConfigSaved(
        core_proxy.SttConfig(
          id: existing?.id ?? '',
          name: _nameController.text.trim(),
          providerType: _providerType,
          endpoint: localModel ? '' : _endpointController.text.trim(),
          apiKey: localModel ? '' : _apiKeyController.text.trim(),
          model: _modelController.text.trim(),
          fileFieldName: localModel ? '' : _fileFieldController.text.trim(),
          modelFieldName: localModel ? '' : _modelFieldController.text.trim(),
          languageFieldName: localModel
              ? ''
              : _languageFieldController.text.trim(),
          responseTextJsonPath: localModel
              ? r'$.text'
              : _responsePathController.text.trim(),
          headers: headers,
          createdAt: existing?.createdAt ?? now,
          updatedAt: now,
        ),
      ),
    );
  }
}

/// Returns whether one STT provider type uses installed local models.
bool _isLocalSttProviderType(String providerType) {
  return providerType.trim().toUpperCase() == 'LOCAL_MODEL';
}

/// Returns one exact STT provider catalog entry.
core_proxy.SttProviderCatalogEntry _requiredSttProviderCatalog(
  List<core_proxy.SttProviderCatalogEntry> entries,
  String providerType,
) {
  final normalized = providerType.trim().toUpperCase();
  for (final entry in entries) {
    if (entry.providerTypeId.trim().toUpperCase() == normalized) {
      return entry;
    }
  }
  throw StateError('STT provider catalog not found: $providerType');
}

/// Decodes STT request headers from a structured JSON list.
List<core_proxy.SttHttpHeader> _decodeSttHeaders(String raw) {
  return _decodeJsonList(
    raw,
    'Headers JSON',
  ).map(core_proxy.SttHttpHeader.fromJson).toList(growable: false);
}
