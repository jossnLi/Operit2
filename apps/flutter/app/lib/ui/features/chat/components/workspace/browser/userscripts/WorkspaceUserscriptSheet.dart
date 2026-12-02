// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'WorkspaceUserscriptModels.dart';
import 'WorkspaceUserscriptStore.dart';

import 'package:operit2/ui/common/components/OperitDialog.dart';
import 'package:operit2/ui/common/icons/operit_icons.dart';
import 'package:operit2/ui/theme/OperitInputDecoration.dart';
import 'package:operit_ui/operit_ui.dart' show OperitPalette, OperitRadii;

class WorkspaceUserscriptSheet extends StatefulWidget {
  const WorkspaceUserscriptSheet({
    super.key,
    required this.store,
    required this.onChanged,
    required this.onReadWorkspaceTextFile,
    required this.onLoadMenuCommands,
    required this.onRunMenuCommand,
  });

  final WorkspaceUserscriptStore store;
  final VoidCallback onChanged;
  final Future<String> Function(String path) onReadWorkspaceTextFile;
  final Future<List<WorkspaceUserscriptMenuCommand>> Function()
  onLoadMenuCommands;
  final Future<void> Function(int index) onRunMenuCommand;

  @override
  State<WorkspaceUserscriptSheet> createState() =>
      _WorkspaceUserscriptSheetState();
}

class _WorkspaceUserscriptSheetState extends State<WorkspaceUserscriptSheet> {
  final TextEditingController _sourceController = TextEditingController();
  final TextEditingController _urlController = TextEditingController();
  final TextEditingController _workspacePathController =
      TextEditingController();
  bool _showInstall = false;
  bool _installingFromUrl = false;
  bool _installingFromWorkspace = false;
  final Set<String> _checkingUpdateIds = <String>{};
  late Future<List<WorkspaceUserscriptMenuCommand>> _menuCommandsFuture;

  /// Starts the menu query for the asynchronous menu section.
  @override
  void initState() {
    super.initState();
    _menuCommandsFuture = widget.onLoadMenuCommands();
  }

  @override
  void dispose() {
    _sourceController.dispose();
    _urlController.dispose();
    _workspacePathController.dispose();
    super.dispose();
  }

