// ignore_for_file: file_names

import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:operit2/ui/common/icons/operit_icons.dart';

import '../../../../core/bridge/ProxyCoreRuntimeBridge.dart';
import '../../../../core/proxy/generated/CoreProxyClients.g.dart';

/// Metadata for a built-in provider icon bundled from OpenMinis.
class BuiltInProviderIcon {
  const BuiltInProviderIcon({
    required this.id,
    required this.label,
    required this.keywords,
  });

  final String id;
  final String label;
  final String keywords;

  String get assetPath => 'assets/provider_icons/$id.png';

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return id.contains(q) ||
        label.toLowerCase().contains(q) ||
        keywords.toLowerCase().contains(q);
  }
}

/// Complete built-in provider icon library pulled from OpenMinis (`magpie_icons`).
const List<BuiltInProviderIcon> builtInProviderIcons = <BuiltInProviderIcon>[
  BuiltInProviderIcon(
    id: 'openai',
    label: 'OpenAI',
    keywords: 'chatgpt gpt codex',
  ),
  BuiltInProviderIcon(id: 'claude', label: 'Claude', keywords: 'anthropic'),
  BuiltInProviderIcon(id: 'anthropic', label: 'Anthropic', keywords: 'claude'),
  BuiltInProviderIcon(id: 'gemini', label: 'Gemini', keywords: 'google bard'),
  BuiltInProviderIcon(id: 'deepseek', label: 'DeepSeek', keywords: '深度求索'),
  BuiltInProviderIcon(
    id: 'openrouter',
    label: 'OpenRouter',
    keywords: 'router 聚合',
  ),
  BuiltInProviderIcon(id: 'kimi', label: 'Kimi', keywords: 'moonshot 月之暗面'),
  BuiltInProviderIcon(id: 'moonshot', label: 'Moonshot', keywords: 'kimi 月之暗面'),
  BuiltInProviderIcon(id: 'qwen', label: '通义千问', keywords: 'qwen alibaba 阿里'),
  BuiltInProviderIcon(
    id: 'alibabacloud',
    label: '阿里云',
    keywords: 'alibaba dashscope',
  ),
  BuiltInProviderIcon(id: 'bailian', label: '百炼', keywords: 'aliyun dashscope'),
  BuiltInProviderIcon(
    id: 'zhipu',
    label: '智谱 AI',
    keywords: 'zhipu glm chatglm',
  ),
  BuiltInProviderIcon(id: 'chatglm', label: 'ChatGLM', keywords: 'zhipu 智谱'),
  BuiltInProviderIcon(
    id: 'doubao',
    label: '豆包',
    keywords: 'bytedance volcengine 字节',
  ),
  BuiltInProviderIcon(
    id: 'volcengine',
    label: '火山引擎',
    keywords: 'ark doubao 字节',
  ),
  BuiltInProviderIcon(id: 'grok', label: 'Grok', keywords: 'xai'),
  BuiltInProviderIcon(id: 'xai', label: 'xAI', keywords: 'grok'),
  BuiltInProviderIcon(id: 'groq', label: 'Groq', keywords: 'lpu'),
  BuiltInProviderIcon(id: 'ollama', label: 'Ollama', keywords: 'local 本地'),
  BuiltInProviderIcon(id: 'lmstudio', label: 'LM Studio', keywords: 'local 本地'),
  BuiltInProviderIcon(id: 'vllm', label: 'vLLM', keywords: 'local 推理'),
  BuiltInProviderIcon(id: 'minimax', label: 'MiniMax', keywords: '海螺 abab'),
  BuiltInProviderIcon(id: 'mistral', label: 'Mistral', keywords: 'mixtral'),
  BuiltInProviderIcon(
    id: 'siliconcloud',
    label: '硅基流动',
    keywords: 'siliconflow',
  ),
  BuiltInProviderIcon(id: 'nvidia', label: 'NVIDIA', keywords: 'nim'),
  BuiltInProviderIcon(id: 'novita', label: 'Novita', keywords: 'novitaai'),
  BuiltInProviderIcon(id: 'spark', label: '讯飞星火', keywords: 'xunfei iflytek'),
  BuiltInProviderIcon(id: 'stepfun', label: '阶跃星辰', keywords: 'step'),
  BuiltInProviderIcon(id: 'hunyuan', label: '腾讯混元', keywords: 'tencent'),
  BuiltInProviderIcon(id: 'tencentcloud', label: '腾讯云', keywords: 'hunyuan'),
  BuiltInProviderIcon(id: 'yuanbao', label: '腾讯元宝', keywords: 'tencent'),
  BuiltInProviderIcon(id: 'baichuan', label: '百川智能', keywords: 'baichuan'),
  BuiltInProviderIcon(
    id: 'baiducloud',
    label: '百度智能云',
    keywords: 'qianfan ernie',
  ),
  BuiltInProviderIcon(id: 'wenxin', label: '文心一言', keywords: 'baidu ernie'),
  BuiltInProviderIcon(id: 'yi', label: '零一万物', keywords: '01ai'),
  BuiltInProviderIcon(id: 'sensenova', label: '商汤日日新', keywords: 'sensetime'),
  BuiltInProviderIcon(
    id: 'internlm',
    label: '书生浦语',
    keywords: 'shanghai ai lab',
  ),
  BuiltInProviderIcon(
    id: 'xiaomimimo',
    label: 'Xiaomi MiMo',
    keywords: 'xiaomi 小米',
  ),
  BuiltInProviderIcon(id: 'modelscope', label: '魔搭社区', keywords: 'alibaba'),
  BuiltInProviderIcon(id: 'huaweicloud', label: '华为云', keywords: 'pangu'),
  BuiltInProviderIcon(
    id: 'perplexity',
    label: 'Perplexity',
    keywords: 'pplx sonar',
  ),
  BuiltInProviderIcon(id: 'cohere', label: 'Cohere', keywords: 'command'),
  BuiltInProviderIcon(id: 'meta', label: 'Meta', keywords: 'llama'),
  BuiltInProviderIcon(id: 'gemma', label: 'Gemma', keywords: 'google'),
  BuiltInProviderIcon(id: 'huggingface', label: 'Hugging Face', keywords: 'hf'),
  BuiltInProviderIcon(
    id: 'together',
    label: 'Together AI',
    keywords: 'together',
  ),
  BuiltInProviderIcon(
    id: 'fireworks',
    label: 'Fireworks AI',
    keywords: 'fireworks',
  ),
  BuiltInProviderIcon(id: 'cerebras', label: 'Cerebras', keywords: 'cs'),
  BuiltInProviderIcon(id: 'sambanova', label: 'SambaNova', keywords: 'sn'),
  BuiltInProviderIcon(id: 'deepinfra', label: 'DeepInfra', keywords: 'infra'),
  BuiltInProviderIcon(
    id: 'azure',
    label: 'Azure OpenAI',
    keywords: 'microsoft',
  ),
  BuiltInProviderIcon(id: 'bedrock', label: 'AWS Bedrock', keywords: 'amazon'),
  BuiltInProviderIcon(
    id: 'vertexai',
    label: 'Vertex AI',
    keywords: 'google cloud',
  ),
  BuiltInProviderIcon(
    id: 'cloudflare',
    label: 'Cloudflare',
    keywords: 'workers ai',
  ),
  BuiltInProviderIcon(id: 'vercel', label: 'Vercel', keywords: 'ai sdk'),
  BuiltInProviderIcon(id: 'github', label: 'GitHub Models', keywords: 'github'),
  BuiltInProviderIcon(
    id: 'githubcopilot',
    label: 'GitHub Copilot',
    keywords: 'copilot',
  ),
  BuiltInProviderIcon(id: 'newapi', label: 'New API', keywords: 'oneapi 中转'),
  BuiltInProviderIcon(id: 'aihubmix', label: 'AiHubMix', keywords: '聚合 中转'),
  BuiltInProviderIcon(id: 'cursor', label: 'Cursor', keywords: 'ide'),
  BuiltInProviderIcon(id: 'trae', label: 'Trae', keywords: 'ide'),
  BuiltInProviderIcon(id: 'kiro', label: 'Kiro', keywords: 'aws ide'),
  BuiltInProviderIcon(
    id: 'cherrystudio',
    label: 'Cherry Studio',
    keywords: 'cherry',
  ),
  BuiltInProviderIcon(id: 'antigravity', label: 'Antigravity', keywords: 'agy'),
];

