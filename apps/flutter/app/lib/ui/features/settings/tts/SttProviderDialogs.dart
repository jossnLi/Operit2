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
  });

  final core_proxy.SttConfig? config;
  final List<core_proxy.SttProviderCatalogEntry> providerCatalogEntries;
  final Future<List<core_proxy.AvailableSttModel>> Function(
    String providerTypeId,
  )
  loadModels;

  /// Opens the STT provider editor and returns one validated configuration.
  static Future<_SttConfigEditResult?> show({
    required BuildContext context,
    required core_proxy.SttConfig? config,
    required List<core_proxy.SttProviderCatalogEntry> providerCatalogEntries,
    required Future<List<core_proxy.AvailableSttModel>> Function(
      String providerTypeId,
    )
    loadModels,
  }) {
    return Navigator.of(context).push<_SttConfigEditResult>(
      MaterialPageRoute<_SttConfigEditResult>(
        fullscreenDialog: true,
        builder: (context) => _SttConfigPage(
          config: config,
          providerCatalogEntries: providerCatalogEntries,
          loadModels: loadModels,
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

  /// Names the service and its shape in the action bar, where the voice editor
  /// names the voice it is about to audition.
  String get _barLabel {
    final name = _selectedProviderChoice?.label ?? _providerType;
    return _isLocalSttProviderType(_providerType)
        ? '$name · 本地模型'
        : '$name · 远程接口';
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

  /// Builds the STT provider configuration form.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final localModel = _isLocalSttProviderType(_providerType);
    final editing = widget.config != null;
    return Scaffold(
      // Pushed editor route: the sheet every other settings page uses, so the
      // wallpaper stays behind the form instead of a flat fill under the bar.
      backgroundColor:
          OperitSurfaceScrim.colorOf(context) ?? colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        leading: IconButton(
          tooltip: '返回',
          onPressed: () => Navigator.of(context).pop(),
          icon: Icon(
            OperitIcons.chevron_left_rounded,
            color: OperitPalette.of(context).ink2,
          ),
        ),
        title: Text(editing ? '编辑 STT 供应商' : '新建 STT 供应商'),
        titleTextStyle: _speechPageTitleStyle(context),
      ),
      // Same bar as the voice editor: the app bar keeps the back button, and
      // saving stays under the thumb below a form that scrolls two screens.
      bottomNavigationBar: _VoiceActionBar(
        label: _barLabel,
        onSave: _loadingModels || _modelLoadError != null ? null : _submit,
        onDelete: editing
            ? () => Navigator.of(context).pop(const _SttConfigRemoved())
            : null,
        deleteLabel: '删除',
        hint: switch (true) {
          _ when _loadingModels => '正在读取模型列表，读完才能保存。',
          _ when _modelLoadError != null => '模型列表加载失败，重新加载后再保存。',
          _ => null,
        },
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
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
                children: <Widget>[
                  Text(
                    editing ? '调整 STT 连接' : '添加 STT 供应商',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '配置语音识别服务、模型和请求字段映射。',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 20),
                  ProviderCatalogChoiceField(
                    label: '供应商类型',
                    choice: _selectedProviderChoice,
                    onTap: _pickProviderType,
                  ),
                  const SizedBox(height: 16),
                  _SpeechProviderSection(
                    title: '基础信息',
                    description: '用于区分不同的语音识别服务与凭据。',
                    children: <Widget>[
                      _field(_nameController, '供应商名称', requiredField: true),
                      if (!localModel) ...<Widget>[
                        _field(
                          _endpointController,
                          'Endpoint',
                          requiredField: true,
                        ),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: ApiKeyTextField(
                            controller: _apiKeyController,
                            labelText: 'API Key',
                          ),
                        ),
                      ],
                      _buildModelField(localModel),
                    ],
                  ),
                  if (!localModel) ...<Widget>[
                    const SizedBox(height: 14),
                    _SpeechProviderSection(
                      title: 'Multipart 请求配置',
                      description: '定义音频、模型、语言字段以及识别文本的 JSON 路径。',
                      children: <Widget>[
                        _field(
                          _fileFieldController,
                          '音频字段名',
                          requiredField: true,
                        ),
                        _field(
                          _modelFieldController,
                          '模型字段名',
                          helperText: '留空表示接口不接收模型参数',
                          onChanged: (_) => setState(() {}),
                        ),
                        _field(_languageFieldController, '语言字段名'),
                        _field(
                          _responsePathController,
                          '识别文本 JSONPath',
                          requiredField: true,
                        ),
                        _field(_headersController, 'Headers JSON', minLines: 3),
                      ],
                    ),
                  ],

                  // Delete moved into the fixed bar so it is reachable from the
                  // top of a form that scrolls well past one screen.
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
