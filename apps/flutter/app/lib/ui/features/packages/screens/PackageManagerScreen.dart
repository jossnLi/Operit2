// ignore_for_file: file_names

import 'dart:async';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/bridge/ProxyCoreRuntimeBridge.dart';
import '../../../../core/host/AppToastController.dart';
import '../../../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../../common/components/AnimatedLazyIndexedStack.dart';
import '../../../common/components/PageActivityMixin.dart';
import '../../../main/navigation/AppNavigationModels.dart';
import '../../../main/screens/OperitScreens.dart';
import '../../../main/screens/ScreenRouteRegistry.dart';
import '../../chat/PendingChatDraftHandler.dart';
import '../components/ExtensionMotion.dart';
import '../components/ExtensionTopBar.dart';
import '../components/PackageTab.dart';
import '../components/StoreVisuals.dart';
import '../dialogs/MCPImportDialog.dart';
import '../dialogs/A2AImportDialog.dart';
import '../dialogs/PackageEnvironmentVariablesDialog.dart';
import '../dialogs/QuickPluginCreatorDialog.dart';
import '../dialogs/SkillImportDialog.dart';
import '../market/PluginCreationIntent.dart';
import '../model/DeviceSpaceState.dart';
import '../model/ExtensionCatalogController.dart';
import 'ExtensionsPane.dart';
import 'MarketPane.dart';

import 'package:operit2/ui/common/components/OperitDialog.dart';
import 'package:operit2/ui/common/icons/operit_icons.dart';

/// Package files that can be imported by dropping them on the page.
const Set<String> _importableExtensions = <String>{
  'toolpkg',
  'js',
  'ts',
  'hjson',
};

class PackageManagerScreen extends StatefulWidget {
  const PackageManagerScreen({
    super.key,
    this.initialTab = PackageTab.extensions,
    GeneratedCoreProxyClients? clients,
  }) : clients =
           clients ?? const GeneratedCoreProxyClients(ProxyCoreRuntimeBridge());

  final PackageTab initialTab;
  final GeneratedCoreProxyClients clients;

  @override
  State<PackageManagerScreen> createState() => _PackageManagerScreenState();
}

enum _AddAction { toolpkg, script, skill, mcp, a2a, create }

enum _MoreAction { add, checkUpdates, environment, refresh }