final Map<String, BuiltInProviderIcon> _builtInById =
    <String, BuiltInProviderIcon>{
      for (final icon in builtInProviderIcons) icon.id: icon,
    };

/// Returns the bundled OpenMinis asset path for [iconId], if found.
String? builtInProviderIconAssetPath(String iconId) =>
    _builtInById[iconId]?.assetPath;

/// Fallback mapping from backend `providerTypeId` to bundled OpenMinis PNGs.
const Map<String, String> openMinisFallbackAssets = <String, String>{
  'AIHUBMIX': 'assets/provider_icons/aihubmix.png',
  'ALIPAY_BAILING': 'assets/provider_icons/bailian.png',
  'ALIYUN': 'assets/provider_icons/alibabacloud.png',
  'ANTHROPIC': 'assets/provider_icons/claude.png',
  'ANTHROPIC_CLAUDE': 'assets/provider_icons/claude.png',
  'AZURE': 'assets/provider_icons/azure.png',
  'BAICHUAN': 'assets/provider_icons/baichuan.png',
  'BAIDU': 'assets/provider_icons/baiducloud.png',
  'BAILIAN': 'assets/provider_icons/bailian.png',
  'BEDROCK': 'assets/provider_icons/bedrock.png',
  'CEREBRAS': 'assets/provider_icons/cerebras.png',
  'CLOUDFLARE': 'assets/provider_icons/cloudflare.png',
  'COHERE': 'assets/provider_icons/cohere.png',
  'DEEPINFRA': 'assets/provider_icons/deepinfra.png',
  'DEEPSEEK': 'assets/provider_icons/deepseek.png',
  'DOUBAO': 'assets/provider_icons/doubao.png',
  'FIREWORKS': 'assets/provider_icons/fireworks.png',
  'GEMINI_GENERIC': 'assets/provider_icons/gemini.png',
  'GITHUB': 'assets/provider_icons/github.png',
  'GITHUB_COPILOT': 'assets/provider_icons/githubcopilot.png',
  'GOOGLE': 'assets/provider_icons/gemini.png',
  'GROQ': 'assets/provider_icons/groq.png',
  'HUAWEI': 'assets/provider_icons/huaweicloud.png',
  'HUAWEICLOUD': 'assets/provider_icons/huaweicloud.png',
  'HUGGINGFACE': 'assets/provider_icons/huggingface.png',
  'HUNYUAN': 'assets/provider_icons/hunyuan.png',
  'INTERNLM': 'assets/provider_icons/internlm.png',
  'KIMI': 'assets/provider_icons/kimi.png',
  'LMSTUDIO': 'assets/provider_icons/lmstudio.png',
  'MIMO': 'assets/provider_icons/xiaomimimo.png',
  'MINIMAX': 'assets/provider_icons/minimax.png',
  'MISTRAL': 'assets/provider_icons/mistral.png',
  'MODELSCOPE': 'assets/provider_icons/modelscope.png',
  'MOONSHOT': 'assets/provider_icons/moonshot.png',
  'NEWAPI': 'assets/provider_icons/newapi.png',
  'NOVITA': 'assets/provider_icons/novita.png',
  'NVIDIA': 'assets/provider_icons/nvidia.png',
  'OLLAMA': 'assets/provider_icons/ollama.png',
  'OPENAI': 'assets/provider_icons/openai.png',
  'OPENAI_CODEX': 'assets/provider_icons/openai.png',
  'OPENAI_RESPONSES': 'assets/provider_icons/openai.png',
  'OPENROUTER': 'assets/provider_icons/openrouter.png',
  'PERPLEXITY': 'assets/provider_icons/perplexity.png',
  'QWEN': 'assets/provider_icons/qwen.png',
  'SAMBANOVA': 'assets/provider_icons/sambanova.png',
  'SENSENOVA': 'assets/provider_icons/sensenova.png',
  'SILICONFLOW': 'assets/provider_icons/siliconcloud.png',
  'SILICONCLOUD': 'assets/provider_icons/siliconcloud.png',
  'STEPFUN': 'assets/provider_icons/stepfun.png',
  'TENCENT': 'assets/provider_icons/tencentcloud.png',
  'TOGETHER': 'assets/provider_icons/together.png',
  'VERCEL': 'assets/provider_icons/vercel.png',
  'VERTEXAI': 'assets/provider_icons/vertexai.png',
  'VLLM': 'assets/provider_icons/vllm.png',
  'VOLCENGINE': 'assets/provider_icons/volcengine.png',
  'WENXIN': 'assets/provider_icons/wenxin.png',
  'XAI': 'assets/provider_icons/grok.png',
  'XUNFEI': 'assets/provider_icons/spark.png',
  'YI': 'assets/provider_icons/yi.png',
  'YUANBAO': 'assets/provider_icons/yuanbao.png',
  'ZHIPU': 'assets/provider_icons/zhipu.png',
};