  /// Builds the userscript manager and its asynchronous page menu.
  @override
  Widget build(BuildContext context) {
    final scripts = widget.store.items;
    final logs = widget.store.logs;
    final pageRuns = widget.store.pageRuns;
    final palette = OperitPalette.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                Text(
                  '脚本',
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.3,
                    fontWeight: FontWeight.w600,
                    color: palette.ink,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => setState(() => _showInstall = !_showInstall),
                  style: TextButton.styleFrom(
                    foregroundColor: palette.ink2,
                    visualDensity: VisualDensity.compact,
                  ),
                  child: Text(_showInstall ? '收起' : '安装'),
                ),
              ],
            ),
            if (_showInstall) ...<Widget>[
              const SizedBox(height: 4),
              TextField(
                controller: _urlController,
                style: TextStyle(fontSize: 12.5, color: palette.ink),
                decoration: operitSettingsFieldDecoration(
                  hint: 'https://example.com/script.user.js',
                  suffixIcon: IconButton(
                    tooltip: '从 URL 安装',
                    onPressed: _installingFromUrl ? null : _installFromUrl,
                    icon: _installingFromUrl
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            OperitIcons.download_outlined,
                            size: 18,
                            color: palette.ink3,
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _workspacePathController,
                style: TextStyle(fontSize: 12.5, color: palette.ink),
                decoration: operitSettingsFieldDecoration(
                  hint: 'scripts/example.user.js',
                  suffixIcon: IconButton(
                    tooltip: '从工作区文件安装',
                    onPressed: _installingFromWorkspace
                        ? null
                        : _installFromWorkspaceFile,
                    icon: _installingFromWorkspace
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            OperitIcons.file_open_outlined,
                            size: 18,
                            color: palette.ink3,
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _sourceController,
                minLines: 4,
                maxLines: 8,
                style: TextStyle(fontSize: 12.5, color: palette.ink),
                decoration: operitSettingsFieldDecoration(
                  hint: '粘贴 .user.js 内容',
                ),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: OperitDialogButton(
                  label: '安装脚本',
                  primary: true,
                  onTap: _installFromSource,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: <Widget>[
                  _UserscriptMenuCommandSection(
                    commandsFuture: _menuCommandsFuture,
                    onRefresh: _loadMenuCommands,
                    onRun: (command) async {
                      await widget.onRunMenuCommand(command.index);
                      _loadMenuCommands();
                    },
                  ),
                  _UserscriptPageRunSection(pageRuns: pageRuns),
                  if (scripts.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      child: Text(
                        '还没有安装脚本',
                        style: TextStyle(fontSize: 12.5, color: palette.ink3),
                      ),
                    )
                  else
                    for (final script in scripts)
                      _UserscriptScriptRow(
                        script: script,
                        checkingUpdate: _checkingUpdateIds.contains(script.id),
                        canCheckUpdate: widget.store.hasUpdateSource(script),
                        onEnabledChanged: (value) {
                          widget.store.setEnabled(script.id, value);
                          widget.onChanged();
                          setState(() {});
                        },
                        onCheckUpdate: () => _checkUpdate(script.id),
                        onRemove: () {
                          widget.store.remove(script.id);
                          widget.onChanged();
                          setState(() {});
                        },
                      ),
                  if (logs.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 6),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4, left: 2),
                      child: Text(
                        '日志',
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.4,
                          fontWeight: FontWeight.w600,
                          color: palette.ink3,
                        ),
                      ),
                    ),
                    for (final log in logs.take(20))
                      _UserscriptLogRow(log: log),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _installFromUrl() async {
    final url = _urlController.text.trim();
    if (url.isEmpty) {
      return;
    }
    setState(() => _installingFromUrl = true);
    final response = await http.get(Uri.parse(url));
    await _previewAndConfirmSource(response.body, sourceUrl: url);
    if (!mounted) {
      return;
    }
    setState(() {
      _installingFromUrl = false;
    });
  }

  Future<void> _installFromSource() async {
    final source = _sourceController.text;
    if (source.trim().isEmpty) {
      return;
    }
    await _previewAndConfirmSource(source);
  }

  Future<void> _installFromWorkspaceFile() async {
    final path = _workspacePathController.text.trim();
    if (path.isEmpty) {
      return;
    }
    setState(() => _installingFromWorkspace = true);
    final source = await widget.onReadWorkspaceTextFile(path);
    await _previewAndConfirmSource(source, sourceUrl: path);
    if (!mounted) {
      return;
    }
    setState(() => _installingFromWorkspace = false);
  }

  Future<void> _previewAndConfirmSource(
    String source, {
    String? sourceUrl,
  }) async {
    final preview = widget.store.createInstallPreview(
      source,
      sourceUrl: sourceUrl,
    );
    if (!mounted) {
      return;
    }
    final confirmed = await showOperitDialog<bool>(
      context: context,
      builder: (context) {
        return _UserscriptInstallPreviewDialog(preview: preview);
      },
    );
    if (confirmed != true) {
      return;
    }
    final item = widget.store.installFromPreview(preview);
    await widget.store.refreshDependencies(item.id);
    _sourceController.clear();
    _urlController.clear();
    _workspacePathController.clear();
    widget.onChanged();
    if (!mounted) {
      return;
    }
    setState(() => _showInstall = false);
  }

  /// Starts an explicit menu refresh observed by the menu section.
  void _loadMenuCommands() {
    if (!mounted) {
      return;
    }
    setState(() {
      _menuCommandsFuture = widget.onLoadMenuCommands();
    });
  }

  Future<void> _checkUpdate(String id) async {
    setState(() {
      _checkingUpdateIds.add(id);
    });
    await widget.store.checkAndInstallUpdate(id);
    widget.onChanged();
    if (!mounted) {
      return;
    }
    setState(() {
      _checkingUpdateIds.remove(id);
    });
  }
}

class _UserscriptSectionCard extends StatelessWidget {
  const _UserscriptSectionCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border.all(color: palette.lineSoft),
        borderRadius: OperitRadii.surfaceBorder,
      ),
      padding: const EdgeInsets.fromLTRB(14, 16, 16, 12),
      child: child,
    );
  }
}

class _UserscriptSectionTitle extends StatelessWidget {
  const _UserscriptSectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 11.5,
        height: 1.4,
        fontWeight: FontWeight.w600,
        color: OperitPalette.of(context).ink3,
      ),
    );
  }
}

class _UserscriptScriptRow extends StatelessWidget {
  const _UserscriptScriptRow({
    required this.script,
    required this.checkingUpdate,
    required this.canCheckUpdate,
    required this.onEnabledChanged,
    required this.onCheckUpdate,
    required this.onRemove,
  });