class _PackageManagerScreenState extends State<PackageManagerScreen>
    with PageActivityMixin<PackageManagerScreen> {
  late final ExtensionCatalogController _controller =
      ExtensionCatalogController.of(widget.clients);
  late final DeviceSpaceState _space = DeviceSpaceState.of(widget.clients);
  late final ValueNotifier<PackageTab> _tab = ValueNotifier<PackageTab>(
    widget.initialTab,
  );
  final ValueNotifier<bool> _searchOpen = ValueNotifier<bool>(false);
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  String _query = '';
  bool _active = false;
  bool _dragging = false;
  StreamSubscription<void>? _syncCompletions;
  Timer? _syncReport;

  @override
  void onPageActivityChanged(bool active) {
    if (active == _active) {
      return;
    }
    _active = active;
    if (active) {
      _controller.attach();
      _space.attach();
      HardwareKeyboard.instance.addHandler(_onKey);
      _syncCompletions = _space.syncCompletions.listen((_) {
        // Synced records reach the catalog through its revision flow; read
        // what changed once that refresh has had time to land.
        _syncReport?.cancel();
        _syncReport = Timer(
          const Duration(milliseconds: 1500),
          _reportSyncedChanges,
        );
      });
    } else {
      _controller.detach();
      _space.detach();
      HardwareKeyboard.instance.removeHandler(_onKey);
      _syncCompletions?.cancel();
      _syncCompletions = null;
      _syncReport?.cancel();
      _syncReport = null;
    }
  }

  @override
  void didUpdateWidget(covariant PackageManagerScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTab != widget.initialTab) {
      _selectTab(widget.initialTab);
    }
  }

  @override
  void dispose() {
    if (_active) {
      _controller.detach();
      _space.detach();
      HardwareKeyboard.instance.removeHandler(_onKey);
    }
    _syncCompletions?.cancel();
    _syncReport?.cancel();
    _tab.dispose();
    _searchOpen.dispose();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _reportSyncedChanges() {
    final snapshot = _controller.snapshot;
    if (!mounted || snapshot == null) {
      return;
    }
    final changed = snapshot.installed
        .where(
          (entry) => _controller.isRecentlyChanged(
            ExtensionCatalogController.entryKey(entry),
          ),
        )
        .length;
    if (changed == 0) {
      return;
    }
    AppToastController.instance.show(
      '设备空间同步完成，$changed 个扩展有变化',
      actionLabel: '查看',
      onAction: () => _selectTab(PackageTab.extensions),
    );
  }

  void _selectTab(PackageTab tab) {
    if (tab == _tab.value) return;
    setState(() => _tab.value = tab);
  }

  /// Page shortcuts; they never fire while the user types elsewhere.
  bool _onKey(KeyEvent event) {
    if (event is! KeyDownEvent) {
      return false;
    }
    final keyboard = HardwareKeyboard.instance;
    final command = keyboard.isControlPressed || keyboard.isMetaPressed;
    final key = event.logicalKey;
    if (command && key == LogicalKeyboardKey.keyF) {
      _openSearch();
      return true;
    }
    if (command) {
      final tab = switch (key) {
        LogicalKeyboardKey.digit1 => PackageTab.extensions,
        LogicalKeyboardKey.digit2 => PackageTab.market,
        _ => null,
      };
      if (tab != null) {
        _selectTab(tab);
        return true;
      }
    }
    if (key == LogicalKeyboardKey.escape && _searchOpen.value) {
      _closeSearch();
      return true;
    }
    if (event.character == '/' && !command && !_typing()) {
      _openSearch();
      return true;
    }
    return false;
  }

  bool _typing() {
    final focus = FocusManager.instance.primaryFocus?.context;
    return focus != null &&
        (focus.widget is EditableText ||
            focus.findAncestorWidgetOfExactType<EditableText>() != null);
  }

  void _openSearch() {
    if (!_searchOpen.value) {
      setState(() => _searchOpen.value = true);
    }
    _searchFocus.requestFocus();
  }

  void _closeSearch() {
    _searchController.clear();
    setState(() {
      _query = '';
      _searchOpen.value = false;
    });
  }

  void _onSearchChanged(String value) {
    // Wait for IME composition to finish before filtering on partial pinyin.
    if (_searchController.value.composing.isValid) return;
    setState(() => _query = value);
  }

  @override
  Widget build(BuildContext context) {
    final motion = ExtensionMotion.of(context);
    return ExtensionTopBar(
      actions: (context) {
        return <Widget>[
          ValueListenableBuilder<bool>(
            valueListenable: _searchOpen,
            builder: (context, open, child) => _TopBarIconAction(
              tooltip: open ? '关闭搜索' : '搜索（Ctrl+F）',
              onPressed: open ? _closeSearch : _openSearch,
              icon: open
                  ? OperitIcons.close_rounded
                  : OperitIcons.search_rounded,
            ),
          ),
          _TopBarIconAction(
            tooltip: '添加扩展',
            onPressed: _showAddSheet,
            icon: OperitIcons.add_rounded,
          ),
          _TopBarIconAction(
            tooltip: '更多',
            onPressed: _showMoreSheet,
            icon: OperitIcons.more_horiz_rounded,
          ),
        ];
      },
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: <Widget>[
            _PageHeader(
              tab: _tab,
              searchOpen: _searchOpen,
              controller: _controller,
              searchController: _searchController,
              searchFocus: _searchFocus,
              onSelect: _selectTab,
              onSearchChanged: _onSearchChanged,
            ),
            Expanded(
              child: DropTarget(
                onDragEntered: (_) => setState(() => _dragging = true),
                onDragExited: (_) => setState(() => _dragging = false),
                onDragDone: (details) {
                  setState(() => _dragging = false);
                  unawaited(
                    _importDropped(
                      details.files
                          .map((file) => file.path)
                          .toList(growable: false),
                    ),
                  );
                },
                child: Stack(
                  children: <Widget>[
                    AnimatedLazyIndexedStack(
                      index: _tab.value.index,
                      itemCount: PackageTab.values.length,
                      duration: const Duration(milliseconds: 240),
                      itemBuilder: (context, index) =>
                          switch (PackageTab.values[index]) {
                            PackageTab.extensions => ExtensionsPane(
                              controller: _controller,
                              query: _query,
                              onAdd: _showAddSheet,
                            ),
                            PackageTab.market => MarketPane(
                              controller: _controller,
                              query: _query,
                            ),
                          },
                    ),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: AnimatedOpacity(
                          opacity: _dragging ? 1 : 0,
                          duration: motion.fast,
                          child: const _DropOverlay(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Opens the overflow actions on the themed sheet instead of a platform menu.
  Future<void> _showMoreSheet() async {
    final action = await showOperitSheet<_MoreAction>(
      context: context,
      builder: (sheetContext) => OperitSheetSurface(
        title: '更多操作',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            OperitSheetAction(
              label: '检查更新',
              icon: OperitIcons.system_update_alt_rounded,
              onTap: () =>
                  Navigator.of(sheetContext).pop(_MoreAction.checkUpdates),
            ),
            OperitSheetAction(
              label: '环境变量',
              icon: OperitIcons.key_outlined,
              onTap: () =>
                  Navigator.of(sheetContext).pop(_MoreAction.environment),
            ),
            OperitSheetAction(
              label: '重新加载目录',
              icon: OperitIcons.refresh_rounded,
              showDivider: false,
              onTap: () => Navigator.of(sheetContext).pop(_MoreAction.refresh),
            ),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;
    await _onMoreSelected(action);
  }

  Future<void> _onMoreSelected(_MoreAction action) async {
    switch (action) {
      case _MoreAction.add:
        await _showAddSheet();
      case _MoreAction.checkUpdates:
        _selectTab(PackageTab.extensions);
        await _runAction(_controller.checkUpdates);
      case _MoreAction.environment:
        await PackageEnvironmentVariablesDialog.show(
          context: context,
          clients: widget.clients,
        );
      case _MoreAction.refresh:
        await _controller.refresh();
    }
  }

  /// Runs an action and reports a failure in a SnackBar; returns success.
  Future<bool> _runAction(Future<void> Function() action) async {
    try {
      await action();
      return true;
    } catch (error, stackTrace) {
      debugPrint('Extension operation failed: $error\n$stackTrace');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$error'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return false;
    }
  }

  /// Imports dropped files while ToolPkg updates keep their installation scope.
  Future<void> _importDropped(List<String> paths) async {
    final rejected = <String>[];
    var imported = false;
    for (final path in paths) {
      final dot = path.lastIndexOf('.');
      final extension = dot < 0 ? '' : path.substring(dot + 1).toLowerCase();
      if (!_importableExtensions.contains(extension)) {
        rejected.add(path.split(RegExp(r'[\\/]')).last);
        continue;
      }
      imported |= await _runAction(
        () => _controller.importPackageFile(
          path,
          scope: defaultExtensionInstallScope,
          requireToolPkg: false,
        ),
      );
    }
    if (!mounted) return;
    if (imported) {
      _selectTab(PackageTab.extensions);
    }
    if (rejected.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('不能直接导入：${rejected.join('、')}。技能和 MCP 请通过「添加扩展」导入。'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _showAddSheet() async {
    final action = await showOperitSheet<_AddAction>(
      context: context,
      builder: (context) => const _AddExtensionSheet(),
    );
    if (action == null || !mounted) return;
    switch (action) {
      case _AddAction.toolpkg:
        await _importFile(
          const XTypeGroup(label: 'ToolPkg', extensions: <String>['toolpkg']),
          requireToolPkg: true,
        );
      case _AddAction.script:
        await _importFile(
          const XTypeGroup(
            label: 'Operit package',
            extensions: <String>['toolpkg', 'hjson', 'js', 'ts'],
          ),
          requireToolPkg: false,
        );
      case _AddAction.skill:
        await _showSkillImportDialog();
      case _AddAction.mcp:
        await _showMcpImportDialog();
      case _AddAction.a2a:
        final added = await showOperitDialog<bool>(
          context: context,
          builder: (context) => A2AImportDialog(clients: widget.clients),
        );
        if (added == true) await _controller.refresh();
      case _AddAction.create:
        await _openQuickPluginCreator();
    }
  }

  /// Imports a picked package using Core's ToolPkg installation scope.
  Future<void> _importFile(
    XTypeGroup typeGroup, {
    required bool requireToolPkg,
  }) async {
    final file = await openFile(acceptedTypeGroups: <XTypeGroup>[typeGroup]);
    if (!mounted || file == null) return;
    final imported = await _runAction(
      () => _controller.importPackageFile(
        file.path,
        scope: defaultExtensionInstallScope,
        requireToolPkg: requireToolPkg,
      ),
    );
    if (imported && mounted) {
      _selectTab(PackageTab.extensions);
    }
  }

  Future<void> _showMcpImportDialog() async {
    final result = await showOperitDialog<MCPImportResult>(
      context: context,
      builder: (context) => MCPImportDialog(clients: widget.clients),
    );
    if (result == null || !mounted) return;
    _selectTab(PackageTab.extensions);
    await _controller.refresh();
  }

  Future<void> _showSkillImportDialog() async {
    final result = await showOperitDialog<SkillImportResult>(
      context: context,
      builder: (context) => SkillImportDialog(clients: widget.clients),
    );
    if (result == null || !mounted) return;
    _selectTab(PackageTab.extensions);
    await _controller.refresh();
  }

  Future<void> _openQuickPluginCreator() async {
    final requirement = await QuickPluginCreatorDialog.show(
      context: context,
      clients: widget.clients,
    );
    if (requirement == null || !mounted) {
      return;
    }
    PendingChatDraftHandler.setPendingDraft(
      FreshPluginCreationIntent(requirement: requirement).toPrompt(),
    );
    final chatEntry = ScreenRouteRegistry.toEntry(
      screen: const AiChatScreenRoute(),
    );
    AppRouterGateway.resetTo(
      routeId: chatEntry.routeId,
      args: chatEntry.args,
      source: chatEntry.source,
    );
  }
}

/// Section switcher, or the search field while searching; built in the shell.
class _PageHeader extends StatelessWidget {
  const _PageHeader({
    required this.tab,
    required this.searchOpen,
    required this.controller,
    required this.searchController,
    required this.searchFocus,
    required this.onSelect,
    required this.onSearchChanged,
  });

  final ValueNotifier<PackageTab> tab;
  final ValueNotifier<bool> searchOpen;
  final ExtensionCatalogController controller;
  final TextEditingController searchController;
  final FocusNode searchFocus;
  final ValueChanged<PackageTab> onSelect;
  final ValueChanged<String> onSearchChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final motion = ExtensionMotion.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[tab, searchOpen, controller]),
      builder: (context, child) {
        final snapshot = controller.snapshot;
        final attention = snapshot == null
            ? 0
            : snapshot.installed
                      .where(ExtensionCatalogController.hasProblem)
                      .length +
                  controller.updatableEntries().length +
                  snapshot.diagnostics.length;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  _UnderlineTab(
                    label: '扩展',
                    count: snapshot?.installed.length,
                    alert: attention > 0,
                    selected: tab.value == PackageTab.extensions,
                    onTap: () => onSelect(PackageTab.extensions),
                  ),
                  const SizedBox(width: 20),
                  _UnderlineTab(
                    label: '市场',
                    selected: tab.value == PackageTab.market,
                    onTap: () => onSelect(PackageTab.market),
                  ),
                ],
              ),
              AnimatedSize(
                duration: motion.standard,
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: searchOpen.value
                    ? Padding(
                        padding: const EdgeInsets.only(top: 10, bottom: 6),
                        child: _SearchField(
                          key: const ValueKey<String>('search'),
                          controller: searchController,
                          focusNode: searchFocus,
                          hintText: switch (tab.value) {
                            PackageTab.extensions => '搜索已安装的扩展',
                            PackageTab.market => '搜索市场和官方扩展',
                          },
                          onChanged: onSearchChanged,
                        ),
                      )
                    : Divider(
                        height: 1,
                        thickness: 1,
                        color: theme.colorScheme.outlineVariant.withValues(
                          alpha: 0.35,
                        ),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Text tab with a hairline underline; the section swap is the only emphasis.
class _UnderlineTab extends StatelessWidget {
  const _UnderlineTab({
    required this.label,
    required this.selected,
    required this.onTap,
    this.count,
    this.alert = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? count;
  final bool alert;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final count = this.count;
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      label,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontSize: 14.5,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: selected
                            ? colors.onSurface
                            : colors.onSurfaceVariant,
                      ),
                    ),
                    if (count != null) ...<Widget>[
                      const SizedBox(width: 5),
                      Text(
                        '$count',
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 11,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                    if (alert) ...<Widget>[
                      const SizedBox(width: 4),
                      Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          color: colors.error,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                height: 2,
                width: selected ? 18 : 0,
                decoration: BoxDecoration(
                  color: colors.onSurface,
                  borderRadius: BorderRadius.circular(1),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bare top-bar icon: the tooltip carries the meaning, no tonal square.
class _TopBarIconAction extends StatelessWidget {
  const _TopBarIconAction({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Tooltip(
        message: tooltip,
        child: InkResponse(
          onTap: onPressed,
          radius: 20,
          child: SizedBox(
            width: 36,
            height: 36,
            child: Center(
              child: Icon(
                icon,
                size: 20,
                color: colors.onSurface.withValues(alpha: 0.82),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.hintText,
    required this.onChanged,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String hintText;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final contentColor = theme.colorScheme.onSurface;
    final surface = theme.colorScheme.surfaceContainerHigh.withValues(
      alpha: 0.50,
    );
    return Container(
      height: 36,
      padding: const EdgeInsetsDirectional.only(start: 12, end: 6),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(
            OperitIcons.search_rounded,
            size: 18,
            color: contentColor.withValues(alpha: 0.70),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              autofocus: true,
              onChanged: onChanged,
              maxLines: 1,
              textInputAction: TextInputAction.search,
              cursorColor: contentColor,
              style: theme.textTheme.bodyMedium?.copyWith(color: contentColor),
              decoration: InputDecoration(
                hintText: hintText,
                hintStyle: theme.textTheme.bodyMedium?.copyWith(
                  color: contentColor.withValues(alpha: 0.52),
                ),
                // The field already paints the shared tonal surface; the app
                // wide decoration theme would add a second, square-cornered
                // fill inside the rounded field and split it into two tones.
                filled: false,
                border: InputBorder.none,
                focusedBorder: InputBorder.none,
                enabledBorder: InputBorder.none,
                isDense: true,
                isCollapsed: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 9),
              ),
            ),
          ),
          // Inline clear keeps destructive editing inside the field instead of
          // adding another header button next to the field.
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, child) {
              if (value.text.isEmpty) {
                return const SizedBox(width: 6);
              }
              return _SearchClearButton(
                onTap: () {
                  controller.clear();
                  onChanged('');
                  focusNode.requestFocus();
                },
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Small tonal clear affordance shown only while the query has text.
class _SearchClearButton extends StatelessWidget {
  const _SearchClearButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Tooltip(
      message: '清空搜索',
      child: Material(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.55),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 28,
            height: 28,
            child: Center(
              child: Icon(
                OperitIcons.close_rounded,
                size: 15,
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DropOverlay extends StatelessWidget {
  const _DropOverlay();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.all(12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colorScheme.primary.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: colorScheme.primary.withValues(alpha: 0.55),
            width: 1.4,
          ),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                OperitIcons.file_download_outlined,
                size: 36,
                color: colorScheme.primary,
              ),
              const SizedBox(height: 8),
              Text(
                '松手导入扩展',
                style: theme.textTheme.titleSmall?.copyWith(
                  color: colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '支持 .toolpkg、.js、.ts、.hjson',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet with every way to add an extension.
class _AddExtensionSheet extends StatelessWidget {
  const _AddExtensionSheet();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final options = <_AddOption>[
      const _AddOption(
        kind: StoreKind.toolpkg,
        title: '导入插件',
        subtitle: '选择 .toolpkg 文件',
        action: _AddAction.toolpkg,
      ),
      const _AddOption(
        kind: StoreKind.script,
        title: '导入脚本包',
        subtitle: '.js、.ts、.hjson 或 .toolpkg',
        action: _AddAction.script,
      ),
      const _AddOption(
        kind: StoreKind.skill,
        title: '添加技能',
        subtitle: 'GitHub 仓库、ZIP 或手写',
        action: _AddAction.skill,
      ),
      const _AddOption(
        kind: StoreKind.mcp,
        title: '添加 MCP 服务',
        subtitle: 'GitHub、ZIP、配置或表单',
        action: _AddAction.mcp,
      ),
      const _AddOption(
        kind: StoreKind.a2a,
        title: '添加 A2A',
        subtitle: '服务地址、Agent Card 或配置文件',
        action: _AddAction.a2a,
      ),
    ];
    return OperitSheetSurface(
      title: '添加扩展',
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 6, 22, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              '新扩展默认装在本机，ToolPkg 的固定安装范围遵从插件声明。桌面端也可以直接把文件拖进来。',
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 11.5,
                height: 1.5,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),
            for (var index = 0; index < options.length; index += 1) ...<Widget>[
              if (index > 0)
                Container(
                  height: 1,
                  color: theme.colorScheme.outlineVariant.withValues(
                    alpha: 0.4,
                  ),
                ),
              options[index],
            ],
            Container(
              height: 1,
              color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
            ),
            InkWell(
              onTap: () => Navigator.of(context).pop(_AddAction.create),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 15),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            '用 AI 创作插件',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '描述你想要的功能，在对话里生成并安装',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 11.5,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      OperitIcons.arrow_forward_rounded,
                      size: 18,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddOption extends StatelessWidget {
  const _AddOption({
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.action,
  });

  final StoreKind kind;
  final String title;
  final String subtitle;
  final _AddAction action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: () => Navigator.of(context).pop(action),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 15),
        child: Row(
          children: <Widget>[
            Icon(
              kind.icon,
              size: 20,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 11.5,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Icon(
              OperitIcons.chevron_right_rounded,
              size: 18,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