/// Persists per-provider custom icon selections (`builtin:<id>` or `file:<path>`).
class ProviderCustomIconStore {
  ProviderCustomIconStore._();

  static final ProviderCustomIconStore instance = ProviderCustomIconStore._();

  final ValueNotifier<Map<String, String>> notifier =
      ValueNotifier<Map<String, String>>(<String, String>{});

  final Map<String, Uint8List> _memoryBytes = <String, Uint8List>{};
  GeneratedRepositoryRuntimeStorageRepositoryCoreProxy? _storage;
  bool _loaded = false;
  Future<void>? _loading;

  GeneratedRepositoryRuntimeStorageRepositoryCoreProxy _resolvedStorage([
    GeneratedRepositoryRuntimeStorageRepositoryCoreProxy? override,
  ]) {
    if (override != null) {
      _storage = override;
      return override;
    }
    return _storage ??= const GeneratedCoreProxyClients(
      ProxyCoreRuntimeBridge(),
    ).repositoryRuntimeStorageRepository;
  }

  String? iconFor(String? providerId) {
    if (providerId == null || providerId.isEmpty) return null;
    return notifier.value[providerId];
  }

  Uint8List? cachedImageBytes(String fileRef) => _memoryBytes[fileRef];

  Future<void> ensureLoaded({
    GeneratedRepositoryRuntimeStorageRepositoryCoreProxy? runtimeStorage,
  }) async {
    final storage = _resolvedStorage(runtimeStorage);
    if (_loaded) return;
    if (_loading != null) return _loading;
    _loading = _loadInternal(storage);
    try {
      await _loading;
    } finally {
      _loading = null;
    }
  }

