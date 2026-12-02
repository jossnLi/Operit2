// ignore_for_file: file_names

import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../../core/bridge/ProxyCoreRuntimeBridge.dart';
import '../../../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../../../core/proxy/generated/CoreProxyModels.g.dart' as core_proxy;
import '../../../common/components/M3LoadingIndicator.dart';
import '../../../theme/OperitFormStyles.dart';
import '../../../theme/OperitInputDecoration.dart';
import '../../../components/forms/OperitFieldRow.dart';
import '../components/EmptyState.dart';
import '../components/PackageActionBar.dart';
import '../components/PublishFormKit.dart';
import '../market/ArtifactMarketSupport.dart';

import 'package:operit2/ui/common/components/OperitDialog.dart';
import 'package:operit2/ui/common/icons/operit_icons.dart';

class RepoMarketPublishContext {
  const RepoMarketPublishContext({
    required this.entry,
    required this.canEditEntry,
  });

  final core_proxy.MarketEntrySummary entry;
  final bool canEditEntry;
}

class RepoMarketPublishScreen extends StatefulWidget {
  const RepoMarketPublishScreen({
    super.key,
    required this.type,
    this.publishContext,
    GeneratedCoreProxyClients? clients,
  }) : clients =
           clients ?? const GeneratedCoreProxyClients(ProxyCoreRuntimeBridge());

  final String type;
  final RepoMarketPublishContext? publishContext;
  final GeneratedCoreProxyClients clients;

  @override
  State<RepoMarketPublishScreen> createState() =>
      _RepoMarketPublishScreenState();
}

