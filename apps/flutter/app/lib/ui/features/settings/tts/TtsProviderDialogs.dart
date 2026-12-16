// ignore_for_file: file_names

part of 'TtsSettingsPanel.dart';

class _TtsProviderEditValues {
  const _TtsProviderEditValues({
    required this.providerType,
    required this.name,
    required this.endpoint,
    required this.apiKey,
    required this.httpMethod,
    required this.contentType,
    required this.requestBody,
    required this.headers,
    required this.responsePipeline,
  });

  final String providerType;
  final String name;
  final String endpoint;
  final String apiKey;
  final String httpMethod;
  final String contentType;
  final String requestBody;
  final List<core_proxy.TtsHttpHeader> headers;
  final List<core_proxy.TtsHttpResponsePipelineStep> responsePipeline;
}

sealed class _TtsProviderEditResult {
  const _TtsProviderEditResult();
}

class _TtsProviderEditSaved extends _TtsProviderEditResult {
  const _TtsProviderEditSaved(this.values);

  final _TtsProviderEditValues values;
}

class _TtsProviderEditDeleted extends _TtsProviderEditResult {
  const _TtsProviderEditDeleted();
}

class _TtsProviderPage extends StatefulWidget {
  const _TtsProviderPage({
    required this.config,
    required this.providerCatalogEntries,
    required this.deleteBlockedReason,
    this.loadAiProviders,
  });

  final core_proxy.CoreOperitModelTtsConfigTtsConfig config;
  final List<core_proxy.TtsProviderCatalogEntry> providerCatalogEntries;
  final String? deleteBlockedReason;
  final Future<List<core_proxy.ProviderProfile>> Function()? loadAiProviders;

  /// Opens the TTS provider editor and returns the selected provider action.
  static Future<_TtsProviderEditResult?> show({
    required BuildContext context,
    required core_proxy.CoreOperitModelTtsConfigTtsConfig config,
    required List<core_proxy.TtsProviderCatalogEntry> providerCatalogEntries,
    required String? deleteBlockedReason,
    Future<List<core_proxy.ProviderProfile>> Function()? loadAiProviders,
  }) {
    return Navigator.of(context).push<_TtsProviderEditResult>(
      MaterialPageRoute<_TtsProviderEditResult>(
        fullscreenDialog: true,
        builder: (context) => _TtsProviderPage(
          config: config,
          providerCatalogEntries: providerCatalogEntries,
          deleteBlockedReason: deleteBlockedReason,
          loadAiProviders: loadAiProviders,
        ),
      ),
    );
  }

  @override
  State<_TtsProviderPage> createState() => _TtsProviderPageState();
}

class _TtsProviderPageState extends State<_TtsProviderPage> {
  final _formKey = GlobalKey<FormState>();
  late String _providerType;
  late final TextEditingController _nameController;
  late final TextEditingController _endpointController;
  late final TextEditingController _apiKeyController;
  late final TextEditingController _httpMethodController;
  late final TextEditingController _contentTypeController;
  late final TextEditingController _requestBodyController;
  late final TextEditingController _headersController;
  late final TextEditingController _responsePipelineController;
  bool _reuseMode = false;
  bool _advancedExpanded = false;
  bool _loadingAiProviders = false;
  String? _aiProviderError;
  List<core_proxy.ProviderProfile> _aiProviders = const [];
  String? _selectedAiProviderId;