  Future<void> _loadInternal(
    GeneratedRepositoryRuntimeStorageRepositoryCoreProxy storage,
  ) async {
    try {
      final dir = await storage.themeAssetsDirPath();
      final indexPath = '$dir/provider_custom_icons.json';
      final base64Content = await storage.readBase64(path: indexPath);
      if (base64Content != null && base64Content.isNotEmpty) {
        final decoded = jsonDecode(utf8.decode(base64Decode(base64Content)));
        if (decoded is Map) {
          final map = <String, String>{};
          for (final entry in decoded.entries) {
            if (entry.key is String && entry.value is String) {
              map[entry.key as String] = entry.value as String;
            }
          }
          notifier.value = Map<String, String>.unmodifiable(map);
          for (final ref in map.values) {
            if (ref.startsWith('file:')) {
              await _preloadFileBytes(storage, ref);
            }
          }
        }
      }
      _loaded = true;
    } catch (_) {
      // Storage may not be ready in lightweight widget tests.
    }
  }

  Future<void> _preloadFileBytes(
    GeneratedRepositoryRuntimeStorageRepositoryCoreProxy storage,
    String fileRef,
  ) async {
    if (_memoryBytes.containsKey(fileRef)) return;
    final path = fileRef.substring(5);
    try {
      final content = await storage.readBase64(path: path);
      if (content != null && content.isNotEmpty) {
        _memoryBytes[fileRef] = base64Decode(content);
      }
    } catch (_) {}
  }

  Future<void> _persist(
    GeneratedRepositoryRuntimeStorageRepositoryCoreProxy storage,
  ) async {
    try {
      final dir = await storage.themeAssetsDirPath();
      final indexPath = '$dir/provider_custom_icons.json';
      final encoded = base64Encode(utf8.encode(jsonEncode(notifier.value)));
      await storage.writeBase64(path: indexPath, base64Content: encoded);
    } catch (_) {}
  }

  Future<void> setCustomIconRef(
    String providerId,
    String? iconRef, {
    GeneratedRepositoryRuntimeStorageRepositoryCoreProxy? runtimeStorage,
  }) async {
    final storage = _resolvedStorage(runtimeStorage);
    await ensureLoaded(runtimeStorage: storage);
    final next = Map<String, String>.from(notifier.value);
    if (iconRef == null || iconRef.isEmpty) {
      next.remove(providerId);
    } else {
      next[providerId] = iconRef;
      if (iconRef.startsWith('file:')) {
        await _preloadFileBytes(storage, iconRef);
      }
    }
    notifier.value = Map<String, String>.unmodifiable(next);
    await _persist(storage);
  }