  final WorkspaceUserscriptItem script;
  final bool checkingUpdate;
  final bool canCheckUpdate;
  final ValueChanged<bool> onEnabledChanged;
  final VoidCallback onCheckUpdate;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final meta = [
      if (script.metadata.version.isNotEmpty) script.metadata.version,
      if (script.metadata.matches.isNotEmpty)
        script.metadata.matches.join(', '),
      if (script.knownGrants.isNotEmpty) script.knownGrants.join(', '),
      if (script.unknownGrants.isNotEmpty)
        '未知：${script.unknownGrants.join(', ')}',
    ].join(' · ');
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border.all(color: palette.lineSoft),
        borderRadius: OperitRadii.surfaceBorder,
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  script.metadata.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.35,
                    color: palette.ink,
                  ),
                ),
                if (meta.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 3),
                  Text(
                    meta,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.45,
                      color: palette.ink3,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 6),
          _UserscriptItemActions(
            checkingUpdate: checkingUpdate,
            canCheckUpdate: canCheckUpdate,
            onCheckUpdate: onCheckUpdate,
            onRemove: onRemove,
          ),
          Transform.scale(
            scale: 0.8,
            child: Switch(value: script.enabled, onChanged: onEnabledChanged),
          ),
        ],
      ),
    );
  }
}

class _UserscriptLogRow extends StatelessWidget {
  const _UserscriptLogRow({required this.log});

  final WorkspaceUserscriptLogItem log;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(OperitIcons.notes_outlined, size: 15, color: palette.ink3),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  log.scriptName,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: palette.ink2,
                  ),
                ),
                Text(
                  log.message,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.45,
                    color: palette.ink3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _UserscriptItemActions extends StatelessWidget {
  const _UserscriptItemActions({
    required this.checkingUpdate,
    required this.canCheckUpdate,
    required this.onCheckUpdate,
    required this.onRemove,
  });

  final bool checkingUpdate;
  final bool canCheckUpdate;
  final VoidCallback onCheckUpdate;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 74,
      child: Row(
        children: <Widget>[
          IconButton(
            tooltip: '检查更新',
            onPressed: canCheckUpdate && !checkingUpdate ? onCheckUpdate : null,
            icon: checkingUpdate
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(OperitIcons.system_update_alt_rounded, size: 18),
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints.tightFor(width: 34, height: 34),
            padding: EdgeInsets.zero,
          ),
          IconButton(
            tooltip: '删除',
            onPressed: onRemove,
            icon: const Icon(OperitIcons.delete_outline_rounded, size: 18),
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints.tightFor(width: 34, height: 34),
            padding: EdgeInsets.zero,
          ),
        ],
      ),
    );
  }
}

class _UserscriptPageRunSection extends StatelessWidget {
  const _UserscriptPageRunSection({required this.pageRuns});

