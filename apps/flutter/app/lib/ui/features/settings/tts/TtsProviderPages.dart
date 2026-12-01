// ignore_for_file: file_names

part of 'TtsSettingsPanel.dart';

/// Voices of one TTS provider.
///
/// The list is the page. The live voice is stated in the row's second line
/// instead of a trailing check, so the right edge stays free for the single
/// action that belongs there: audition. Tapping a row edits that voice, where
/// the same line also carries the switch to make it current.
class _TtsProviderDetailPage extends StatefulWidget {
  const _TtsProviderDetailPage({
    required this.clients,
    required this.groupKey,
    required this.title,
    required this.providerCatalogEntries,
  });

  final GeneratedCoreProxyClients clients;
  final String groupKey;
  final String title;
  final List<core_proxy.TtsProviderCatalogEntry> providerCatalogEntries;

  @override
  State<_TtsProviderDetailPage> createState() => _TtsProviderDetailPageState();
}

class _TtsProviderDetailPageState extends State<_TtsProviderDetailPage> {
  Future<List<core_proxy.CoreOperitModelTtsConfigTtsConfig>>? _future;
  String _currentConfigId = '';
  int _voiceCount = 0;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  Future<List<core_proxy.CoreOperitModelTtsConfigTtsConfig>> _load() async {
    final manager = widget.clients.preferencesTtsConfigManager;
    final configs = await manager.getAllTtsConfigs();
    final currentConfigId = await manager.getCurrentTtsConfigId();
    _currentConfigId = currentConfigId;
    for (final group in _ttsProviderGroups(configs)) {
      if (group.key == widget.groupKey) {
        _voiceCount = group.configs.length;
        return group.configs;
      }
    }
    _voiceCount = 0;
    return const <core_proxy.CoreOperitModelTtsConfigTtsConfig>[];
  }

  Future<void> _setCurrent(String id) async {
    final currentConfigId = await widget.clients.preferencesTtsConfigManager
        .setCurrentTtsConfigId(id: id);
    if (!mounted) {
      return;
    }
    setState(() {
      _currentConfigId = currentConfigId;
    });
  }