  Future<String> storePickedImage(
    XFile file, {
    GeneratedRepositoryRuntimeStorageRepositoryCoreProxy? runtimeStorage,
  }) async {
    final storage = _resolvedStorage(runtimeStorage);
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) {
      throw StateError('所选图片内容为空');
    }
    final digest = sha256.convert(bytes).toString().substring(0, 16);
    final dir = await storage.themeAssetsDirPath();
    final path = '$dir/provider_icon_$digest.png';
    await storage.writeBase64(path: path, base64Content: base64Encode(bytes));
    final ref = 'file:$path';
    _memoryBytes[ref] = bytes;
    return ref;
  }
}

/// Bottom sheet allowing users to pick a built-in OpenMinis icon, upload a custom image, or reset.
Future<String?> showProviderIconPickerSheet({
  required BuildContext context,
  String? currentRef,
  GeneratedRepositoryRuntimeStorageRepositoryCoreProxy? runtimeStorage,
}) {
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (sheetContext) => _ProviderIconPickerSheet(
      currentRef: currentRef,
      runtimeStorage: runtimeStorage,
    ),
  );
}

class _ProviderIconPickerSheet extends StatefulWidget {
  const _ProviderIconPickerSheet({this.currentRef, this.runtimeStorage});

  final String? currentRef;
  final GeneratedRepositoryRuntimeStorageRepositoryCoreProxy? runtimeStorage;

  @override
  State<_ProviderIconPickerSheet> createState() =>
      _ProviderIconPickerSheetState();
}

class _ProviderIconPickerSheetState extends State<_ProviderIconPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  bool _uploading = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _pickCustomImage() async {
    if (_uploading) return;
    setState(() => _uploading = true);
    try {
      final file = await ImagePickerPlatform.instance.getImageFromSource(
        source: ImageSource.gallery,
      );
      if (file == null || !mounted) return;
      final ref = await ProviderCustomIconStore.instance.storePickedImage(
        file,
        runtimeStorage: widget.runtimeStorage,
      );
      if (mounted) {
        Navigator.of(context).pop(ref);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('导入图片失败：$error')));
      }
    } finally {
      if (mounted) {
        setState(() => _uploading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final maxHeight = MediaQuery.of(context).size.height * 0.78;
    final filtered = builtInProviderIcons
        .where((icon) => icon.matches(_query))
        .toList(growable: false);

    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            10,
            16,
            16 + MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: scheme.outlineVariant.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '选择供应商图标',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (widget.currentRef != null &&
                      widget.currentRef!.isNotEmpty)
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(''),
                      child: const Text('恢复默认'),
                    ),
                  IconButton(
                    icon: const Icon(OperitIcons.close_rounded, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (value) => setState(() => _query = value),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: '搜索图标（如 OpenAI、Qwen、火山引擎...）',
                        prefixIcon: const Icon(
                          OperitIcons.search_rounded,
                          size: 18,
                        ),
                        filled: true,
                        fillColor: scheme.surfaceContainerHighest.withValues(
                          alpha: 0.55,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: _uploading ? null : _pickCustomImage,
                    icon: _uploading
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(OperitIcons.image_outlined, size: 16),
                    label: const Text('上传图片'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Flexible(
                child: filtered.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 32),
                          child: Text(
                            '未找到匹配的内置图标，可点击右上角「上传图片」自定义',
                            style: TextStyle(color: scheme.onSurfaceVariant),
                          ),
                        ),
                      )
                    : GridView.builder(
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 4,
                              mainAxisSpacing: 10,
                              crossAxisSpacing: 10,
                              childAspectRatio: 0.92,
                            ),
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final icon = filtered[index];
                          final ref = 'builtin:${icon.id}';
                          final selected = widget.currentRef == ref;
                          return InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => Navigator.of(context).pop(ref),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: selected
                                    ? scheme.primary.withValues(alpha: 0.08)
                                    : scheme.surfaceContainerLowest,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: selected
                                      ? scheme.primary
                                      : scheme.outlineVariant.withValues(
                                          alpha: 0.45,
                                        ),
                                  width: selected ? 1.6 : 1,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: <Widget>[
                                  Image.asset(
                                    icon.assetPath,
                                    width: 30,
                                    height: 30,
                                    fit: BoxFit.contain,
                                    filterQuality: FilterQuality.high,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    icon.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: selected
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                      color: selected
                                          ? scheme.primary
                                          : scheme.onSurface,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