class _RepoMarketPublishScreenState extends State<RepoMarketPublishScreen> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _detailController = TextEditingController();
  final TextEditingController _sourceUrlController = TextEditingController();
  final TextEditingController _refNameController = TextEditingController(
    text: 'main',
  );
  final TextEditingController _installConfigController =
      TextEditingController();
  final TextEditingController _versionController = TextEditingController(
    text: '1.0.0',
  );
  final TextEditingController _formatVerController = TextEditingController();
  final TextEditingController _changelogController = TextEditingController();

  bool _loading = true;
  bool _publishing = false;
  bool _allowPublicUpdates = true;
  String _refType = 'branch';
  String? _categoryId;
  String? _errorMessage;
  List<core_proxy.MarketCategoryInfo> _categories =
      <core_proxy.MarketCategoryInfo>[];

  GeneratedProvidersMarketStatsApiServiceCoreProxy get _market =>
      widget.clients.providersMarketStatsApiService;

  bool get _isContinuationMode => widget.publishContext != null;

  bool get _canEditEntry => widget.publishContext?.canEditEntry ?? true;

  @override
  void initState() {
    super.initState();
    final context = widget.publishContext;
    if (context == null) {
      _formatVerController.text = '${widget.type}_v2';
      if (widget.type == 'a2a') {
        _installConfigController.text = const JsonEncoder.withIndent('  ')
            .convert({
              'a2aAgents': {
                'my_agent': {
                  'url': 'https://example.com',
                  'headers': <String, String>{},
                },
              },
            });
      }
    } else {
      _seedFromEntry(context.entry);
    }
    _loadManifest();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _detailController.dispose();
    _sourceUrlController.dispose();
    _refNameController.dispose();
    _installConfigController.dispose();
    _versionController.dispose();
    _formatVerController.dispose();
    _changelogController.dispose();
    super.dispose();
  }

  /// Loads editable metadata for publishing another repository version.
  void _seedFromEntry(core_proxy.MarketEntrySummary entry) {
    final repoVersion = entry.repoVersion;
    final latestVersion = entry.latestVersion;
    _titleController.text = entry.title;
    _descriptionController.text = entry.description;
    _detailController.text = entry.detail;
    _sourceUrlController.text = entry.source?.url.trim() ?? '';
    _refType = repoVersion?.refType.trim().isNotEmpty == true
        ? repoVersion!.refType.trim()
        : 'branch';
    _refNameController.text = repoVersion?.refName.trim().isNotEmpty == true
        ? repoVersion!.refName.trim()
        : 'main';
    _installConfigController.text =
        repoVersion?.installConfig ?? latestVersion?.installConfig ?? '';
    _versionController.clear();
    _formatVerController.text =
        latestVersion?.formatVer.trim().isNotEmpty == true
        ? latestVersion!.formatVer.trim()
        : '${entry.type}_v2';
    _changelogController.clear();
    _allowPublicUpdates = entry.allowPublicUpdates;
    _categoryId = entry.categoryId;
  }

  Future<void> _loadManifest() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });
    try {
      final manifest = await _market.getManifest();
      if (!mounted) {
        return;
      }
      setState(() {
        _categories = manifest.categories;
        _categoryId ??= manifest.categories.isEmpty
            ? null
            : manifest.categories.first.id;
        _loading = false;
      });
    } catch (error, stackTrace) {
      debugPrint('Failed to load market manifest: $error\n$stackTrace');
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = error.toString();
        _loading = false;
      });
    }
  }

  /// Submits the repository version to the marketplace.
  Future<void> _publish() async {
    if (_publishing) {
      return;
    }
    final title = _titleController.text.trim();
    final description = _descriptionController.text.trim();
    final detail = _detailController.text.trim();
    final categoryId = _categoryId?.trim() ?? '';
    final sourceUrl = _sourceUrlController.text.trim();
    final refName = _refNameController.text.trim();
    final installConfig = _installConfigController.text.trim();
    final version = _versionController.text.trim();
    final formatVer = _formatVerController.text.trim();
    final changelog = _emptyToNull(_changelogController.text);
    final missing = <String>[
      if (_canEditEntry && title.isEmpty) '名称',
      if (_canEditEntry && description.isEmpty) '简介',
      if (_canEditEntry && detail.isEmpty) '详情',
      if (_canEditEntry && categoryId.isEmpty) '分类',
      if (!_isContinuationMode && sourceUrl.isEmpty) 'GitHub 地址',
      if (refName.isEmpty) '引用名称',
      if (installConfig.isEmpty) '安装配置',
      if (version.isEmpty) '版本号',
      if (formatVer.isEmpty) '格式版本',
    ];
    if (missing.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('请填写：${missing.join('、')}'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    setState(() {
      _publishing = true;
    });
    try {
      final response = _isContinuationMode
          ? await _market.publishRepoVersion(
              entryId: widget.publishContext!.entry.id,
              version: version,
              formatVer: formatVer,
              minAppVer: marketMinimumAppVersion,
              maxAppVer: marketMaximumAppVersion,
              changelog: changelog,
              refType: _refType,
              refName: refName,
              installConfig: installConfig,
              entryTitle: _canEditEntry ? title : null,
              entryDescription: _canEditEntry ? description : null,
              entryDetail: _canEditEntry ? detail : null,
              entryCategoryId: _canEditEntry ? categoryId : null,
              entryAllowPublicUpdates: _canEditEntry
                  ? _allowPublicUpdates
                  : null,
            )
          : await _market.publishRepoEntry(
              type: widget.type,
              title: title,
              description: description,
              detail: detail,
              categoryId: categoryId,
              allowPublicUpdates: _allowPublicUpdates,
              sourceUrl: sourceUrl,
              refType: _refType,
              refName: refName,
              installConfig: installConfig,
              version: version,
              formatVer: formatVer,
              minAppVer: marketMinimumAppVersion,
              maxAppVer: marketMaximumAppVersion,
              changelog: changelog,
            );
      if (!mounted) {
        return;
      }
      await showOperitDialog<void>(
        context: context,
        builder: (dialogContext) => OperitDialogScaffold(
          title: _isContinuationMode ? '新版本已提交' : '发布已提交',
          showCloseButton: true,
          actions: <Widget>[
            OperitDialogButton(
              label: '知道了',
              primary: true,
              onTap: () => Navigator.of(dialogContext).pop(),
            ),
          ],
          child: SelectableText(
            'Entry ID: ${response.entryId}\n'
            'Version ID: ${response.versionId}\n\n'
            '审核通过后会进入公开市场。',
          ),
        ),
      );
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (error, stackTrace) {
      debugPrint('Failed to publish ${widget.type}: $error\n$stackTrace');
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString()),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _publishing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final error = _errorMessage;
    final entryFieldsEnabled = !_publishing && _canEditEntry;
    final versionFieldsEnabled = !_publishing;
    return Scaffold(
      backgroundColor: Colors.transparent,
      bottomNavigationBar: (_loading || _errorMessage != null)
          ? null
          : PackageActionBar(
              primary: PackageActionButton(
                label: _isContinuationMode ? '提交新版本' : '提交发布',
                tone: PackageActionTone.primary,
                busy: _publishing,
                onPressed: _publishing ? null : _publish,
              ),
            ),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text(
          _isContinuationMode
              ? '发布 ${_typeLabel(widget.type)} 新版本'
              : '发布 ${_typeLabel(widget.type)}',
        ),
      ),
      body: Builder(
        builder: (context) {
          if (_loading) {
            return const M3LoadingPane();
          }
          if (error != null) {
            return EmptyState(
              icon: OperitIcons.error_outline_rounded,
              title: '加载失败',
              message: error,
              action: TextButton.icon(
                onPressed: _loadManifest,
                icon: const Icon(OperitIcons.refresh_rounded),
                label: const Text('刷新'),
              ),
            );
          }
          // One rule for the whole form: the section heading names the block,
          // the card owns the surface and the separators, and no field draws a
          // frame of its own.
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (_isContinuationMode)
                  _PublishModeNotice(canEditEntry: _canEditEntry),
                const PublishSectionLabel('条目信息'),
                PublishFormCard(
                  children: <Widget>[
                    OperitFieldRow(
                      flat: true,
                      labelWidth: 74,
                      minHeight: 40,
                      label: '名称',
                      child: TextField(
                        controller: _titleController,
                        enabled: entryFieldsEnabled,
                        decoration: operitSettingsFieldDecoration(),
                      ),
                    ),
                    OperitFieldRow(
                      flat: true,
                      labelWidth: 74,
                      minHeight: 40,
                      label: '简介',
                      multiLine: true,
                      child: TextField(
                        controller: _descriptionController,
                        enabled: entryFieldsEnabled,
                        minLines: 2,
                        maxLines: 4,
                        decoration: operitSettingsFieldDecoration(),
                      ),
                    ),
                    OperitFieldRow(
                      flat: true,
                      labelWidth: 74,
                      minHeight: 40,
                      label: '详情',
                      multiLine: true,
                      child: TextField(
                        controller: _detailController,
                        enabled: entryFieldsEnabled,
                        minLines: 4,
                        maxLines: 12,
                        decoration: operitSettingsFieldDecoration(),
                      ),
                    ),
                    OperitFieldRow(
                      flat: true,
                      labelWidth: 74,
                      minHeight: 40,
                      label: '分类',
                      child: OperitFormStyles.dropdownButtonFormField<String>(
                        context,
                        initialValue: _categoryId,
                        style: OperitFormStyles.dropdownTextStyle(context),
                        decoration: operitSettingsFieldDecoration(),
                        items: _categories
                            .map(
                              (category) => DropdownMenuItem<String>(
                                value: category.id,
                                child: Text(
                                  marketCategoryText(
                                    category,
                                    languageCode: Localizations.localeOf(
                                      context,
                                    ).languageCode,
                                  ).name,
                                ),
                              ),
                            )
                            .toList(growable: false),
                        onChanged: entryFieldsEnabled
                            ? (value) => setState(() => _categoryId = value)
                            : null,
                      ),
                    ),
                    PublishSwitchRow(
                      title: '允许所有人发布新版本',
                      subtitle: '登录用户可为该插件提交新版本',
                      value: _allowPublicUpdates,
                      onChanged: entryFieldsEnabled
                          ? (value) =>
                                setState(() => _allowPublicUpdates = value)
                          : null,
                    ),
                  ],
                ),
                const PublishSectionLabel('版本来源'),
                PublishFormCard(
                  children: <Widget>[
                    OperitFieldRow(
                      flat: true,
                      labelWidth: 74,
                      minHeight: 40,
                      label: 'GitHub',
                      child: TextField(
                        controller: _sourceUrlController,
                        enabled: !_publishing && !_isContinuationMode,
                        decoration: operitSettingsFieldDecoration(
                          hint: 'https://github.com/owner/repo/tree/main/path',
                        ),
                      ),
                    ),
                    OperitFieldRow(
                      flat: true,
                      labelWidth: 74,
                      minHeight: 40,
                      label: '引用类型',
                      child: OperitFormStyles.dropdownButtonFormField<String>(
                        context,
                        initialValue: _refType,
                        style: OperitFormStyles.dropdownTextStyle(context),
                        decoration: operitSettingsFieldDecoration(),
                        items: const <DropdownMenuItem<String>>[
                          DropdownMenuItem(
                            value: 'branch',
                            child: Text('branch'),
                          ),
                          DropdownMenuItem(value: 'tag', child: Text('tag')),
                        ],
                        onChanged: versionFieldsEnabled
                            ? (value) {
                                if (value != null) {
                                  setState(() => _refType = value);
                                }
                              }
                            : null,
                      ),
                    ),
                    OperitFieldRow(
                      flat: true,
                      labelWidth: 74,
                      minHeight: 40,
                      label: '引用名称',
                      child: TextField(
                        controller: _refNameController,
                        enabled: versionFieldsEnabled,
                        decoration: operitSettingsFieldDecoration(),
                      ),
                    ),
                    OperitFieldRow(
                      flat: true,
                      labelWidth: 74,
                      minHeight: 40,
                      label: '安装配置',
                      multiLine: true,
                      helperText: 'JSON',
                      child: TextField(
                        controller: _installConfigController,
                        enabled: versionFieldsEnabled,
                        minLines: 5,
                        maxLines: 12,
                        decoration: operitSettingsFieldDecoration(),
                      ),
                    ),
                  ],
                ),
                const PublishSectionLabel('版本信息'),
                PublishFormCard(
                  children: <Widget>[
                    OperitFieldRow(
                      flat: true,
                      labelWidth: 74,
                      minHeight: 40,
                      label: _isContinuationMode ? '新版本号' : '版本号',
                      child: TextField(
                        controller: _versionController,
                        enabled: versionFieldsEnabled,
                        decoration: operitSettingsFieldDecoration(),
                      ),
                    ),
                    OperitFieldRow(
                      flat: true,
                      labelWidth: 74,
                      minHeight: 40,
                      label: '格式版本',
                      child: TextField(
                        controller: _formatVerController,
                        enabled: versionFieldsEnabled,
                        decoration: operitSettingsFieldDecoration(),
                      ),
                    ),
                    OperitFieldRow(
                      flat: true,
                      labelWidth: 74,
                      minHeight: 40,
                      label: '更新说明',
                      multiLine: true,
                      helperText: '可选',
                      child: TextField(
                        controller: _changelogController,
                        enabled: versionFieldsEnabled,
                        minLines: 2,
                        maxLines: 5,
                        decoration: operitSettingsFieldDecoration(),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PublishModeNotice extends StatelessWidget {
  const _PublishModeNotice({required this.canEditEntry});

  final bool canEditEntry;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(
              canEditEntry
                  ? OperitIcons.admin_panel_settings_outlined
                  : OperitIcons.group_add_outlined,
              size: 16,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              canEditEntry
                  ? '你是最初发布者，本次提交可同时更新名称、简介、详情、分类和公开协作开关。'
                  : '你将作为贡献者提交版本内容，不能修改该条目的简介、详情、分类或协作开关。',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontSize: 11,
                height: 1.4,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _typeLabel(String type) {
  return switch (type) {
    'skill' => 'Skill',
    'mcp' => 'MCP',
    'a2a' => 'A2A',
    final value => value,
  };
}

String? _emptyToNull(String value) {
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}
