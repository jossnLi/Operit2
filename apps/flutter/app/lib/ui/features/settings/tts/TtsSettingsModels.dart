// ignore_for_file: file_names

part of 'TtsSettingsPanel.dart';

class _TtsSectionData {
  /// Contains only independent TTS configurations and the actual provider catalog.
  const _TtsSectionData({
    required this.configs,
    required this.providerCatalogEntries,
  });

  final List<core_proxy.CoreOperitModelTtsConfigTtsConfig> configs;
  final List<core_proxy.TtsProviderCatalogEntry> providerCatalogEntries;
}

class _SttSectionData {
  const _SttSectionData({
    required this.sttConfigs,
    required this.currentSttConfigId,
    required this.sttProviderCatalogEntries,
  });

  final List<core_proxy.SttConfig> sttConfigs;
  final String? currentSttConfigId;
  final List<core_proxy.SttProviderCatalogEntry> sttProviderCatalogEntries;
}

class _TtsProviderGroup {
  const _TtsProviderGroup({
    required this.key,
    required this.title,
    required this.providerType,
    required this.configs,
  });

  final String key;
  final String title;
  final String providerType;
  final List<core_proxy.CoreOperitModelTtsConfigTtsConfig> configs;
}

class _TtsProviderTypes {
  const _TtsProviderTypes._();

  static const String system = 'SYSTEM_TTS';
  static const String http = 'HTTP_TTS';
  static const String localModel = 'LOCAL_MODEL';
}

bool _isSystemProviderType(String providerType) {
  return providerType.trim().toUpperCase() == _TtsProviderTypes.system;
}

bool _isHttpProviderType(String providerType) {
  return providerType.trim().toUpperCase() == _TtsProviderTypes.http;
}

bool _isLocalModelProviderType(String providerType) {
  return providerType.trim().toUpperCase() == _TtsProviderTypes.localModel;
}

core_proxy.TtsProviderCatalogEntry _requiredTtsProviderCatalog(
  List<core_proxy.TtsProviderCatalogEntry> entries,
  String providerType,
) {
  final normalized = providerType.trim().toUpperCase();
  for (final entry in entries) {
    if (entry.providerTypeId.trim().toUpperCase() == normalized) {
      return entry;
    }
  }
  throw StateError('TTS provider catalog not found: $providerType');
}

bool _ttsProviderCatalogUsesPlaceholder(
  core_proxy.TtsProviderCatalogEntry catalog,
  String name,
) {
  return _templateHasPlaceholder(catalog.defaultEndpoint, name) ||
      _templateHasPlaceholder(catalog.defaultRequestBody, name) ||
      catalog.defaultHeaders.any(
        (header) => _templateHasPlaceholder(header.value, name),
      );
}

bool _ttsConfigUsesPlaceholder(
  core_proxy.CoreOperitModelTtsConfigTtsConfig config,
  String name,
) {
  return _templateHasPlaceholder(config.endpoint, name) ||
      _templateHasPlaceholder(config.requestBody, name) ||
      config.headers.any(
        (header) => _templateHasPlaceholder(header.value, name),
      );
}

bool _templateHasPlaceholder(String template, String name) {
  final needle = '{$name}';
  for (var index = 0; index <= template.length - needle.length; index++) {
    if (template.startsWith(needle, index)) {
      return true;
    }
  }
  return false;
}

List<_TtsProviderGroup> _ttsProviderGroups(
  List<core_proxy.CoreOperitModelTtsConfigTtsConfig> configs,
) {
  final byKey = <String, List<core_proxy.CoreOperitModelTtsConfigTtsConfig>>{};
  for (final config in configs) {
    final key = _ttsProviderGroupKey(config);
    byKey
        .putIfAbsent(
          key,
          () => <core_proxy.CoreOperitModelTtsConfigTtsConfig>[],
        )
        .add(config);
  }
  final groups = <_TtsProviderGroup>[];
  for (final entry in byKey.entries) {
    final first = entry.value.first;
    groups.add(
      _TtsProviderGroup(
        key: entry.key,
        title: first.name,
        providerType: _ttsConfigProviderTypeText(first),
        configs: entry.value..sort(_compareTtsConfig),
      ),
    );
  }
  groups.sort(
    (left, right) =>
        left.title.toLowerCase().compareTo(right.title.toLowerCase()),
  );
  return groups;
}

String _ttsProviderGroupKey(
  core_proxy.CoreOperitModelTtsConfigTtsConfig config,
) {
  return '${config.providerType}\u001F${config.endpoint}\u001F${config.name}';
}