  Future<void> _test(
    core_proxy.CoreOperitModelTtsConfigTtsConfig config,
  ) async {
    final configId = config.id.trim();
    if (configId.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('TTS 配置 ID 为空，不能试听')));
      return;
    }
    try {
      await TtsPlaybackController.instance.speakWithConfig(
        bridge: widget.clients.bridge,
        ttsConfigId: configId,
        text: _ttsTestText,
        title: '试听 · ${_ttsConfigModelVoiceText(config)}',
        interrupt: true,
      );
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('已开始播放 TTS 试听')));
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('TTS 试听失败：$error')));
    }
  }

  Future<void> _save(
    core_proxy.CoreOperitModelTtsConfigTtsConfig config,
  ) async {
    final manager = widget.clients.preferencesTtsConfigManager;
    if (config.id.isEmpty) {
      await manager.createTtsConfig(config: config);
    } else {
      await manager.updateTtsConfig(config: config);
    }
    _reload();
  }

  Future<void> _openVoice(
    core_proxy.CoreOperitModelTtsConfigTtsConfig config,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final current = config.id == _currentConfigId;
    final result = await _TtsVoiceConfigDialog.show(
      context: context,
      config: config,
      isCurrent: current,
      deleteBlockedReason: _ttsConfigDeleteBlockedReason(
        config,
        _currentConfigId,
        l10n,
      ),
      onTest: () => _test(config),
      onSetCurrent: () => _setCurrent(config.id),
    );
    if (result == null) {
      return;
    }
    switch (result) {
      case _TtsVoiceEditSaved(:final config):
        await _save(config);
      case _TtsVoiceEditDeleted():
        if (_voiceCount <= 1) {
          if (!mounted) {
            return;
          }
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('这是该供应商唯一的音色，请改用「删除供应商」')),
          );
          return;
        }
        await _deleteVoice(config);
    }
  }

  Future<void> _deleteVoice(
    core_proxy.CoreOperitModelTtsConfigTtsConfig config,
  ) async {
    try {
      await widget.clients.preferencesTtsConfigManager.deleteTtsConfig(
        id: config.id,
      );
      _reload();
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('删除 TTS 音色失败：$error')));
    }
  }

  Future<void> _addVoice(
    core_proxy.CoreOperitModelTtsConfigTtsConfig providerConfig,
    List<core_proxy.CoreOperitModelTtsConfigTtsConfig> configs,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final manager = widget.clients.preferencesTtsConfigManager;
      final voices = await manager.getAvailableTtsVoices(
        providerConfigId: providerConfig.id,
      );
      final existingVoiceKeys = configs
          .map((config) => _ttsVoiceKey(config.model, config.voice))
          .toSet();
      final selectableVoices = voices
          .where(
            (voice) => !existingVoiceKeys.contains(
              _ttsVoiceKey(voice.model, voice.voice),
            ),
          )
          .toList(growable: false);
      if (!mounted) {
        return;
      }
      final selection = await _AvailableTtsVoiceDialog.show(
        context: context,
        voices: selectableVoices,
      );
      if (selection == null) {
        return;
      }
      switch (selection) {
        case _AvailableTtsVoicePicked(:final voice):
          await manager.addTtsVoiceFromAvailable(
            providerConfigId: providerConfig.id,
            model: voice.model,
            voice: voice.voice,
          );
          _reload();
        case _AvailableTtsVoiceCustom():
          if (!mounted) {
            return;
          }
          final custom = await _CustomTtsVoiceDialog.show(
            context: context,
            requireModel: _ttsConfigUsesPlaceholder(providerConfig, 'model'),
            requireVoice: _ttsConfigUsesPlaceholder(providerConfig, 'voice'),
          );
          if (custom == null || !mounted) {
            return;
          }
          await manager.createCustomTtsVoice(
            providerConfigId: providerConfig.id,
            model: custom.model,
            voice: custom.voice,
          );
          _reload();
      }
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text('$error')));
    }
  }

  String _ttsVoiceKey(String model, String voice) {
    return '${model.trim()}\u0000${voice.trim()}';
  }

  /// Edits the provider credentials that every voice of this group shares.
  ///
  /// Saving pops back to the list: the provider name is part of the group key,
  /// so the page it was opened from may no longer describe the same group.
  Future<void> _editProvider(
    List<core_proxy.CoreOperitModelTtsConfigTtsConfig> configs,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final result = await _TtsProviderDialog.show(
      context: context,
      config: configs.first,
      providerCatalogEntries: widget.providerCatalogEntries,
      deleteBlockedReason: _ttsProviderDeleteBlockedReason(
        configs,
        _currentConfigId,
        l10n,
      ),
    );
    if (result == null || !mounted) {
      return;
    }
    switch (result) {
      case _TtsProviderEditSaved(:final values):
        final manager = widget.clients.preferencesTtsConfigManager;
        final now = DateTime.now().millisecondsSinceEpoch;
        for (final config in configs) {
          await manager.updateTtsConfig(
            config: core_proxy.CoreOperitModelTtsConfigTtsConfig(
              id: config.id,
              name: values.name,
              providerType: values.providerType,
              endpoint: values.endpoint,
              apiKey: values.apiKey,
              model: config.model,
              voice: config.voice,
              responseFormat: config.responseFormat,
              speed: config.speed,
              httpMethod: values.httpMethod,
              requestBody: values.requestBody,
              contentType: values.contentType,
              headers: values.headers,
              responsePipeline: values.responsePipeline,
              createdAt: config.createdAt,
              updatedAt: now,
            ),
          );
        }
        if (!mounted) {
          return;
        }
        Navigator.of(context).pop();
      case _TtsProviderEditDeleted():
        await _confirmDeleteProvider(configs);
    }
  }

  /// Confirms deletion of every voice configuration that belongs to the group.
  Future<void> _confirmDeleteProvider(
    List<core_proxy.CoreOperitModelTtsConfigTtsConfig> configs,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final name = configs.first.name;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => _SpeechDialog(
        title: l10n.settingsTtsDeleteProvider,
        description: l10n.settingsTtsDeleteProviderConfirm(
          name,
          configs.length,
        ),
        maxHeight: 320,
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: ModelAiPalette.of(context).danger,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }
    final blockedReason = _ttsProviderDeleteBlockedReason(
      configs,
      _currentConfigId,
      l10n,
    );
    if (blockedReason != null) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(blockedReason)));
      return;
    }
    try {
      final manager = widget.clients.preferencesTtsConfigManager;
      for (final config in configs) {
        await manager.deleteTtsConfig(id: config.id);
      }
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.settingsTtsDeleteProviderFailed('$error'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ModelAiPageScaffold(
      title: widget.title,
      body: FutureBuilder<List<core_proxy.CoreOperitModelTtsConfigTtsConfig>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const _VoiceSectionLoading();
          }
          if (snapshot.hasError) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: ModelAiInlineError(
                message: '无法读取音色：${snapshot.error}',
                onRetry: _reload,
              ),
            );
          }
          final configs = snapshot.data!;
          if (configs.isEmpty) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
              child: Text(
                '这个供应商已经没有音色了。',
                style: TextStyle(
                  fontSize: 13.5,
                  color: ModelAiPalette.of(context).textSecondary,
                ),
              ),
            );
          }
          return _buildVoices(context, configs);
        },
      ),
    );
  }

  Widget _buildVoices(
    BuildContext context,
    List<core_proxy.CoreOperitModelTtsConfigTtsConfig> configs,
  ) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: <Widget>[
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: ModelAiMetrics.maxContentWidth,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _VoiceSegmented(
                  labels: const <String>['音色', '连接'],
                  index: _tab,
                  onChanged: (index) => setState(() => _tab = index),
                ),
                const SizedBox(height: 14),
                if (_tab == 0)
                  ..._buildVoiceList(configs)
                else
                  ..._buildConnectionList(configs),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// The voices of this provider: one row each, editing one tap in.
  List<Widget> _buildVoiceList(
    List<core_proxy.CoreOperitModelTtsConfigTtsConfig> configs,
  ) {
    return <Widget>[
      _VoiceGroup(
        children: <Widget>[
          for (final config in configs)
            _VoiceRow(
              title: _ttsConfigModelVoiceText(config),
              subtitle: _ttsVoiceSubtitle(config),
              isCurrent: config.id == _currentConfigId,
              onTap: () => _openVoice(config),
            ),
          _VoiceAddRow(
            label: '添加音色',
            tooltip: '添加音色',
            onTap: () => _addVoice(configs.first, configs),
          ),
        ],
      ),
      const SizedBox(height: 14),
      const _VoiceFootNote(
        '点音色可改参数、设为当前或试听；试听只读一句示例语音，不会保存任何内容。',
      ),
    ];
  }

  /// What every voice here shares: the connection the app talks to.
  List<Widget> _buildConnectionList(
    List<core_proxy.CoreOperitModelTtsConfigTtsConfig> configs,
  ) {
    final provider = configs.first;
    final endpoint = provider.endpoint.trim();
    final responseFormat = provider.responseFormat.trim();
    return <Widget>[
      _VoiceGroup(
        children: <Widget>[
          _VoiceRow(
            title: '供应商类型',
            value: _ttsProviderKindLabel(provider.providerType),
          ),
          _VoiceRow(
            title: '接口地址',
            value: endpoint.isEmpty ? '内置引擎' : endpoint,
          ),
          _VoiceRow(
            title: '返回格式',
            value: responseFormat.isEmpty ? '未声明' : responseFormat,
          ),
          _VoiceRow(
            title: '编辑连接参数',
            onTap: () => _editProvider(configs),
          ),
        ],
      ),
      const SizedBox(height: 16),
      _VoiceDangerRow(
        label: '删除供应商',
        onTap: () => _confirmDeleteProvider(configs),
      ),
      const SizedBox(height: 14),
      const _VoiceFootNote(
        '连接参数由这个供应商下的所有音色共用；改名保存后会退回列表，因为分组跟着名字走。',
      ),
    ];
  }
}
