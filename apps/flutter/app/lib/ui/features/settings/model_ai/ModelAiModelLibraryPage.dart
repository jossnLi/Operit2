// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:operit2/core/proxy/generated/CoreProxyClients.g.dart';
import 'package:operit2/core/proxy/generated/CoreProxyModels.g.dart' as core;
import 'package:operit2/ui/components/model_ai/ModelAiIcons.dart';
import 'package:operit2/ui/components/model_ai/ModelAiSurfaces.dart';
import 'package:operit2/ui/features/settings/model/ProviderLogo.dart';

/// Searchable model catalog grouped by provider.
///
/// The provider names double as a filter rail, so the list stays one group deep
/// instead of stacking a card per model. Tapping a row makes that model the
/// conversation model; the current one keeps a filled label instead of a
/// highlighted block, which would read as a second background layer inside the
/// card.
class ModelAiModelLibraryPage extends StatefulWidget {
  const ModelAiModelLibraryPage({
    super.key,
    required this.models,
    required this.clients,
    this.onCreateProvider,
  });

  final List<core.ProviderModelSummary> models;
  final GeneratedCoreProxyClients clients;

  /// Opens the provider editor above this page. The catalog is reloaded when
  /// the callback finishes so a new provider appears without leaving the page.
  final Future<void> Function()? onCreateProvider;

  @override
  State<ModelAiModelLibraryPage> createState() =>
      _ModelAiModelLibraryPageState();
}

class _ModelAiModelLibraryPageState extends State<ModelAiModelLibraryPage> {
  final TextEditingController _search = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  late List<core.ProviderModelSummary> _models;
  bool _searching = false;
  String _query = '';
  String? _providerId;
  String? _chatProviderId;
  String? _chatModelId;
  String? _settingKey;

  @override
  void initState() {
    super.initState();
    _models = widget.models;
    _loadChatBinding();
  }

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Future<void> _loadChatBinding() async {
    try {
      final binding = await widget.clients.preferencesFunctionalConfigManager
          .getModelBindingForFunction(functionType: core.FunctionType.chat);
      if (!mounted) {
        return;
      }
      setState(() {
        _chatProviderId = binding.providerId;
        _chatModelId = binding.modelId;
      });
    } catch (_) {
      // The catalog stays usable when the binding cannot be read.
    }
  }