int _compareTtsConfig(
  core_proxy.CoreOperitModelTtsConfigTtsConfig left,
  core_proxy.CoreOperitModelTtsConfigTtsConfig right,
) {
  return _ttsConfigModelVoiceText(
    left,
  ).toLowerCase().compareTo(_ttsConfigModelVoiceText(right).toLowerCase());
}

String _ttsConfigProviderTypeText(
  core_proxy.CoreOperitModelTtsConfigTtsConfig config,
) {
  final endpoint = config.endpoint.trim();
  if (endpoint.isEmpty) {
    return config.providerType;
  }
  return '${config.providerType} · $endpoint';
}

String _ttsConfigModelVoiceText(
  core_proxy.CoreOperitModelTtsConfigTtsConfig config,
) {
  final model = config.model.trim();
  final voice = config.voice.trim();
  if (model.isEmpty && voice.isEmpty) {
    return '系统默认音色';
  }
  if (model.isEmpty) {
    return voice;
  }
  if (voice.isEmpty) {
    return model;
  }
  return '$model · $voice';
}

/// Protects the independent current configuration without reverse actor-usage lookup.
String? _ttsConfigDeleteBlockedReason(
  core_proxy.CoreOperitModelTtsConfigTtsConfig config,
  String currentConfigId,
  AppLocalizations l10n,
) {
  final id = config.id.trim();
  if (id == currentConfigId.trim()) {
    return l10n.settingsTtsCurrentConfigCannotDelete;
  }
  return null;
}

/// Whether this provider group holds the live configuration.
bool _ttsGroupIsCurrent(_TtsProviderGroup group, String currentConfigId) {
  return group.configs.any((config) => config.id == currentConfigId);
}

/// Second line of one provider row: the live voice, or how many voices exist.
String _ttsGroupSubtitle(_TtsProviderGroup group, String currentConfigId) {
  for (final config in group.configs) {
    if (config.id == currentConfigId) {
      return _ttsConfigModelVoiceText(config);
    }
  }
  return '${group.configs.length} 个音色';
}

/// Short, human name for one provider implementation.
String _ttsProviderKindLabel(String providerType) {
  if (_isSystemProviderType(providerType)) {
    return '系统合成';
  }
  if (_isLocalModelProviderType(providerType)) {
    return '本地模型';
  }
  if (_isHttpProviderType(providerType)) {
    return 'HTTP 接口';
  }
  return providerType;
}

/// Second line of one voice row: how it is produced and whether it is live.
/// Second line of one voice: how it is synthesised and how it is shaped.
///
/// The live voice is stated once, by the row's own pill, so this line never
/// repeats the state.
String _ttsVoiceSubtitle(core_proxy.CoreOperitModelTtsConfigTtsConfig config) {
  final parts = <String>[
    if (config.responseFormat.trim().isNotEmpty) config.responseFormat.trim(),
    '${config.speed.toStringAsFixed(2)}×',
  ];
  return parts.join(' · ');
}

/// Second line of one recognition row: what it runs, and whether it is offline.
String _sttRowSubtitle(
  core_proxy.SttConfig config,
  List<core_proxy.SttProviderCatalogEntry> catalogEntries,
) {
  final model = config.model.trim();
  final local = _isLocalSttProviderType(config.providerType);
  if (model.isNotEmpty) {
    return local ? '$model · 离线可用' : model;
  }
  if (local) {
    return '离线可用 · 无网络也能转写';
  }
  if (config.apiKey.trim().isEmpty) {
    return '需要 API Key';
  }
  return _sttProviderDisplayName(catalogEntries, config.providerType);
}

/// Catalog name of one STT provider type, falling back to its id.
String _sttProviderDisplayName(
  List<core_proxy.SttProviderCatalogEntry> entries,
  String providerType,
) {
  final normalized = providerType.trim().toUpperCase();
  for (final entry in entries) {
    if (entry.providerTypeId.trim().toUpperCase() == normalized) {
      return entry.displayName;
    }
  }
  return providerType;
}

/// Returns why an entire TTS provider cannot be deleted.
String? _ttsProviderDeleteBlockedReason(
  List<core_proxy.CoreOperitModelTtsConfigTtsConfig> configs,
  String currentConfigId,
  AppLocalizations l10n,
) {
  for (final config in configs) {
    final reason = _ttsConfigDeleteBlockedReason(config, currentConfigId, l10n);
    if (reason != null) {
      return reason;
    }
  }
  return null;
}

