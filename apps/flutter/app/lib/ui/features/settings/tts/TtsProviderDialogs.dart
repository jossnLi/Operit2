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
  });

  final core_proxy.CoreOperitModelTtsConfigTtsConfig config;
  final List<core_proxy.TtsProviderCatalogEntry> providerCatalogEntries;
  final String? deleteBlockedReason;

  /// Opens the TTS provider editor and returns the selected provider action.
  static Future<_TtsProviderEditResult?> show({
    required BuildContext context,
    required core_proxy.CoreOperitModelTtsConfigTtsConfig config,
    required List<core_proxy.TtsProviderCatalogEntry> providerCatalogEntries,
    required String? deleteBlockedReason,
  }) {
    return Navigator.of(context).push<_TtsProviderEditResult>(
      MaterialPageRoute<_TtsProviderEditResult>(
        fullscreenDialog: true,
        builder: (context) => _TtsProviderPage(
          config: config,
          providerCatalogEntries: providerCatalogEntries,
          deleteBlockedReason: deleteBlockedReason,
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isHttpTts = _isHttpProviderType(_providerType);
    final isSystemTts = _isSystemProviderType(_providerType);
    final isLocalModelTts = _isLocalModelProviderType(_providerType);
    return Scaffold(
      // Pushed editor route: it now stands on the same sheet as the rest of
      // settings, so an open wallpaper keeps running behind the form instead of
      // stopping at an opaque slab under the top bar.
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
        title: const Text('编辑 TTS 供应商'),
        titleTextStyle: _speechPageTitleStyle(context),
      ),
      // Same bar as the other speech editors: the app bar keeps the back
      // button, and the provider's own name and shape stand where the voice
      // editor names the voice it auditions.
      bottomNavigationBar: _VoiceActionBar(
        label:
            '${_selectedProviderChoice?.label ?? _providerType}'
            ' · ${_ttsProviderKindLabel(_providerType)}',
        onSave: _submit,
        onDelete: widget.deleteBlockedReason == null ? _delete : null,
        deleteLabel: '删除',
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
                    '调整 TTS 连接',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '修改供应商地址、凭据和 HTTP 请求配置。',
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
                    description: '用于区分不同的语音服务与凭据。',
                    children: <Widget>[
                      _field(_nameController, '供应商名称', requiredField: true),
                      if (!isSystemTts && !isLocalModelTts) ...<Widget>[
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
                    ],
                  ),
                  if (isHttpTts) ...<Widget>[
                    const SizedBox(height: 14),
                    _SpeechProviderSection(
                      title: 'HTTP 请求',
                      description: '按供应商接口定义请求体、Headers 和响应解析。',
                      children: <Widget>[
                        _field(
                          _httpMethodController,
                          'HTTP 方法',
                          requiredField: true,
                        ),
                        _field(_contentTypeController, 'Content-Type'),
                        _field(
                          _requestBodyController,
                          '请求体模板',
                          requiredField:
                              _httpMethodController.text.trim().toUpperCase() ==
                              'POST',
                          minLines: 4,
                        ),
                        _field(_headersController, 'Headers JSON', minLines: 3),
                        _field(
                          _responsePipelineController,
                          '响应管道 JSON',
                          minLines: 4,
                        ),
                      ],
                    ),
                  ],
                  // Delete and its blocked reason moved into the fixed bar, so
                  // the form ends on the fields instead of trailing controls.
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
    int minLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: OperitFieldRow(
        label: label,
        multiLine: minLines > 1,
        child: TextFormField(
          controller: controller,
          decoration: operitSettingsFieldDecoration(hint: label),
          minLines: minLines,
          maxLines: minLines == 1 ? 1 : 8,
          validator: (value) {
            final text = value?.trim() ?? '';
            if (requiredField && text.isEmpty) {
              return '$label不能为空';
            }
            return null;
          },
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
  const _TtsConfigPage({required this.providerCatalogEntries});

  final List<core_proxy.TtsProviderCatalogEntry> providerCatalogEntries;

  static Future<core_proxy.CoreOperitModelTtsConfigTtsConfig?> show({
    required BuildContext context,
    required List<core_proxy.TtsProviderCatalogEntry> providerCatalogEntries,
  }) {
    return Navigator.of(
      context,
    ).push<core_proxy.CoreOperitModelTtsConfigTtsConfig>(
      MaterialPageRoute<core_proxy.CoreOperitModelTtsConfigTtsConfig>(
        fullscreenDialog: true,
        builder: (context) =>
            _TtsConfigPage(providerCatalogEntries: providerCatalogEntries),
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

  @override
  void initState() {
    super.initState();
    final catalog = _requiredTtsProviderCatalog(
      widget.providerCatalogEntries,
      _TtsProviderTypes.system,
    );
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final catalog = _requiredTtsProviderCatalog(
      widget.providerCatalogEntries,
      _providerType,
    );
    final isSystemTts = _isSystemProviderType(_providerType);
    final isHttpTts = _isHttpProviderType(_providerType);
    final isLocalModelTts = _isLocalModelProviderType(_providerType);
    final requireModel =
        isLocalModelTts ||
        (!isSystemTts && _ttsProviderCatalogUsesPlaceholder(catalog, 'model'));
    final requireVoice =
        isLocalModelTts ||
        (!isSystemTts && _ttsProviderCatalogUsesPlaceholder(catalog, 'voice'));
    return Scaffold(
      // Creating a provider now stands on the same sheet as editing one, so the
      // wallpaper keeps running behind the form instead of a flat fill.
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
        title: const Text('新建 TTS 供应商'),
        titleTextStyle: _speechPageTitleStyle(context),
      ),
      bottomNavigationBar: _VoiceActionBar(
        label:
            '${_selectedProviderChoice?.label ?? _providerType}'
            ' · ${_ttsProviderKindLabel(_providerType)}',
        onSave: _submit,
        hint: '保存后这个服务和它的第一个音色会一起出现在语音合成列表里。',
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
                    '添加 TTS 供应商',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '配置语音合成服务、音色和输出格式。',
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
                    description: '用于区分不同的语音服务与凭据。',
                    children: <Widget>[
                      _field(_nameController, '供应商名称', requiredField: true),
                      if (isLocalModelTts) ...<Widget>[
                        _field(
                          _modelController,
                          '模型 ID@版本',
                          requiredField: true,
                        ),
                        _field(
                          _voiceController,
                          'Speaker ID',
                          requiredField: true,
                        ),
                      ] else if (!isSystemTts) ...<Widget>[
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
                        _field(
                          _modelController,
                          '模型 / Locale',
                          requiredField: requireModel,
                        ),
                        _field(
                          _voiceController,
                          '音色',
                          requiredField: requireVoice,
                        ),
                      ] else ...<Widget>[
                        _field(_modelController, '语言标签（可选，例如 zh-CN）'),
                        _field(_voiceController, '系统声音名称（可选）'),
                      ],
                    ],
                  ),
                  const SizedBox(height: 14),
                  _SpeechProviderSection(
                    title: '语音参数',
                    description: '设置音频编码和播放速度。',
                    children: <Widget>[
                      _field(_formatController, '音频格式', requiredField: true),
                      _field(
                        _speedController,
                        '速度',
                        requiredField: true,
                        numberField: true,
                      ),
                    ],
                  ),
                  if (isHttpTts) ...<Widget>[
                    const SizedBox(height: 14),
                    _SpeechProviderSection(
                      title: 'HTTP 请求',
                      description: '按供应商接口定义请求体、Headers 和响应解析。',
                      children: <Widget>[
                        _field(
                          _httpMethodController,
                          'HTTP 方法',
                          requiredField: true,
                          onChanged: (_) => setState(() {}),
                        ),
                        _field(_contentTypeController, 'Content-Type'),
                        _field(
                          _requestBodyController,
                          '请求体模板',
                          requiredField:
                              isHttpTts &&
                              _httpMethodController.text.trim().toUpperCase() ==
                                  'POST',
                          minLines: 4,
                        ),
                        _field(_headersController, 'Headers JSON', minLines: 3),
                        _field(
                          _responsePipelineController,
                          '响应管道 JSON',
                          minLines: 4,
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
    int minLines = 1,
    ValueChanged<String>? onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: OperitFieldRow(
        label: label,
        multiLine: minLines > 1,
        child: TextFormField(
          controller: controller,
          decoration: operitSettingsFieldDecoration(hint: label),
          minLines: minLines,
          maxLines: minLines == 1 ? 1 : 8,
          onChanged: onChanged,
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