  Future<void> _reloadCatalog() async {
    try {
      final summaries = await widget.clients.preferencesModelConfigManager
          .getAllModelSummaries();
      if (!mounted) {
        return;
      }
      setState(() => _models = summaries);
      await _loadChatBinding();
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('刷新模型库失败：$error')));
    }
  }

  Future<void> _createProvider() async {
    final onCreateProvider = widget.onCreateProvider;
    if (onCreateProvider == null) {
      return;
    }
    await onCreateProvider();
    await _reloadCatalog();
  }

  Future<void> _setAsChatModel(core.ProviderModelSummary model) async {
    final key = '${model.providerId}:${model.modelId}';
    setState(() => _settingKey = key);
    try {
      await widget.clients.preferencesFunctionalConfigManager
          .setModelForFunction(
            functionType: core.FunctionType.chat,
            providerId: model.providerId,
            modelId: model.modelId,
          );
      if (!mounted) {
        return;
      }
      setState(() {
        _chatProviderId = model.providerId;
        _chatModelId = model.modelId;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('已设为对话模型：${model.modelId}')));
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('设置失败：$error')));
    } finally {
      if (mounted) {
        setState(() => _settingKey = null);
      }
    }
  }

  List<core.ProviderModelSummary> get _visibleModels {
    final query = _query.trim().toLowerCase();
    return _models
        .where((model) {
          if (_providerId != null && model.providerId != _providerId) {
            return false;
          }
          if (query.isEmpty) {
            return true;
          }
          return model.modelId.toLowerCase().contains(query) ||
              model.providerName.toLowerCase().contains(query);
        })
        .toList(growable: false);
  }

  List<_LibraryGroup> get _groups {
    final groups = <String, _LibraryGroup>{};
    for (final model in _visibleModels) {
      final group = groups.putIfAbsent(
        model.providerId,
        () => _LibraryGroup(
          providerId: model.providerId,
          name: model.providerName,
          providerTypeId: model.providerTypeId,
        ),
      );
      group.models.add(model);
    }
    return groups.values.toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    final allGroups = <String, _LibraryGroup>{};
    for (final model in _models) {
      allGroups.putIfAbsent(
        model.providerId,
        () => _LibraryGroup(
          providerId: model.providerId,
          name: model.providerName,
          providerTypeId: model.providerTypeId,
        ),
      );
    }
    final providers = allGroups.values.toList(growable: false);
    final groups = _groups;
    return ModelAiPageScaffold(
      title: '模型库',
      actions: <Widget>[
        _HeaderAction(
          icon: _searching ? ModelAiIcons.close : ModelAiIcons.search,
          tooltip: _searching ? '关闭搜索' : '搜索模型',
          onTap: _toggleSearch,
        ),
        if (widget.onCreateProvider != null)
          _HeaderAction(
            icon: ModelAiIcons.add,
            tooltip: '添加供应商',
            outlined: true,
            onTap: _createProvider,
          ),
      ],
      body: Column(
        children: <Widget>[
          if (_searching) _searchField(context),
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(
                ModelAiMetrics.pagePadding + 2,
                0,
                ModelAiMetrics.pagePadding - 2,
                0,
              ),
              children: <Widget>[
                _tab(
                  context,
                  label: '全部',
                  selected: _providerId == null,
                  onTap: () => setState(() => _providerId = null),
                ),
                for (final provider in providers)
                  _tab(
                    context,
                    label: provider.name,
                    providerTypeId: provider.providerTypeId,
                    selected: _providerId == provider.providerId,
                    onTap: () =>
                        setState(() => _providerId = provider.providerId),
                  ),
              ],
            ),
          ),
          Expanded(
            child: groups.isEmpty
                ? Center(
                    child: Text(
                      '没有匹配的模型',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: palette.textTertiary,
                      ),
                    ),
                  )
                : ListView.builder(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(
                      ModelAiMetrics.pagePadding,
                      0,
                      ModelAiMetrics.pagePadding,
                      32,
                    ),
                    itemCount: groups.length,
                    itemBuilder: (context, index) =>
                        _groupSection(context, groups[index], index == 0),
                  ),
          ),
        ],
      ),
    );
  }

  void _toggleSearch() {
    setState(() {
      _searching = !_searching;
      if (!_searching) {
        _search.clear();
        _query = '';
      }
    });
    if (_searching) {
      _searchFocus.requestFocus();
    } else {
      _searchFocus.unfocus();
    }
  }

  Widget _searchField(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ModelAiMetrics.pagePadding,
        8,
        ModelAiMetrics.pagePadding,
        0,
      ),
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: palette.inset.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: <Widget>[
            Icon(ModelAiIcons.search, size: 14, color: palette.textTertiary),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _search,
                focusNode: _searchFocus,
                textInputAction: TextInputAction.search,
                onChanged: (value) => setState(() => _query = value),
                style: TextStyle(fontSize: 12.8, color: palette.text),
                cursorHeight: 15,
                decoration: InputDecoration(
                  isCollapsed: true,
                  border: InputBorder.none,
                  hintText: '搜索模型或供应商',
                  hintStyle: TextStyle(
                    fontSize: 12.8,
                    color: palette.textTertiary,
                  ),
                ),
              ),
            ),
            if (_query.isNotEmpty)
              GestureDetector(
                onTap: () {
                  _search.clear();
                  setState(() => _query = '');
                },
                child: Icon(
                  ModelAiIcons.close,
                  size: 14,
                  color: palette.textTertiary,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _tab(
    BuildContext context, {
    required String label,
    required bool selected,
    required VoidCallback onTap,
    String? providerTypeId,
  }) {
    final palette = ModelAiPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: CustomPaint(
          painter: selected
              ? _TabUnderlinePainter(
                  color: palette.text,
                  startX: providerTypeId == null ? 0 : 18,
                )
              : null,
          child: SizedBox(
            height: 38,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (providerTypeId != null) ...<Widget>[
                  ProviderLogo(
                    providerTypeId: providerTypeId,
                    fallbackName: label,
                    size: 13,
                    showBackdrop: false,
                    preserveBrandColor: _usesBrandColor(providerTypeId),
                  ),
                  const SizedBox(width: 5),
                ],
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.3,
                    letterSpacing: 0.1,
                    color: selected ? palette.text : palette.textTertiary,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _groupSection(BuildContext context, _LibraryGroup group, bool first) {
    final palette = ModelAiPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: EdgeInsets.fromLTRB(10, first ? 14 : 19, 0, 8),
          child: Row(
            children: <Widget>[
              Transform.translate(
                offset: const Offset(-1.5, 0),
                child: ProviderLogo(
                  providerTypeId: group.providerTypeId,
                  fallbackName: group.name,
                  size: 18,
                  showBackdrop: false,
                  preserveBrandColor: _usesBrandColor(group.providerTypeId),
                ),
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  group.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.4,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.3,
                    color: palette.textSecondary,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                '${group.models.length} 个模型',
                style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 0.2,
                  color: palette.textTertiary,
                ),
              ),
            ],
          ),
        ),
        ModelAiSection(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (
                var index = 0;
                index < group.models.length;
                index++
              ) ...<Widget>[
                if (index > 0)
                  Divider(
                    height: 1,
                    thickness: 1,
                    indent: 10,
                    endIndent: 10,
                    color: palette.border.withValues(alpha: 0.42),
                  ),
                _modelRow(context, group.models[index]),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _modelRow(BuildContext context, core.ProviderModelSummary model) {
    final palette = ModelAiPalette.of(context);
    final key = '${model.providerId}:${model.modelId}';
    final current =
        _chatProviderId == model.providerId && _chatModelId == model.modelId;
    final parts = <String>[
      if (model.context.maxContextLength > 0)
        _formatContext(model.context.maxContextLength),
      if (model.capabilities.directImage) '视觉',
      if (model.capabilities.directAudio) '语音',
      if (model.capabilities.toolCall) '工具',
    ];
    return InkWell(
      onTap: current ? null : () => _setAsChatModel(model),
      child: SizedBox(
        height: 50,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  model.modelId,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.6,
                    letterSpacing: -0.05,
                    fontWeight: current ? FontWeight.w600 : FontWeight.w500,
                    color: palette.text,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              for (var index = 0; index < parts.length; index++) ...<Widget>[
                if (index > 0)
                  Container(
                    width: 2,
                    height: 2,
                    margin: const EdgeInsets.symmetric(horizontal: 5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: palette.textTertiary.withValues(alpha: 0.5),
                    ),
                  ),
                Text(
                  parts[index],
                  style: TextStyle(
                    fontSize: 11.3,
                    letterSpacing: 0.1,
                    color: palette.textTertiary,
                  ),
                ),
              ],
              const SizedBox(width: 6),
              if (_settingKey == key)
                SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.6,
                    color: palette.textTertiary,
                  ),
                )
              else if (current)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: palette.text,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '对话中',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.2,
                      color: palette.background,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// OpenAI's official mark is monochrome, so it follows the surface color
  /// instead of the legacy teal tint; the remaining providers keep their
  /// declared brand color.
  static bool _usesBrandColor(String providerTypeId) =>
      !providerTypeId.startsWith('OPENAI');

  String _formatContext(double value) {
    if (value >= 1_000_000) {
      return '${(value / 1_000_000).toStringAsFixed(1)}M';
    }
    if (value >= 1_000) {
      return '${(value / 1_000).round()}K';
    }
    return value.toStringAsFixed(0);
  }
}

class _LibraryGroup {
  _LibraryGroup({
    required this.providerId,
    required this.name,
    required this.providerTypeId,
  });

  final String providerId;
  final String name;
  final String providerTypeId;
  final List<core.ProviderModelSummary> models = <core.ProviderModelSummary>[];
}

class _HeaderAction extends StatelessWidget {
  const _HeaderAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.outlined = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Tooltip(
        message: tooltip,
        child: InkResponse(
          radius: 20,
          onTap: onTap,
          child: Container(
            width: 32,
            height: 32,
            decoration: outlined
                ? BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: palette.border.withValues(alpha: 0.9),
                    ),
                  )
                : null,
            alignment: Alignment.center,
            child: Icon(icon, size: 17, color: palette.textSecondary),
          ),
        ),
      ),
    );
  }
}

/// Draws the selected underline only beneath the tab label, so a brand glyph
/// does not pull the rule off the text.
class _TabUnderlinePainter extends CustomPainter {
  const _TabUnderlinePainter({required this.color, required this.startX});

  final Color color;
  final double startX;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final rect = Rect.fromLTRB(
      startX,
      size.height - 2,
      size.width,
      size.height,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(1)),
      paint,
    );
  }

  @override
  bool shouldRepaint(_TabUnderlinePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.startX != startX;
}