String _availableTtsVoiceTitle(core_proxy.AvailableTtsVoice voice) {
  final displayName = voice.displayName.trim();
  if (displayName.isNotEmpty) {
    return displayName;
  }
  final model = voice.model.trim();
  final voiceName = voice.voice.trim();
  if (model.isEmpty && voiceName.isEmpty) {
    return '系统默认音色';
  }
  if (model.isEmpty) {
    return voiceName;
  }
  if (voiceName.isEmpty) {
    return model;
  }
  return '$model · $voiceName';
}

String _availableTtsVoiceSubtitle(core_proxy.AvailableTtsVoice voice) {
  final labels = <String>[];
  final model = voice.model.trim();
  final voiceName = voice.voice.trim();
  if (model.isNotEmpty) {
    labels.add(model);
  }
  if (voiceName.isNotEmpty) {
    labels.add(voiceName);
  }
  final responseFormat = voice.responseFormat.trim();
  if (responseFormat.isNotEmpty) {
    labels.add(responseFormat);
  }
  labels.add(voice.speed.toStringAsFixed(2));
  final description = voice.description.trim();
  if (description.isNotEmpty) {
    labels.add(description);
  }
  return labels.join(' · ');
}

List<core_proxy.TtsHttpHeader> _decodeHeaders(String raw, String label) {
  final decoded = _decodeJsonList(raw, label);
  return decoded
      .map((item) => core_proxy.TtsHttpHeader.fromJson(item))
      .toList(growable: false);
}

List<core_proxy.TtsHttpResponsePipelineStep> _decodePipeline(
  String raw,
  String label,
) {
  final decoded = _decodeJsonList(raw, label);
  return decoded
      .map((item) {
        final headersValue = item['headers'];
        final headers = headersValue == null
            ? const <core_proxy.TtsHttpHeader>[]
            : (headersValue as List<Object?>)
                  .map(
                    (header) => core_proxy.TtsHttpHeader.fromJson(
                      header as Map<String, Object?>,
                    ),
                  )
                  .toList(growable: false);
        final stepType =
            (item['stepType'] as String?) ?? (item['type'] as String);
        return core_proxy.TtsHttpResponsePipelineStep(
          stepType: stepType,
          path: item['path'] as String,
          headers: headers,
        );
      })
      .toList(growable: false);
}

List<Map<String, Object?>> _decodeJsonList(String raw, String label) {
  final text = raw.isEmpty ? '[]' : raw;
  final decoded = jsonDecode(text);
  if (decoded is! List<Object?>) {
    throw FormatException('$label 必须是数组');
  }
  return decoded
      .map((item) {
        if (item is! Map<String, Object?>) {
          throw FormatException('$label 每一项必须是对象');
        }
        return item;
      })
      .toList(growable: false);
}

String _encodeJsonList(List<Object> value) {
  return const JsonEncoder.withIndent(
    '  ',
  ).convert(value.map((item) => (item as dynamic).toJson()).toList());
}

/// Normalized TTS/STT values derived from an existing Model & AI provider.
class _AiProviderReuseResult {
  const _AiProviderReuseResult({
    required this.providerTypeId,
    required this.name,
    required this.endpoint,
    required this.apiKey,
  });

  final String providerTypeId;
  final String name;
  final String endpoint;
  final String apiKey;
}

/// Extracts the active credential from a Model & AI provider profile.
String _resolveAiProviderApiKey(core_proxy.ProviderProfile profile) {
  if (profile.useMultipleApiKeys && profile.apiKeyPool.isNotEmpty) {
    final pool = profile.apiKeyPool;
    final idx = profile.currentKeyIndex;
    if (idx >= 0 && idx < pool.length && pool[idx].isEnabled) {
      final candidate = pool[idx].key.trim();
      if (candidate.isNotEmpty) return candidate;
    }
    for (final item in pool) {
      if (item.isEnabled && item.key.trim().isNotEmpty) {
        return item.key.trim();
      }
    }
  }
  return profile.apiKey.trim();
}