  final List<WorkspaceUserscriptPageRun> pageRuns;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return _UserscriptSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const _UserscriptSectionTitle('页面运行状态'),
          const SizedBox(height: 6),
          if (pageRuns.isEmpty)
            Text(
              '当前还没有页面运行记录',
              style: TextStyle(fontSize: 12, height: 1.5, color: palette.ink3),
            )
          else
            for (final run in pageRuns.take(8))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Icon(
                        run.status == 'error'
                            ? OperitIcons.error_outline_rounded
                            : OperitIcons.check_circle_outline_rounded,
                        size: 15,
                        color: run.status == 'error'
                            ? palette.bad
                            : palette.ink3,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            run.scriptName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.4,
                              color: palette.ink2,
                            ),
                          ),
                          Text(
                            run.message,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              height: 1.45,
                              color: palette.ink3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

class _UserscriptMenuCommandSection extends StatelessWidget {
  /// Creates a page menu section that renders query failures explicitly.
  const _UserscriptMenuCommandSection({
    required this.commandsFuture,
    required this.onRefresh,
    required this.onRun,
  });

  final Future<List<WorkspaceUserscriptMenuCommand>> commandsFuture;
  final VoidCallback onRefresh;
  final Future<void> Function(WorkspaceUserscriptMenuCommand command) onRun;

  /// Renders loading, error, and successful menu query states separately.
  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return _UserscriptSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const _UserscriptSectionTitle('当前页面菜单'),
              const Spacer(),
              SizedBox(
                width: 28,
                height: 28,
                child: IconButton(
                  tooltip: '刷新菜单',
                  onPressed: onRefresh,
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    OperitIcons.refresh_rounded,
                    size: 17,
                    color: palette.ink3,
                  ),
                ),
              ),
            ],
          ),
          FutureBuilder<List<WorkspaceUserscriptMenuCommand>>(
            future: commandsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.only(bottom: 6, top: 4),
                  child: LinearProgressIndicator(minHeight: 2),
                );
              }
              if (snapshot.hasError) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    '加载脚本菜单失败：${snapshot.error}',
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.5,
                      color: palette.bad,
                    ),
                  ),
                );
              }
              final commands = snapshot.requireData;
              if (commands.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6, top: 2),
                  child: Text(
                    '当前页面没有脚本菜单',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: palette.ink3,
                    ),
                  ),
                );
              }
              return Column(
                children: <Widget>[
                  for (final command in commands)
                    InkWell(
                      onTap: () => onRun(command),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        child: Row(
                          children: <Widget>[
                            Icon(
                              OperitIcons.play_arrow_outlined,
                              size: 16,
                              color: palette.ink3,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    command.caption,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      height: 1.4,
                                      color: palette.ink2,
                                    ),
                                  ),
                                  Text(
                                    command.scriptName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      height: 1.45,
                                      color: palette.ink3,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _UserscriptInstallPreviewDialog extends StatelessWidget {
  const _UserscriptInstallPreviewDialog({required this.preview});

  final WorkspaceUserscriptInstallPreview preview;

  @override
  Widget build(BuildContext context) {
    final theme = OperitPalette.of(context);
    final metadata = preview.metadata;
    return OperitDialogScaffold(
      title: '安装脚本',
      maxWidth: 420,
      showCloseButton: true,
      actions: <Widget>[
        OperitDialogButton(
          label: '取消',
          onTap: () => Navigator.of(context).pop(false),
        ),
        OperitDialogButton(
          label: '安装',
          primary: true,
          onTap: () => Navigator.of(context).pop(true),
        ),
      ],
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              metadata.name,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.4,
                fontWeight: FontWeight.w600,
                color: OperitPalette.of(context).ink,
              ),
            ),
            if (metadata.description.isNotEmpty) ...<Widget>[
              const SizedBox(height: 5),
              Text(
                metadata.description,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.6,
                  color: OperitPalette.of(context).ink2,
                ),
              ),
            ],
            const SizedBox(height: 12),
            _PreviewLine(label: '版本', value: metadata.version),
            _PreviewLine(label: '命名空间', value: metadata.namespace),
            if (metadata.author.isNotEmpty)
              _PreviewLine(label: '作者', value: metadata.author),
            if (preview.sourceUrl != null)
              _PreviewLine(label: '来源', value: preview.sourceUrl!),
            const SizedBox(height: 12),
            _PreviewChips(label: '匹配', values: metadata.matches),
            _PreviewChips(label: '包含', values: metadata.includes),
            _PreviewChips(label: '排除', values: metadata.excludes),
            _PreviewChips(label: '连接', values: metadata.connects),
            _PreviewChips(label: '能力', values: preview.knownGrants),
            _PreviewChips(label: '未知能力', values: preview.unknownGrants),
            if (preview.blockedReasons.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: theme.warnSoft,
                  borderRadius: OperitRadii.controlBorder,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '需要注意',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          fontWeight: FontWeight.w600,
                          color: theme.warn,
                        ),
                      ),
                      const SizedBox(height: 5),
                      for (final reason in preview.blockedReasons)
                        Text(
                          reason,
                          style: TextStyle(
                            fontSize: 11.5,
                            height: 1.55,
                            color: theme.ink2,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PreviewLine extends StatelessWidget {
  const _PreviewLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    if (value.isEmpty) {
      return const SizedBox.shrink();
    }
    final palette = OperitPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        '$label：$value',
        style: TextStyle(fontSize: 12, height: 1.55, color: palette.ink2),
      ),
    );
  }
}

class _PreviewChips extends StatelessWidget {
  const _PreviewChips({required this.label, required this.values});

  final String label;
  final List<String> values;

  @override
  Widget build(BuildContext context) {
    if (values.isEmpty) {
      return const SizedBox.shrink();
    }
    final palette = OperitPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              height: 1.4,
              fontWeight: FontWeight.w600,
              color: palette.ink3,
            ),
          ),
          const SizedBox(height: 5),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (final value in values)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: palette.surfaceAlt,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    value,
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.3,
                      color: palette.ink2,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