  @override
  void initState() {
    super.initState();
    final config = widget.config;
    _providerType = config.providerType;
    _nameController = TextEditingController(text: config.name);
    _endpointController = TextEditingController(text: config.endpoint);
    _apiKeyController = TextEditingController(text: config.apiKey);
    _httpMethodController = TextEditingController(text: config.httpMethod);
    _contentTypeController = TextEditingController(text: config.contentType);
    _requestBodyController = TextEditingController(text: config.requestBody);
    _headersController = TextEditingController(
      text: _encodeJsonList(config.headers),
    );
    _responsePipelineController = TextEditingController(
      text: _encodeJsonList(config.responsePipeline),
    );
    _advancedExpanded = _isHttpProviderType(config.providerType);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _endpointController.dispose();
    _apiKeyController.dispose();
    _httpMethodController.dispose();
    _contentTypeController.dispose();
    _requestBodyController.dispose();
    _headersController.dispose();
    _responsePipelineController.dispose();
    super.dispose();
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

  /// Applies the provider catalog defaults while preserving the edit page.
  void _applyProviderType(String providerType) {
    final catalog = _requiredTtsProviderCatalog(
      widget.providerCatalogEntries,
      providerType,
    );
    setState(() {
      _providerType = catalog.providerTypeId;
      _nameController.text = catalog.displayName;
      _endpointController.text = catalog.defaultEndpoint;
      _httpMethodController.text = catalog.defaultHttpMethod;
      _contentTypeController.text = catalog.defaultContentType;
      _requestBodyController.text = catalog.defaultRequestBody;
      _headersController.text = _encodeJsonList(catalog.defaultHeaders);
      _responsePipelineController.text = _encodeJsonList(
        catalog.defaultResponsePipeline,
      );
    });
  }

  Future<void> _pickProviderType() async {
    final providerType = await showProviderCatalogChoicePicker(
      context: context,
      choices: _providerChoices,
      selectedId: _providerType,
      title: '选择 TTS 供应商',
      note: '选定后会填入该服务的默认端点、模型与请求格式，可在下一步修改。',
      fallbackId: 'HTTP_TTS',
    );
    if (providerType == null || !mounted) {
      return;
    }
    _applyProviderType(providerType);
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
    final reused = _buildTtsReuseResult(profile, widget.providerCatalogEntries);
    _applyProviderType(reused.providerTypeId);
    setState(() {
      _selectedAiProviderId = profile.id;
      _nameController.text = reused.name;
      _endpointController.text = reused.endpoint;
      if (reused.apiKey.isNotEmpty) {
        _apiKeyController.text = reused.apiKey;
      }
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
    final catalog = _requiredTtsProviderCatalog(
      widget.providerCatalogEntries,
      _providerType,
    );
    setState(() => _endpointController.text = catalog.defaultEndpoint);
  }

  @override
  Widget build(BuildContext context) {
    final palette = _SpeechEditorPalette.of(context);
    final isHttpTts = _isHttpProviderType(_providerType);
    final isSystemTts = _isSystemProviderType(_providerType);
    final isLocalModelTts = _isLocalModelProviderType(_providerType);
    final isRemote = !isSystemTts && !isLocalModelTts;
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
          icon: Icon(OperitIcons.chevron_left_rounded, color: palette.text),
        ),
        title: Text(
          '编辑 TTS 供应商',
          style: TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w600,
            color: palette.text,
          ),
        ),
      ),
      bottomNavigationBar: _SpeechBottomActionBar(
        primaryLabel: '保存',
        onPrimary: _submit,
        secondaryLabel: '删除供应商',
        destructiveSecondary: true,
        onSecondary: widget.deleteBlockedReason == null
            ? _delete
            : () => ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(widget.deleteBlockedReason!)),
              ),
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
                  ProviderCatalogChoiceField(
                    label: '供应商类型',
                    choice: _selectedProviderChoice,
                    onTap: _pickProviderType,
                  ),
                  if (isRemote && widget.loadAiProviders != null) ...<Widget>[
                    const SizedBox(height: 14),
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
                  if (isRemote && _reuseMode) ...<Widget>[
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
                        final r = _buildTtsReuseResult(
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
                  ],
                  const SizedBox(height: 14),
                  _SpeechFormCard(
                    children: <Widget>[
                      _SpeechLabeledField(
                        label: '供应商名称',
                        bottomGap: isRemote ? 12 : 0,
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
                      if (isRemote) ...<Widget>[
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
                          label: 'Endpoint',
                          actionLabel: '恢复默认',
                          onAction: _restoreDefaultEndpoint,
                          bottomGap: 0,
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
                    ],
                  ),
                  if (isHttpTts || isRemote) ...<Widget>[
                    const SizedBox(height: 12),
                    _SpeechAdvancedCollapseRow(
                      title: '高级请求配置',
                      summary:
                          '${_httpMethodController.text.trim().isEmpty ? 'POST' : _httpMethodController.text.trim()} · JSON',
                      expanded: _advancedExpanded,
                      onToggle: () => setState(
                        () => _advancedExpanded = !_advancedExpanded,
                      ),
                      child: Column(
                        children: <Widget>[
                          _SpeechLabeledField(
                            label: 'HTTP 方法',
                            child: TextFormField(
                              controller: _httpMethodController,
                              decoration: _speechInputDecoration(
                                context,
                                hintText: 'POST',
                              ),
                              validator: (v) => (v?.trim().isEmpty ?? true)
                                  ? 'HTTP 方法不能为空'
                                  : null,
                            ),
                          ),
                          _SpeechLabeledField(
                            label: 'Content-Type',
                            child: TextFormField(
                              controller: _contentTypeController,
                              decoration: _speechInputDecoration(
                                context,
                                hintText: 'application/json',
                              ),
                            ),
                          ),
                          _SpeechLabeledField(
                            label: '请求体模板',
                            child: TextFormField(
                              controller: _requestBodyController,
                              minLines: 3,
                              maxLines: 8,
                              decoration: _speechInputDecoration(
                                context,
                                hintText: '请求体模板',
                              ),
                              validator: (v) {
                                final isPost =
                                    _httpMethodController.text
                                        .trim()
                                        .toUpperCase() ==
                                    'POST';
                                if (isHttpTts &&
                                    isPost &&
                                    (v?.trim().isEmpty ?? true)) {
                                  return '请求体模板不能为空';
                                }
                                return null;
                              },
                            ),
                          ),
                          _SpeechLabeledField(
                            label: 'Headers JSON',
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
                          _SpeechLabeledField(
                            label: '响应管道 JSON',
                            bottomGap: 0,
                            child: TextFormField(
                              controller: _responsePipelineController,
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

  /// Returns the explicit request to delete this TTS provider.
  void _delete() {
    Navigator.of(context).pop(const _TtsProviderEditDeleted());
  }

  /// Validates provider fields and returns the saved provider values.
  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    late final List<core_proxy.TtsHttpHeader> headers;
    late final List<core_proxy.TtsHttpResponsePipelineStep> responsePipeline;
    try {
      headers = _isHttpProviderType(_providerType)
          ? _decodeHeaders(_headersController.text.trim(), 'Headers JSON')
          : const <core_proxy.TtsHttpHeader>[];
      responsePipeline = _isHttpProviderType(_providerType)
          ? _decodePipeline(
              _responsePipelineController.text.trim(),
              '响应管道 JSON',
            )
          : const <core_proxy.TtsHttpResponsePipelineStep>[];
    } catch (error) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('$error')));
      return;
    }
    Navigator.of(context).pop(
      _TtsProviderEditSaved(
        _TtsProviderEditValues(
          providerType: _providerType,
          name: _nameController.text.trim(),
          endpoint: _endpointController.text.trim(),
          apiKey: _apiKeyController.text.trim(),
          httpMethod: _httpMethodController.text.trim(),
          contentType: _contentTypeController.text.trim(),
          requestBody: _requestBodyController.text.trim(),
          headers: headers,
          responsePipeline: responsePipeline,
        ),
      ),
    );
  }
}

sealed class _AvailableTtsVoiceSelection {
  const _AvailableTtsVoiceSelection();
}

class _AvailableTtsVoicePicked extends _AvailableTtsVoiceSelection {
  const _AvailableTtsVoicePicked(this.voice);

  final core_proxy.AvailableTtsVoice voice;
}

class _AvailableTtsVoiceCustom extends _AvailableTtsVoiceSelection {
  const _AvailableTtsVoiceCustom();
}

class _AddTtsVoicePage extends StatefulWidget {
  const _AddTtsVoicePage({required this.voices});

  final List<core_proxy.AvailableTtsVoice> voices;

  /// Opens the full-page voice picker; the result is the picked voice, the
  /// custom-voice request, or null when the user backs out.
  static Future<_AvailableTtsVoiceSelection?> show({
    required BuildContext context,
    required List<core_proxy.AvailableTtsVoice> voices,
  }) {
    return Navigator.of(context).push<_AvailableTtsVoiceSelection>(
      MaterialPageRoute<_AvailableTtsVoiceSelection>(
        builder: (context) => _AddTtsVoicePage(voices: voices),
      ),
    );
  }

  @override
  State<_AddTtsVoicePage> createState() => _AddTtsVoicePageState();
}

class _AddTtsVoicePageState extends State<_AddTtsVoicePage> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<core_proxy.AvailableTtsVoice> _filteredVoices() {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) {
      return widget.voices;
    }
    return widget.voices
        .where((voice) {
          final text =
              '${_availableTtsVoiceTitle(voice)} ${_availableTtsVoiceSubtitle(voice)}'
                  .toLowerCase();
          return text.contains(query);
        })
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final filteredVoices = _filteredVoices();
    return Scaffold(
      backgroundColor: palette.page,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        leading: IconButton(
          tooltip: '返回',
          onPressed: () => Navigator.of(context).pop(),
          icon: Icon(OperitIcons.chevron_left_rounded, color: palette.ink2),
        ),
        title: Text(
          '添加音色',
          style: TextStyle(
            fontSize: 15,
            height: 1.2,
            fontWeight: FontWeight.w600,
            letterSpacing: 0,
            color: palette.ink,
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: palette.line)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  filteredVoices.isEmpty
                      ? '这个供应商没有列出可用音色'
                      : '共 ${filteredVoices.length} 个可用音色',
                  style: TextStyle(fontSize: 11.5, color: palette.ink3),
                ),
              ),
              const SizedBox(width: 12),
              TextButton(
                onPressed: () =>
                    Navigator.of(context).pop(const _AvailableTtsVoiceCustom()),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 34),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  foregroundColor: palette.ink2,
                  side: BorderSide(color: palette.line),
                  shape: const StadiumBorder(),
                ),
                child: const Text(
                  '自定义音色',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                  child: TextField(
                    controller: _searchController,
                    style: TextStyle(fontSize: 13.5, color: palette.ink),
                    decoration: InputDecoration(
                      hintText: '搜索音色或模型',
                      hintStyle: TextStyle(fontSize: 13, color: palette.ink3),
                      prefixIcon: Icon(
                        OperitIcons.search_rounded,
                        size: 18,
                        color: palette.ink3,
                      ),
                      isDense: true,
                      filled: true,
                      fillColor: palette.surfaceAlt,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: palette.line),
                      ),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    children: <Widget>[
                      for (final voice in filteredVoices)
                        _VoiceRow(
                          title: _availableTtsVoiceTitle(voice),
                          subtitle: _availableTtsVoiceSubtitle(voice),
                          onTap: () => Navigator.of(
                            context,
                          ).pop(_AvailableTtsVoicePicked(voice)),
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
}

class _CustomTtsVoiceValues {
  const _CustomTtsVoiceValues({required this.model, required this.voice});

  final String model;
  final String voice;
}

class _CustomTtsVoicePage extends StatefulWidget {
  const _CustomTtsVoicePage({
    required this.requireModel,
    required this.requireVoice,
  });

  final bool requireModel;
  final bool requireVoice;

  static Future<_CustomTtsVoiceValues?> show({
    required BuildContext context,
    required bool requireModel,
    required bool requireVoice,
  }) {
    return Navigator.of(context).push<_CustomTtsVoiceValues>(
      MaterialPageRoute<_CustomTtsVoiceValues>(
        builder: (context) => _CustomTtsVoicePage(
          requireModel: requireModel,
          requireVoice: requireVoice,
        ),
      ),
    );
  }

  @override
  State<_CustomTtsVoicePage> createState() => _CustomTtsVoicePageState();
}

class _CustomTtsVoicePageState extends State<_CustomTtsVoicePage> {
  final _formKey = GlobalKey<FormState>();
  final _modelController = TextEditingController();
  final _voiceController = TextEditingController();
  String? _pairError;

  @override
  void dispose() {
    _modelController.dispose();
    _voiceController.dispose();
    super.dispose();
  }

  void _save() {
    setState(() {
      _pairError = null;
    });
    if (!_formKey.currentState!.validate()) {
      return;
    }
    final model = _modelController.text.trim();
    final voice = _voiceController.text.trim();
    if (model.isEmpty && voice.isEmpty) {
      setState(() {
        _pairError = '模型和音色至少填写一项';
      });
      return;
    }
    Navigator.of(
      context,
    ).pop(_CustomTtsVoiceValues(model: model, voice: voice));
  }

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Scaffold(
      backgroundColor: palette.page,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        leading: IconButton(
          tooltip: '返回',
          onPressed: () => Navigator.of(context).pop(),
          icon: Icon(OperitIcons.chevron_left_rounded, color: palette.ink2),
        ),
        title: Text(
          '自定义音色',
          style: TextStyle(
            fontSize: 15,
            height: 1.2,
            fontWeight: FontWeight.w600,
            letterSpacing: 0,
            color: palette.ink,
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: palette.line)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '保存后回到供应商详情',
                  style: TextStyle(fontSize: 11.5, color: palette.ink3),
                ),
              ),
              const SizedBox(width: 12),
              FilledButton(
                onPressed: _save,
                style: FilledButton.styleFrom(
                  backgroundColor: palette.ink,
                  foregroundColor: palette.page,
                  minimumSize: const Size(0, 34),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: const Text('保存'),
              ),
            ],
          ),
        ),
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
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: <Widget>[
                  OperitFieldRow(
                    label: '模型',
                    child: TextFormField(
                      controller: _modelController,
                      decoration: operitSettingsFieldDecoration(hint: '模型'),
                      validator: (value) {
                        final text = value?.trim() ?? '';
                        if (widget.requireModel && text.isEmpty) {
                          return '模型不能为空';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  OperitFieldRow(
                    label: '音色',
                    errorText: _pairError,
                    child: TextFormField(
                      controller: _voiceController,
                      decoration: operitSettingsFieldDecoration(hint: '音色'),
                      validator: (value) {
                        final text = value?.trim() ?? '';
                        if (widget.requireVoice && text.isEmpty) {
                          return '音色不能为空';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    '写进配置后可在详情页继续改，不会重复添加同名音色。',
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.5,
                      color: palette.ink3,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

sealed class _TtsVoiceEditResult {
  const _TtsVoiceEditResult();
}

class _TtsVoiceEditSaved extends _TtsVoiceEditResult {
  const _TtsVoiceEditSaved(this.config);

  final core_proxy.CoreOperitModelTtsConfigTtsConfig config;
}

class _TtsVoiceEditDeleted extends _TtsVoiceEditResult {
  const _TtsVoiceEditDeleted();
}

class _TtsVoiceConfigPage extends StatefulWidget {
  const _TtsVoiceConfigPage({
    required this.config,
    required this.isCurrent,
    required this.deleteBlockedReason,
    required this.onTest,
    required this.onSetCurrent,
  });

  final core_proxy.CoreOperitModelTtsConfigTtsConfig config;
  final bool isCurrent;
  final String? deleteBlockedReason;
  final Future<void> Function() onTest;

  /// Switches the global voice from inside the editor, so the list itself can
  /// stay a plain list of voices without a second control per row.
  final Future<void> Function() onSetCurrent;

  static Future<_TtsVoiceEditResult?> show({
    required BuildContext context,
    required core_proxy.CoreOperitModelTtsConfigTtsConfig config,
    required bool isCurrent,
    required String? deleteBlockedReason,
    required Future<void> Function() onTest,
    required Future<void> Function() onSetCurrent,
  }) {
    // Pushed like the provider editor: one voice carries four parameters plus
    // three actions, which never fitted in an alert dialog without shrinking
    // the fields to the point where the labels collided with the values.
    return Navigator.of(context).push<_TtsVoiceEditResult>(
      MaterialPageRoute<_TtsVoiceEditResult>(
        fullscreenDialog: true,
        builder: (context) => _TtsVoiceConfigPage(
          config: config,
          isCurrent: isCurrent,
          deleteBlockedReason: deleteBlockedReason,
          onTest: onTest,
          onSetCurrent: onSetCurrent,
        ),
      ),
    );
  }

  @override
  State<_TtsVoiceConfigPage> createState() => _TtsVoiceConfigPageState();
}

class _TtsVoiceConfigPageState extends State<_TtsVoiceConfigPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _modelController;
  late final TextEditingController _voiceController;
  late final TextEditingController _formatController;
  late final TextEditingController _speedController;
  bool _testingPlayback = false;

  @override
  void initState() {
    super.initState();
    final config = widget.config;
    _modelController = TextEditingController(text: config.model);
    _voiceController = TextEditingController(text: config.voice);
    _formatController = TextEditingController(text: config.responseFormat);
    _speedController = TextEditingController(text: '${config.speed}');
  }

  @override
  void dispose() {
    _modelController.dispose();
    _voiceController.dispose();
    _formatController.dispose();
    _speedController.dispose();
    super.dispose();
  }

  bool get _requiresModel => _ttsConfigUsesPlaceholder(widget.config, 'model');

  bool get _requiresVoice => _ttsConfigUsesPlaceholder(widget.config, 'voice');

  String get _modelLabel {
    return switch (widget.config.providerType) {
      _TtsProviderTypes.system => '语言标签（可选，例如 zh-CN）',
      _TtsProviderTypes.http => '模型 / Locale',
      _ => '模型',
    };
  }

  String get _voiceLabel {
    return switch (widget.config.providerType) {
      _TtsProviderTypes.system => '系统声音名称（可选）',
      _ => '音色',
    };
  }

  Future<void> _runTest() async {
    setState(() {
      _testingPlayback = true;
    });
    try {
      await widget.onTest();
    } finally {
      if (mounted) {
        setState(() {
          _testingPlayback = false;
        });
      }
    }
  }

  /// Makes this voice the live one, then closes the editor on the same frame.
  Future<void> _setCurrent() async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await widget.onSetCurrent();
    if (!mounted) {
      return;
    }
    navigator.pop();
    messenger.showSnackBar(const SnackBar(content: Text('已切换当前音色')));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Scaffold(
      // Pushed editor route: the sheet the rest of settings already stands on,
      // so the wallpaper keeps running behind the form.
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
        title: const Text('编辑 TTS 音色'),
        titleTextStyle: _speechPageTitleStyle(context),
      ),
      // Every action of this page lives in the bar: the app bar keeps the back
      // button only, so saving stays under the thumb on tall phones.
      bottomNavigationBar: _VoiceActionBar(
        label: '试听 · ${_ttsConfigModelVoiceText(widget.config)}',
        testing: _testingPlayback,
        onTest: _testingPlayback ? null : _runTest,
        onSave: _submit,
        onDelete: widget.deleteBlockedReason == null
            ? () => Navigator.of(context).pop(const _TtsVoiceEditDeleted())
            : null,
        hint: widget.deleteBlockedReason,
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
                    _ttsConfigModelVoiceText(widget.config),
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '调整模型、音频格式与语速；试听只读一句示例，不会保存任何内容。',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 20),
                  _SpeechProviderSection(
                    title: '音色参数',
                    description: '模型与音色名由供应商定义，格式和语速决定输出。',
                    children: <Widget>[
                      _field(
                        _modelController,
                        _modelLabel,
                        requiredField: _requiresModel,
                      ),
                      _field(
                        _voiceController,
                        _voiceLabel,
                        requiredField: _requiresVoice,
                      ),
                      _field(_formatController, '音频格式', requiredField: true),
                      _field(
                        _speedController,
                        '速度',
                        requiredField: true,
                        numberField: true,
                      ),
                    ],
                  ),
                  // Audition, delete and save moved to the fixed bar; only the
                  // switch that changes the app-wide voice stays in the form.
                  if (!widget.isCurrent) ...<Widget>[
                    const SizedBox(height: 14),
                    _VoiceGroup(
                      children: <Widget>[
                        _VoiceRow(
                          title: '设为当前音色',
                          subtitle: '替换全局正在使用的那一个',
                          onTap: _setCurrent,
                        ),
                      ],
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

  Widget _field(
    TextEditingController controller,
    String label, {
    bool requiredField = false,
    bool numberField = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: OperitFieldRow(
        label: label,
        child: TextFormField(
          controller: controller,
          decoration: operitSettingsFieldDecoration(hint: label),
          validator: (value) {
            final text = value?.trim() ?? '';
            if (requiredField && text.isEmpty) {
              return '$label不能为空';
            }
            if (numberField) {
              final parsed = double.tryParse(text);
              if (parsed == null || parsed <= 0) {
                return '$label必须为正数';
              }
            }
            return null;
          },
        ),
      ),
    );
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    final current = widget.config;
    Navigator.of(context).pop(
      _TtsVoiceEditSaved(
        core_proxy.CoreOperitModelTtsConfigTtsConfig(
          id: current.id,
          name: current.name,
          providerType: current.providerType,
          endpoint: current.endpoint,
          apiKey: current.apiKey,
          model: _modelController.text.trim(),
          voice: _voiceController.text.trim(),
          responseFormat: _formatController.text.trim(),
          speed: double.parse(_speedController.text.trim()),
          httpMethod: current.httpMethod,
          requestBody: current.requestBody,
          contentType: current.contentType,
          headers: current.headers,
          responsePipeline: current.responsePipeline,
          createdAt: current.createdAt,
          updatedAt: DateTime.now().millisecondsSinceEpoch,
        ),
      ),
    );
  }
}

class _TtsConfigPage extends StatefulWidget {
  const _TtsConfigPage({
    required this.providerCatalogEntries,
    this.loadAiProviders,
  });

  final List<core_proxy.TtsProviderCatalogEntry> providerCatalogEntries;
  final Future<List<core_proxy.ProviderProfile>> Function()? loadAiProviders;

  static Future<core_proxy.CoreOperitModelTtsConfigTtsConfig?> show({
    required BuildContext context,
    required List<core_proxy.TtsProviderCatalogEntry> providerCatalogEntries,
    Future<List<core_proxy.ProviderProfile>> Function()? loadAiProviders,
  }) {
    return Navigator.of(
      context,
    ).push<core_proxy.CoreOperitModelTtsConfigTtsConfig>(
      MaterialPageRoute<core_proxy.CoreOperitModelTtsConfigTtsConfig>(
        fullscreenDialog: true,
        builder: (context) => _TtsConfigPage(
          providerCatalogEntries: providerCatalogEntries,
          loadAiProviders: loadAiProviders,
        ),
      ),
    );
  }

  @override
  State<_TtsConfigPage> createState() => _TtsConfigPageState();
}

class _TtsConfigPageState extends State<_TtsConfigPage> {
  final _formKey = GlobalKey<FormState>();
  late String _providerType;
  late final TextEditingController _nameController;
  late final TextEditingController _endpointController;
  late final TextEditingController _apiKeyController;
  late final TextEditingController _modelController;
  late final TextEditingController _voiceController;
  late final TextEditingController _formatController;
  late final TextEditingController _speedController;
  late final TextEditingController _httpMethodController;
  late final TextEditingController _contentTypeController;
  late final TextEditingController _requestBodyController;
  late final TextEditingController _headersController;
  late final TextEditingController _responsePipelineController;
  bool _reuseMode = false;
  bool _advancedExpanded = false;
  bool _loadingAiProviders = false;
  String? _aiProviderError;
  List<core_proxy.ProviderProfile> _aiProviders = const [];
  String? _selectedAiProviderId;

  @override
  void initState() {
    super.initState();
    final catalog = _initialTtsCatalog(widget.providerCatalogEntries);
    _providerType = catalog.providerTypeId;
    _nameController = TextEditingController(text: catalog.displayName);
    _endpointController = TextEditingController(text: catalog.defaultEndpoint);
    _apiKeyController = TextEditingController();
    _modelController = TextEditingController(text: catalog.defaultModel);
    _voiceController = TextEditingController();
    _formatController = TextEditingController(
      text: catalog.defaultResponseFormat,
    );
    _speedController = TextEditingController(text: '1.0');
    _httpMethodController = TextEditingController(
      text: catalog.defaultHttpMethod,
    );
    _contentTypeController = TextEditingController(
      text: catalog.defaultContentType,
    );
    _requestBodyController = TextEditingController(
      text: catalog.defaultRequestBody,
    );
    _headersController = TextEditingController(
      text: _encodeJsonList(catalog.defaultHeaders),
    );
    _responsePipelineController = TextEditingController(
      text: _encodeJsonList(catalog.defaultResponsePipeline),
    );
    _advancedExpanded = _isHttpProviderType(_providerType);
  }

  static core_proxy.TtsProviderCatalogEntry _initialTtsCatalog(
    List<core_proxy.TtsProviderCatalogEntry> entries,
  ) {
    for (final preferred in const <String>[
      'SILICONFLOW_TTS',
      'OPENAI_COMPATIBLE',
      _TtsProviderTypes.system,
    ]) {
      for (final entry in entries) {
        if (entry.providerTypeId.trim().toUpperCase() == preferred) {
          return entry;
        }
      }
    }
    return entries.first;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _endpointController.dispose();
    _apiKeyController.dispose();
    _modelController.dispose();
    _voiceController.dispose();
    _formatController.dispose();
    _speedController.dispose();
    _httpMethodController.dispose();
    _contentTypeController.dispose();
    _requestBodyController.dispose();
    _headersController.dispose();
    _responsePipelineController.dispose();
    super.dispose();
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

  void _applyProviderType(String providerType) {
    final catalog = _requiredTtsProviderCatalog(
      widget.providerCatalogEntries,
      providerType,
    );
    setState(() {
      _providerType = catalog.providerTypeId;
      _nameController.text = catalog.displayName;
      _endpointController.text = catalog.defaultEndpoint;
      _modelController.text = catalog.defaultModel;
      _voiceController.clear();
      _formatController.text = catalog.defaultResponseFormat;
      _httpMethodController.text = catalog.defaultHttpMethod;
      _contentTypeController.text = catalog.defaultContentType;
      _requestBodyController.text = catalog.defaultRequestBody;
      _headersController.text = _encodeJsonList(catalog.defaultHeaders);
      _responsePipelineController.text = _encodeJsonList(
        catalog.defaultResponsePipeline,
      );
    });
  }

  Future<void> _pickProviderType() async {
    final providerType = await showProviderCatalogChoicePicker(
      context: context,
      choices: _providerChoices,
      selectedId: _providerType,
      title: '选择 TTS 供应商',
      note: '选定后会填入该服务的默认端点、模型与请求格式，可在下一步修改。',
      fallbackId: 'HTTP_TTS',
    );
    if (providerType == null || !mounted) {
      return;
    }
    _applyProviderType(providerType);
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
    final reused = _buildTtsReuseResult(profile, widget.providerCatalogEntries);
    _applyProviderType(reused.providerTypeId);
    setState(() {
      _selectedAiProviderId = profile.id;
      _nameController.text = reused.name;
      _endpointController.text = reused.endpoint;
      if (reused.apiKey.isNotEmpty) {
        _apiKeyController.text = reused.apiKey;
      }
      _advancedExpanded = _isHttpProviderType(reused.providerTypeId);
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
    final catalog = _requiredTtsProviderCatalog(
      widget.providerCatalogEntries,
      _providerType,
    );
    setState(() => _endpointController.text = catalog.defaultEndpoint);
  }

  List<_SpeechPlatformItem> _buildPlatformItems() {
    const preferredIds = <String>[
      'SILICONFLOW_TTS',
      'OPENAI_COMPATIBLE',
      'DEEPSEEK_TTS',
      'ZHIPU_TTS',
      _TtsProviderTypes.system,
      _TtsProviderTypes.http,
    ];
    final byId = <String, core_proxy.TtsProviderCatalogEntry>{
      for (final e in widget.providerCatalogEntries)
        e.providerTypeId.trim().toUpperCase(): e,
    };
    final picked = <core_proxy.TtsProviderCatalogEntry>[];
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
      if (id == _TtsProviderTypes.system) {
        icon = Icons.smartphone_rounded;
      } else if (id == _TtsProviderTypes.localModel) {
        icon = OperitIcons.memory_rounded;
      } else if (id == _TtsProviderTypes.http) {
        icon = OperitIcons.code_rounded;
      } else {
        icon = null;
      }
      final shortLabel = id == 'OPENAI_COMPATIBLE'
          ? 'OpenAI'
          : id == _TtsProviderTypes.http
          ? '自定义端点'
          : entry.displayName;
      return _SpeechPlatformItem(
        id: entry.providerTypeId,
        label: shortLabel,
        fallbackIcon: icon,
      );
    }).toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final palette = _SpeechEditorPalette.of(context);
    final catalog = _requiredTtsProviderCatalog(
      widget.providerCatalogEntries,
      _providerType,
    );
    final isSystemTts = _isSystemProviderType(_providerType);
    final isHttpTts = _isHttpProviderType(_providerType);
    final isLocalModelTts = _isLocalModelProviderType(_providerType);
    final isRemote = !isSystemTts && !isLocalModelTts;
    final requireModel =
        isLocalModelTts ||
        (!isSystemTts && _ttsProviderCatalogUsesPlaceholder(catalog, 'model'));
    final requireVoice =
        isLocalModelTts ||
        (!isSystemTts && _ttsProviderCatalogUsesPlaceholder(catalog, 'voice'));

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
          icon: Icon(OperitIcons.close_rounded, color: palette.text),
        ),
        title: Text(
          '添加语音合成',
          style: TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w600,
            color: palette.text,
          ),
        ),
      ),
      bottomNavigationBar: _SpeechBottomActionBar(
        primaryLabel: _reuseMode && isRemote ? '确认复用并保存' : '保存并启用',
        onPrimary: _submit,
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
                  if (!_reuseMode || !isRemote) ...<Widget>[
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
                      items: _buildPlatformItems(),
                      selectedId: _providerType,
                      onSelected: (id) {
                        _applyProviderType(id);
                        setState(() {
                          _advancedExpanded = _isHttpProviderType(id);
                        });
                      },
                    ),
                  ],
                  if (isRemote && widget.loadAiProviders != null) ...<Widget>[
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
                  if (isRemote && _reuseMode) ...<Widget>[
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
                        final r = _buildTtsReuseResult(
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
                  ] else ...<Widget>[
                    if (isSystemTts || isLocalModelTts) ...<Widget>[
                      const SizedBox(height: 14),
                      const _SpeechSectionHeader(title: '引擎与音色'),
                      const SizedBox(height: 8),
                    ] else
                      const SizedBox(height: 14),
                  ],
                  _SpeechFormCard(
                    children: <Widget>[
                      if (isRemote && _reuseMode) ...<Widget>[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Expanded(
                              child: _SpeechLabeledField(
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
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _SpeechLabeledField(
                                label: '匹配协议',
                                child: GestureDetector(
                                  onTap: _pickProviderType,
                                  child: Container(
                                    height: 42,
                                    alignment: Alignment.centerLeft,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    decoration: BoxDecoration(
                                      color: palette.inputBg,
                                      borderRadius: BorderRadius.circular(11),
                                      border: Border.all(
                                        color: palette.inputBorder,
                                      ),
                                    ),
                                    child: Text(
                                      _selectedProviderChoice?.label ??
                                          _providerType,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w500,
                                        color: palette.accent,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ] else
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
                      if (isLocalModelTts) ...<Widget>[
                        _SpeechLabeledField(
                          label: '模型 ID@版本',
                          child: TextFormField(
                            controller: _modelController,
                            decoration: _speechInputDecoration(
                              context,
                              hintText: '模型 ID@版本',
                            ),
                            validator: (v) => (v?.trim().isEmpty ?? true)
                                ? '模型 ID@版本不能为空'
                                : null,
                          ),
                        ),
                        _SpeechLabeledField(
                          label: 'Speaker ID',
                          child: TextFormField(
                            controller: _voiceController,
                            decoration: _speechInputDecoration(
                              context,
                              hintText: 'Speaker ID',
                            ),
                            validator: (v) => (v?.trim().isEmpty ?? true)
                                ? 'Speaker ID不能为空'
                                : null,
                          ),
                        ),
                      ] else if (isRemote) ...<Widget>[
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
                          label: _reuseMode ? '语音端点' : 'API 端点',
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
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Expanded(
                              child: _SpeechLabeledField(
                                label: '合成模型',
                                bottomGap: 0,
                                child: TextFormField(
                                  controller: _modelController,
                                  decoration: _speechInputDecoration(
                                    context,
                                    hintText: '模型 / Locale',
                                  ),
                                  validator: requireModel
                                      ? (v) => (v?.trim().isEmpty ?? true)
                                            ? '模型不能为空'
                                            : null
                                      : null,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _SpeechLabeledField(
                                label: '初始音色',
                                bottomGap: 0,
                                child: TextFormField(
                                  controller: _voiceController,
                                  decoration: _speechInputDecoration(
                                    context,
                                    hintText: '音色名称',
                                  ),
                                  validator: requireVoice
                                      ? (v) => (v?.trim().isEmpty ?? true)
                                            ? '音色不能为空'
                                            : null
                                      : null,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ] else ...<Widget>[
                        _SpeechLabeledField(
                          label: '语言标签（可选）',
                          child: TextFormField(
                            controller: _modelController,
                            decoration: _speechInputDecoration(
                              context,
                              hintText: 'zh-CN',
                            ),
                          ),
                        ),
                        _SpeechLabeledField(
                          label: '系统声音名称（可选）',
                          child: TextFormField(
                            controller: _voiceController,
                            decoration: _speechInputDecoration(
                              context,
                              hintText: '留空使用设备默认音色',
                            ),
                          ),
                        ),
                      ],
                      if (isSystemTts || isLocalModelTts)
                        _SpeechLabeledField(
                          label: '默认语速',
                          actionLabel: '${_speedController.text.trim()}x',
                          onAction: () {},
                          bottomGap: 0,
                          child: _SpeechPillSelector<String>(
                            options: const <_SpeechPillOption<String>>[
                              _SpeechPillOption(value: '0.75', label: '0.75x'),
                              _SpeechPillOption(value: '1.0', label: '1.0x'),
                              _SpeechPillOption(value: '1.25', label: '1.25x'),
                              _SpeechPillOption(value: '1.5', label: '1.5x'),
                            ],
                            selectedValue: _speedController.text.trim(),
                            onSelected: (v) =>
                                setState(() => _speedController.text = v),
                          ),
                        ),
                    ],
                  ),
                  if (isSystemTts || isLocalModelTts) ...<Widget>[
                    const SizedBox(height: 10),
                    Text(
                      '使用设备内置语音合成引擎，无需联网、API Key 或 HTTP 请求配置。',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.5,
                        color: palette.textMuted,
                      ),
                    ),
                  ] else if (_reuseMode && _selectedAiProviderId != null) ...<Widget>[
                    const SizedBox(height: 10),
                    Text(
                      '已自动提取所选 AI 供应商的活跃凭据，保存后独立管理音色，不影响 AI 对话配置。',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.5,
                        color: palette.textMuted,
                      ),
                    ),
                  ],
                  if (isRemote) ...<Widget>[
                    const SizedBox(height: 12),
                    _SpeechAdvancedCollapseRow(
                      title: '音频参数与高级请求配置',
                      summary:
                          '${_formatController.text.trim()} · ${_speedController.text.trim()}x',
                      expanded: _advancedExpanded,
                      onToggle: () => setState(
                        () => _advancedExpanded = !_advancedExpanded,
                      ),
                      child: Column(
                        children: <Widget>[
                          _SpeechLabeledField(
                            label: '音频格式',
                            child: _SpeechPillSelector<String>(
                              options: const <_SpeechPillOption<String>>[
                                _SpeechPillOption(value: 'mp3', label: 'mp3'),
                                _SpeechPillOption(value: 'wav', label: 'wav'),
                                _SpeechPillOption(value: 'opus', label: 'opus'),
                              ],
                              selectedValue: _formatController.text
                                  .trim()
                                  .toLowerCase(),
                              onSelected: (v) =>
                                  setState(() => _formatController.text = v),
                            ),
                          ),
                          _SpeechLabeledField(
                            label: '默认语速',
                            child: _SpeechPillSelector<String>(
                              options: const <_SpeechPillOption<String>>[
                                _SpeechPillOption(value: '0.8', label: '0.8x'),
                                _SpeechPillOption(value: '1.0', label: '1.0x'),
                                _SpeechPillOption(value: '1.2', label: '1.2x'),
                              ],
                              selectedValue: _speedController.text.trim(),
                              onSelected: (v) =>
                                  setState(() => _speedController.text = v),
                            ),
                          ),
                          _SpeechLabeledField(
                            label: 'HTTP 方法',
                            child: TextFormField(
                              controller: _httpMethodController,
                              decoration: _speechInputDecoration(
                                context,
                                hintText: 'POST',
                              ),
                              validator: (v) => (v?.trim().isEmpty ?? true)
                                  ? 'HTTP 方法不能为空'
                                  : null,
                            ),
                          ),
                          _SpeechLabeledField(
                            label: 'Content-Type',
                            child: TextFormField(
                              controller: _contentTypeController,
                              decoration: _speechInputDecoration(
                                context,
                                hintText: 'application/json',
                              ),
                            ),
                          ),
                          _SpeechLabeledField(
                            label: '请求体模板',
                            child: TextFormField(
                              controller: _requestBodyController,
                              minLines: 3,
                              maxLines: 8,
                              decoration: _speechInputDecoration(
                                context,
                                hintText: '请求体模板',
                              ),
                              validator: (v) {
                                final isPost =
                                    _httpMethodController.text
                                        .trim()
                                        .toUpperCase() ==
                                    'POST';
                                if (isHttpTts &&
                                    isPost &&
                                    (v?.trim().isEmpty ?? true)) {
                                  return '请求体模板不能为空';
                                }
                                return null;
                              },
                            ),
                          ),
                          _SpeechLabeledField(
                            label: 'Headers JSON',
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
                          _SpeechLabeledField(
                            label: '响应管道 JSON',
                            bottomGap: 0,
                            child: TextFormField(
                              controller: _responsePipelineController,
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

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    final isHttpTts = _isHttpProviderType(_providerType);
    late final List<core_proxy.TtsHttpHeader> headers;
    late final List<core_proxy.TtsHttpResponsePipelineStep> responsePipeline;
    try {
      headers = isHttpTts
          ? _decodeHeaders(_headersController.text.trim(), 'Headers JSON')
          : const <core_proxy.TtsHttpHeader>[];
      responsePipeline = isHttpTts
          ? _decodePipeline(
              _responsePipelineController.text.trim(),
              '响应管道 JSON',
            )
          : const <core_proxy.TtsHttpResponsePipelineStep>[];
    } catch (error) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('$error')));
      return;
    }
    final speed = double.parse(_speedController.text.trim());
    final now = DateTime.now().millisecondsSinceEpoch;
    Navigator.of(context).pop(
      core_proxy.CoreOperitModelTtsConfigTtsConfig(
        id: '',
        name: _nameController.text.trim(),
        providerType: _providerType,
        endpoint: _endpointController.text.trim(),
        apiKey: _apiKeyController.text.trim(),
        model: _modelController.text.trim(),
        voice: _voiceController.text.trim(),
        responseFormat: _formatController.text.trim(),
        speed: speed,
        httpMethod: isHttpTts ? _httpMethodController.text.trim() : 'POST',
        requestBody: isHttpTts ? _requestBodyController.text.trim() : '',
        contentType: isHttpTts
            ? _contentTypeController.text.trim()
            : 'application/json',
        headers: headers,
        responsePipeline: responsePipeline,
        createdAt: now,
        updatedAt: now,
      ),
    );
  }
}

class _SpeechProviderSection extends StatelessWidget {
  const _SpeechProviderSection({
    required this.title,
    required this.description,
    required this.children,
  });

  final String title;
  final String description;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 2),
      decoration: BoxDecoration(
        // The same frosted panel as every card above this editor.
        color: OperitSurfaceScrim.panelTint(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: OperitSurfaceScrim.panelBorder(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            description,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}