/// Maps an AI provider profile onto a TTS catalog entry and endpoint.
_AiProviderReuseResult _buildTtsReuseResult(
  core_proxy.ProviderProfile profile,
  List<core_proxy.TtsProviderCatalogEntry> entries,
) {
  final matched = _matchSpeechCatalogEntry<core_proxy.TtsProviderCatalogEntry>(
    profile: profile,
    entries: entries,
    idOf: (entry) => entry.providerTypeId,
    fallbackId: _TtsProviderTypes.http,
    keywordToCatalogId: const <String, String>{
      'DEEPSEEK': 'DEEPSEEK_TTS',
      'SILICONFLOW': 'SILICONFLOW_TTS',
      'ZHIPU': 'ZHIPU_TTS',
      'BIGMODEL': 'ZHIPU_TTS',
      'GROQ': 'GROQ_TTS',
      'MINIMAX': 'MINIMAX_TTS',
      'STEPFUN': 'STEPFUN_TTS',
      'GEMINI': 'GEMINI_TTS',
      'GOOGLE': 'GEMINI_TTS',
      'QWEN': 'QWEN_TTS',
      'DASHSCOPE': 'QWEN_TTS',
      'MIMO': 'MIMO_TTS',
    },
  );
  return _AiProviderReuseResult(
    providerTypeId: matched.providerTypeId,
    name: profile.name.trim().isNotEmpty
        ? profile.name.trim()
        : matched.displayName,
    endpoint: _deriveSpeechEndpoint(
      profile.endpoint,
      catalogDefaultEndpoint: matched.defaultEndpoint,
      audioSuffix: '/audio/speech',
    ),
    apiKey: _resolveAiProviderApiKey(profile),
  );
}

/// Maps an AI provider profile onto an STT catalog entry and endpoint.
_AiProviderReuseResult _buildSttReuseResult(
  core_proxy.ProviderProfile profile,
  List<core_proxy.SttProviderCatalogEntry> entries,
) {
  final matched = _matchSpeechCatalogEntry<core_proxy.SttProviderCatalogEntry>(
    profile: profile,
    entries: entries,
    idOf: (entry) => entry.providerTypeId,
    fallbackId: 'HTTP_STT',
    keywordToCatalogId: const <String, String>{
      'DEEPSEEK': 'DEEPSEEK_STT',
      'SILICONFLOW': 'SILICONFLOW_STT',
      'ZHIPU': 'ZHIPU_STT',
      'BIGMODEL': 'ZHIPU_STT',
      'GROQ': 'GROQ_STT',
    },
  );
  return _AiProviderReuseResult(
    providerTypeId: matched.providerTypeId,
    name: profile.name.trim().isNotEmpty
        ? profile.name.trim()
        : matched.displayName,
    endpoint: _deriveSpeechEndpoint(
      profile.endpoint,
      catalogDefaultEndpoint: matched.defaultEndpoint,
      audioSuffix: '/audio/transcriptions',
    ),
    apiKey: _resolveAiProviderApiKey(profile),
  );
}

T _matchSpeechCatalogEntry<T>({
  required core_proxy.ProviderProfile profile,
  required List<T> entries,
  required String Function(T) idOf,
  required String fallbackId,
  required Map<String, String> keywordToCatalogId,
}) {
  final byId = <String, T>{
    for (final entry in entries) idOf(entry).trim().toUpperCase(): entry,
  };
  final hint = '${profile.providerTypeId} ${profile.endpoint}'.toUpperCase();
  for (final mapEntry in keywordToCatalogId.entries) {
    if (hint.contains(mapEntry.key)) {
      final matched = byId[mapEntry.value];
      if (matched != null) return matched;
    }
  }
  return byId['OPENAI_COMPATIBLE'] ?? byId[fallbackId] ?? entries.first;
}

String _deriveSpeechEndpoint(
  String aiEndpoint, {
  required String catalogDefaultEndpoint,
  required String audioSuffix,
}) {
  final raw = aiEndpoint.trim();
  if (raw.isEmpty) return catalogDefaultEndpoint;
  final aiUri = Uri.tryParse(raw);
  final defaultUri = Uri.tryParse(catalogDefaultEndpoint);
  if (aiUri != null &&
      defaultUri != null &&
      aiUri.host.isNotEmpty &&
      aiUri.host.toLowerCase() == defaultUri.host.toLowerCase()) {
    return catalogDefaultEndpoint;
  }
  var trimmed = raw.endsWith('/') ? raw.substring(0, raw.length - 1) : raw;
  for (final chatSuffix in const <String>[
    '/chat/completions',
    '/completions',
    '/responses',
    '/messages',
  ]) {
    if (trimmed.endsWith(chatSuffix)) {
      trimmed = trimmed.substring(0, trimmed.length - chatSuffix.length);
      return '$trimmed$audioSuffix';
    }
  }
  if (trimmed.endsWith('/v1')) {
    return '$trimmed$audioSuffix';
  }
  if (trimmed.contains('/audio/')) {
    return trimmed;
  }
  return '$trimmed/v1$audioSuffix';
}
