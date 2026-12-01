// ignore_for_file: file_names

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import '../../../../../core/bridge/ProxyCoreRuntimeBridge.dart';
import '../../../../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../../../common/ChatAvatarImage.dart';
import '../../../../common/contributions/EmbeddedContributionDialog.dart';
import '../../../../theme/OperitGlassSurface.dart';
import 'browser/WorkspaceBrowserViewStore.dart';
import 'terminal/WorkspaceTerminalSessions.dart';
import 'WorkspaceOverviewModels.dart';

import 'package:operit2/ui/common/icons/operit_icons.dart';

class WorkspaceHomeContent extends StatefulWidget {
  /// Creates the workspace home content surface.
  const WorkspaceHomeContent({
    super.key,
    required this.workspacePath,
    this.fileDirectory,
    required this.workspaceUsage,
    required this.terminalSessionCountListenable,
    required this.browserSessionCountListenable,
    this.terminalSessionsListenable,
    required this.onOpenFolder,
    required this.onAddFolder,
    required this.onCreateWorkspace,
    required this.onChooseExistingWorkspace,
    required this.onUnbindWorkspace,
    required this.onOpenTerminal,
    this.onChooseTerminal,
    required this.onOpenTerminalSessions,
    required this.onOpenBrowserSessions,
    required this.onOpenBrowser,
    this.onSelectTerminalSession,
    this.onCloseTerminalSession,
    this.onSelectBrowserTab,
    this.onCloseBrowserSession,
    this.pluginContent = const SizedBox.shrink(),
  });

  final String? workspacePath;
  final String? fileDirectory;
  final WorkspaceOverviewUsage workspaceUsage;
  final ValueListenable<int> terminalSessionCountListenable;
  final ValueListenable<int> browserSessionCountListenable;
  final ValueListenable<List<WorkspaceTerminalSessionInfo>>?
  terminalSessionsListenable;
  final ValueChanged<WorkspaceMountedFolder> onOpenFolder;
  final VoidCallback onAddFolder;
  final VoidCallback onCreateWorkspace;
  final VoidCallback onChooseExistingWorkspace;
  final VoidCallback onUnbindWorkspace;
  final VoidCallback onOpenTerminal;
  final VoidCallback? onChooseTerminal;
  final VoidCallback onOpenTerminalSessions;
  final VoidCallback onOpenBrowserSessions;
  final VoidCallback onOpenBrowser;
  final ValueChanged<WorkspaceTerminalSessionInfo>? onSelectTerminalSession;
  final ValueChanged<WorkspaceTerminalSessionInfo>? onCloseTerminalSession;
  final ValueChanged<WorkspaceBrowserTabState>? onSelectBrowserTab;
  final ValueChanged<String>? onCloseBrowserSession;
  final Widget pluginContent;

  @override
  State<WorkspaceHomeContent> createState() => _WorkspaceHomeContentState();
}

class _WorkspaceHomeContentState extends State<WorkspaceHomeContent> {
  /// Builds the compact overview with one owner for each workspace action.
  @override
  Widget build(BuildContext context) {
    final boundWorkspacePath = widget.workspacePath?.trim();
    final boundWorkspaceName = widget.workspaceUsage.workspaceName?.trim();
    final hasBoundWorkspace =
        (boundWorkspacePath != null && boundWorkspacePath.isNotEmpty) ||
        (boundWorkspaceName != null && boundWorkspaceName.isNotEmpty);
    final title = boundWorkspaceName != null && boundWorkspaceName.isNotEmpty
        ? boundWorkspaceName
        : '工作区总览';
    final outputDirectory = widget.fileDirectory?.trim();
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 16),
      children: <Widget>[
        if (hasBoundWorkspace)
          _WorkspaceTitleCard(
            title: title,
            workspaceUsage: widget.workspaceUsage,
            onUnbindWorkspace: widget.onUnbindWorkspace,
          )
        else
          _WorkspaceUnboundContent(
            onCreateWorkspace: widget.onCreateWorkspace,
            onChooseExistingWorkspace: widget.onChooseExistingWorkspace,
          ),
        if (hasBoundWorkspace) widget.pluginContent,
        if (!hasBoundWorkspace &&
            outputDirectory != null &&
            outputDirectory.isNotEmpty) ...<Widget>[
          const SizedBox(height: 10),
          _WorkspaceGlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: _WorkspaceFolderTile(
              key: const ValueKey('chat-output-directory'),
              folder: WorkspaceMountedFolder(
                name: '对话产出',
                path: outputDirectory,
                relativePath: '',
              ),
              onTap: () => widget.onOpenFolder(
                WorkspaceMountedFolder(
                  name: '对话产出',
                  path: outputDirectory,
                  relativePath: '',
                ),
              ),
            ),
          ),
        ],
        _WorkspaceSectionLabel(title: '终端与浏览器', topPadding: 14),
        const SizedBox(height: 2),
        _WorkspaceWorkstationGrid(
          key: const ValueKey('workspace-workstations'),
          terminalSessionCountListenable: widget.terminalSessionCountListenable,
          browserSessionCountListenable: widget.browserSessionCountListenable,
          terminalSessionsListenable: widget.terminalSessionsListenable,
          onOpenTerminal: widget.onOpenTerminal,
          onChooseTerminal: widget.onChooseTerminal,
          onOpenTerminalSessions: widget.onOpenTerminalSessions,
          onOpenBrowser: widget.onOpenBrowser,
          onOpenBrowserSessions: widget.onOpenBrowserSessions,
          onSelectTerminalSession: widget.onSelectTerminalSession,
          onCloseTerminalSession: widget.onCloseTerminalSession,
          onSelectBrowserTab: widget.onSelectBrowserTab,
          onCloseBrowserSession: widget.onCloseBrowserSession,
        ),
        if (hasBoundWorkspace) ...<Widget>[
          _WorkspaceSectionLabel(
            title: '文件夹',
            topPadding: 16,
            action: _WorkspaceSectionAction(
              label: '挂载',
              onTap: widget.onAddFolder,
            ),
          ),
          _WorkspaceFoldersCard(
            workspaceUsage: widget.workspaceUsage,
            onOpenFolder: widget.onOpenFolder,
          ),
          _WorkspaceSectionLabel(title: '协作者', topPadding: 16),
          _WorkspaceCollaboratorsCard(
            contributions: widget.workspaceUsage.contributions,
          ),
        ],
      ],
    );
  }
}

/// Gives every overview block the same frosted surface as the rest of the app.
class _WorkspaceGlassCard extends StatelessWidget {
  const _WorkspaceGlassCard({
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return OperitGlassSurface(
      color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.36),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(
        color: colorScheme.outlineVariant.withValues(alpha: 0.25),
        width: 0.8,
      ),
      material: true,
      clip: true,
      child: Padding(padding: padding, child: child),
    );
  }
}

/// Separates the overview into quiet sections without extra card chrome.
class _WorkspaceSectionLabel extends StatelessWidget {
  const _WorkspaceSectionLabel({
    required this.title,
    this.topPadding = 0,
    this.action,
  });

  final String title;
  final double topPadding;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(top: topPadding, left: 2, right: 2),
      child: SizedBox(
        height: 30,
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.2,
                  color: colorScheme.onSurfaceVariant.withValues(alpha: 0.72),
                ),
              ),
            ),
            ?action,
          ],
        ),
      ),
    );
  }
}

/// Keeps secondary section actions as a quiet label instead of a toolbar.
class _WorkspaceSectionAction extends StatelessWidget {
  const _WorkspaceSectionAction({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final color = colorScheme.onSurfaceVariant;
    return Tooltip(
      message: '挂载文件夹',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(OperitIcons.add_rounded, size: 13, color: color),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: color,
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

/// Draws one square glyph tile shared by the workspace identity and tools.
class _WorkspaceIconTile extends StatelessWidget {
  const _WorkspaceIconTile({
    required this.icon,
    this.size = 28,
    this.radius = 9,
    this.filled = false,
  });

  final IconData icon;
  final double size;
  final double radius;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: filled
            ? colorScheme.onSurface
            : colorScheme.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Icon(
        icon,
        size: filled ? 18 : 15,
        color: filled ? colorScheme.surface : colorScheme.onSurfaceVariant,
      ),
    );
  }
}

/// Keeps live session counts as a compact numeric chip beside a tool title.
class _WorkspaceCountChip extends StatelessWidget {
  const _WorkspaceCountChip({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        '$count',
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// Opens a workstation with a single quiet footer affordance.
class _WorkspaceOpenAction extends StatelessWidget {
  const _WorkspaceOpenAction({required this.onTap, required this.tooltip});

  final VoidCallback onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  '打开',
                  style: TextStyle(fontSize: 12, color: colorScheme.onSurface),
                ),
                const SizedBox(width: 5),
                Icon(
                  OperitIcons.chevron_right_rounded,
                  size: 12,
                  color: colorScheme.onSurfaceVariant.withValues(alpha: 0.45),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Renders a one-line secondary action such as "切换" or "管理全部".
class _WorkspaceTextLink extends StatelessWidget {
  const _WorkspaceTextLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

/// Owns the workspace identity row and its single unbind menu.
class _WorkspaceTitleCard extends StatelessWidget {
  const _WorkspaceTitleCard({
    required this.title,
    required this.workspaceUsage,
    required this.onUnbindWorkspace,
  });

  final String title;
  final WorkspaceOverviewUsage workspaceUsage;
  final VoidCallback onUnbindWorkspace;

  /// Summarizes the mounted folders instead of repeating the workspace name.
  String get _meta {
    if (workspaceUsage.mountedFoldersLoading) {
      return '正在读取文件夹…';
    }
    if (workspaceUsage.mountedFoldersError != null) {
      return '文件夹读取失败';
    }
    final count = workspaceUsage.mountedFolders.length;
    if (count == 0) {
      return '未挂载文件夹';
    }
    return '$count 个文件夹';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return _WorkspaceGlassCard(
      padding: const EdgeInsets.fromLTRB(13, 12, 8, 12),
      child: Row(
        children: <Widget>[
          const _WorkspaceIconTile(
            icon: OperitIcons.folder_outlined,
            size: 40,
            radius: 12,
            filled: true,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.1,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _meta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: colorScheme.onSurfaceVariant.withValues(alpha: 0.72),
                  ),
                ),
              ],
            ),
          ),
          _WorkspaceMenuAnchor(onUnbindWorkspace: onUnbindWorkspace),
        ],
      ),
    );
  }
}

/// Offers optional project binding without pretending a project is required.
class _WorkspaceUnboundContent extends StatelessWidget {
  const _WorkspaceUnboundContent({
    required this.onCreateWorkspace,
    required this.onChooseExistingWorkspace,
  });

  final VoidCallback onCreateWorkspace;
  final VoidCallback onChooseExistingWorkspace;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return _WorkspaceGlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            '绑定一个工作区',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.1,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            '把项目文件夹、终端和浏览器放在一起。不绑定也能直接用终端和浏览器。',
            style: TextStyle(
              fontSize: 12,
              height: 1.68,
              color: colorScheme.onSurfaceVariant.withValues(alpha: 0.78),
            ),
          ),
          const SizedBox(height: 15),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: <Widget>[
              _WorkspacePrimaryAction(label: '创建工作区', onTap: onCreateWorkspace),
              _WorkspaceSecondaryAction(
                label: '选择工作区',
                onTap: onChooseExistingWorkspace,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Draws the single filled action of the unbound workspace card.
class _WorkspacePrimaryAction extends StatelessWidget {
  const _WorkspacePrimaryAction({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(10);
    return Material(
      color: colorScheme.onSurface,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                OperitIcons.add_rounded,
                size: 14,
                color: colorScheme.surface,
              ),
              const SizedBox(width: 7),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: colorScheme.surface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Draws the outlined companion action of the unbound workspace card.
class _WorkspaceSecondaryAction extends StatelessWidget {
  const _WorkspaceSecondaryAction({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(10);
    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(
              color: colorScheme.outlineVariant.withValues(alpha: 0.8),
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: colorScheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

class _WorkspaceWorkstationGrid extends StatelessWidget {
  /// Keeps terminal and browser controls in their own compact cards.
  const _WorkspaceWorkstationGrid({
    super.key,
    required this.terminalSessionCountListenable,
    required this.browserSessionCountListenable,
    required this.terminalSessionsListenable,
    required this.onOpenTerminal,
    this.onChooseTerminal,
    required this.onOpenTerminalSessions,
    required this.onOpenBrowser,
    required this.onOpenBrowserSessions,
    required this.onSelectTerminalSession,
    required this.onCloseTerminalSession,
    required this.onSelectBrowserTab,
    required this.onCloseBrowserSession,
  });

  final ValueListenable<int> terminalSessionCountListenable;
  final ValueListenable<int> browserSessionCountListenable;
  final ValueListenable<List<WorkspaceTerminalSessionInfo>>?
  terminalSessionsListenable;
  final VoidCallback onOpenTerminal;
  final VoidCallback? onChooseTerminal;
  final VoidCallback onOpenTerminalSessions;
  final VoidCallback onOpenBrowser;
  final VoidCallback onOpenBrowserSessions;
  final ValueChanged<WorkspaceTerminalSessionInfo>? onSelectTerminalSession;
  final ValueChanged<WorkspaceTerminalSessionInfo>? onCloseTerminalSession;
  final ValueChanged<WorkspaceBrowserTabState>? onSelectBrowserTab;
  final ValueChanged<String>? onCloseBrowserSession;

  /// Stacks the original cards only when the available width requires it.
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 520;
        final terminalCard = _TerminalWorkstationCard(
          terminalCountListenable: terminalSessionCountListenable,
          sessionsListenable: terminalSessionsListenable,
          onOpenTerminal: onOpenTerminal,
          onChooseTerminal: onChooseTerminal,
          onOpenTerminalSessions: onOpenTerminalSessions,
          onSelectSession: onSelectTerminalSession,
          onCloseSession: onCloseTerminalSession,
        );
        final browserCard = _BrowserWorkstationCard(
          browserCountListenable: browserSessionCountListenable,
          onOpenBrowser: onOpenBrowser,
          onOpenBrowserSessions: onOpenBrowserSessions,
          onSelectBrowserTab: onSelectBrowserTab,
          onCloseBrowserSession: onCloseBrowserSession,
        );

        if (isNarrow) {
          return Column(
            children: <Widget>[
              terminalCard,
              const SizedBox(height: 10),
              browserCard,
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(child: terminalCard),
            const SizedBox(width: 10),
            Expanded(child: browserCard),
          ],
        );
      },
    );
  }
}

class _TerminalWorkstationCard extends StatelessWidget {
  /// Creates the sole terminal status and session action surface.
  const _TerminalWorkstationCard({
    required this.terminalCountListenable,
    required this.sessionsListenable,
    required this.onOpenTerminal,
    this.onChooseTerminal,
    required this.onOpenTerminalSessions,
    required this.onSelectSession,
    required this.onCloseSession,
  });

  final ValueListenable<int> terminalCountListenable;
  final ValueListenable<List<WorkspaceTerminalSessionInfo>>? sessionsListenable;
  final VoidCallback onOpenTerminal;
  final VoidCallback? onChooseTerminal;
  final VoidCallback onOpenTerminalSessions;
  final ValueChanged<WorkspaceTerminalSessionInfo>? onSelectSession;
  final ValueChanged<WorkspaceTerminalSessionInfo>? onCloseSession;

  /// Shows live sessions without a duplicate toolbar menu or idle badge.
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final subtitleStyle = TextStyle(
      fontSize: 11.5,
      color: colorScheme.onSurfaceVariant.withValues(alpha: 0.72),
    );

    return _WorkspaceGlassCard(
      padding: const EdgeInsets.fromLTRB(13, 12, 10, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              const _WorkspaceIconTile(icon: OperitIcons.terminal_rounded),
              const Spacer(),
              if (onChooseTerminal != null)
                _WorkspaceSmallIconAction(
                  icon: OperitIcons.expand_more_rounded,
                  tooltip: '选择终端配置',
                  onTap: onChooseTerminal!,
                ),
            ],
          ),
          const SizedBox(height: 11),
          ListenableBuilder(
            listenable: Listenable.merge(<Listenable>[
              terminalCountListenable,
              ?sessionsListenable,
            ]),
            builder: (context, _) {
              final sessions =
                  sessionsListenable?.value ??
                  const <WorkspaceTerminalSessionInfo>[];
              final count = terminalCountListenable.value;
              final hasSessions = sessions.isNotEmpty || count > 0;
              final summary = sessions.isNotEmpty
                  ? (sessions.first.title.isNotEmpty
                        ? sessions.first.title
                        : '${sessions.length} 个会话')
                  : '$count 个会话在运行';
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Text(
                        '终端',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: colorScheme.onSurface,
                        ),
                      ),
                      if (count > 0) ...<Widget>[
                        const SizedBox(width: 6),
                        _WorkspaceCountChip(count: count),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    hasSessions ? summary : '未打开会话',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: subtitleStyle,
                  ),
                  if (sessions.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 8),
                    for (final session in sessions.take(3))
                      _WorkspaceSessionRow(
                        title: session.title.isNotEmpty
                            ? session.title
                            : '终端会话',
                        subtitle: session.workingDir,
                        onSelect: onSelectSession == null
                            ? null
                            : () => onSelectSession!(session),
                        onClose: onCloseSession == null
                            ? null
                            : () => onCloseSession!(session),
                      ),
                  ],
                  const SizedBox(height: 13),
                  _WorkspaceOpenAction(onTap: onOpenTerminal, tooltip: '新建终端'),
                  if (sessions.length > 3 || count > sessions.length)
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: _WorkspaceTextLink(
                        label: '管理全部',
                        onTap: onOpenTerminalSessions,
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

class _BrowserWorkstationCard extends StatelessWidget {
  /// Creates the sole browser status and page action surface.
  const _BrowserWorkstationCard({
    required this.browserCountListenable,
    required this.onOpenBrowser,
    required this.onOpenBrowserSessions,
    required this.onSelectBrowserTab,
    required this.onCloseBrowserSession,
  });

  final ValueListenable<int> browserCountListenable;
  final VoidCallback onOpenBrowser;
  final VoidCallback onOpenBrowserSessions;
  final ValueChanged<WorkspaceBrowserTabState>? onSelectBrowserTab;
  final ValueChanged<String>? onCloseBrowserSession;

  /// Shows live pages and exposes management when the preview is incomplete.
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final subtitleStyle = TextStyle(
      fontSize: 11.5,
      color: colorScheme.onSurfaceVariant.withValues(alpha: 0.72),
    );
    final browserStore = WorkspaceBrowserViewStore.instance;

    return _WorkspaceGlassCard(
      padding: const EdgeInsets.fromLTRB(13, 12, 10, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Row(
            children: <Widget>[
              _WorkspaceIconTile(icon: OperitIcons.public_rounded),
            ],
          ),
          const SizedBox(height: 11),
          ListenableBuilder(
            listenable: Listenable.merge(<Listenable>[
              browserStore,
              browserCountListenable,
            ]),
            builder: (context, _) {
              final tabs = browserStore.tabs;
              final count = browserCountListenable.value;
              final hasTabs = tabs.isNotEmpty || count > 0;
              final summary = tabs.isNotEmpty
                  ? (tabs.first.title.isNotEmpty ? tabs.first.title : '浏览器页面')
                  : '$count 个标签在运行';
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Text(
                        '浏览器',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: colorScheme.onSurface,
                        ),
                      ),
                      if (count > 0) ...<Widget>[
                        const SizedBox(width: 6),
                        _WorkspaceCountChip(count: count),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    hasTabs ? summary : '未打开标签',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: subtitleStyle,
                  ),
                  if (tabs.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 8),
                    for (final tab in tabs.take(3))
                      _WorkspaceSessionRow(
                        title: tab.title.isNotEmpty ? tab.title : '浏览器页面',
                        subtitle: tab.url,
                        onSelect: onSelectBrowserTab == null
                            ? null
                            : () => onSelectBrowserTab!(tab),
                        onClose: onCloseBrowserSession == null
                            ? null
                            : () => onCloseBrowserSession!(tab.id),
                      ),
                  ],
                  const SizedBox(height: 13),
                  _WorkspaceOpenAction(
                    onTap: onOpenBrowser,
                    tooltip: '新建浏览器页面',
                  ),
                  if (tabs.length > 3 || count > tabs.length)
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: _WorkspaceTextLink(
                        label: '管理全部',
                        onTap: onOpenBrowserSessions,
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

/// Keeps a live session row to one line of title, path and its actions.
class _WorkspaceSessionRow extends StatelessWidget {
  const _WorkspaceSessionRow({
    required this.title,
    this.subtitle,
    this.onSelect,
    this.onClose,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onSelect;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final subtitleText = subtitle?.trim() ?? '';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: colorScheme.onSurface,
                  ),
                ),
                if (subtitleText.isNotEmpty)
                  Text(
                    subtitleText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 9.5,
                      color: colorScheme.onSurfaceVariant.withValues(
                        alpha: 0.62,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (onSelect != null)
            _WorkspaceTextLink(label: '切换', onTap: onSelect!),
          if (onClose != null)
            Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: onClose,
                child: SizedBox(
                  width: 26,
                  height: 26,
                  child: Icon(
                    OperitIcons.close_rounded,
                    size: 13,
                    color: colorScheme.onSurfaceVariant.withValues(alpha: 0.62),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Draws a compact trailing icon action without a filled button shape.
class _WorkspaceSmallIconAction extends StatelessWidget {
  const _WorkspaceSmallIconAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: SizedBox(
            width: 28,
            height: 28,
            child: Icon(
              icon,
              size: 18,
              color: colorScheme.onSurfaceVariant.withValues(alpha: 0.82),
            ),
          ),
        ),
      ),
    );
  }
}

class _WorkspaceFoldersCard extends StatelessWidget {
  /// Owns the only folder list in the overview.
  const _WorkspaceFoldersCard({
    required this.workspaceUsage,
    required this.onOpenFolder,
  });

  final WorkspaceOverviewUsage workspaceUsage;
  final ValueChanged<WorkspaceMountedFolder> onOpenFolder;

  /// Lists mounted folders below the workstations with one trailing add action.
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final Widget body;
    if (workspaceUsage.mountedFoldersLoading) {
      body = Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Text(
          '正在加载文件夹…',
          style: TextStyle(fontSize: 12, color: colorScheme.onSurfaceVariant),
        ),
      );
    } else if (workspaceUsage.mountedFoldersError != null) {
      body = Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Text(
          workspaceUsage.mountedFoldersError!,
          style: TextStyle(fontSize: 12, color: colorScheme.error),
        ),
      );
    } else if (workspaceUsage.mountedFolders.isEmpty) {
      body = Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Text(
          '暂无挂载的文件夹',
          style: TextStyle(
            fontSize: 12,
            color: colorScheme.onSurfaceVariant.withValues(alpha: 0.72),
          ),
        ),
      );
    } else {
      final folders = workspaceUsage.mountedFolders;
      body = Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (var index = 0; index < folders.length; index++) ...<Widget>[
            if (index > 0)
              Divider(
                height: 0.8,
                thickness: 0.8,
                color: colorScheme.outlineVariant.withValues(alpha: 0.35),
              ),
            _WorkspaceFolderTile(
              folder: folders[index],
              onTap: () => onOpenFolder(folders[index]),
            ),
          ],
        ],
      );
    }
    return _WorkspaceGlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: body,
    );
  }
}

class _WorkspaceFolderTile extends StatelessWidget {
  /// Creates an inline navigation row for one mounted folder.
  const _WorkspaceFolderTile({
    super.key,
    required this.folder,
    required this.onTap,
  });

  final WorkspaceMountedFolder folder;
  final VoidCallback onTap;

  /// Shows each folder name and path once with an end-aligned navigation cue.
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final path = folder.path.trim();
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: SizedBox(
          height: 45,
          child: Row(
            children: <Widget>[
              Icon(
                OperitIcons.folder_outlined,
                size: 18,
                color: colorScheme.onSurfaceVariant.withValues(alpha: 0.85),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  folder.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
              if (path.isNotEmpty) ...<Widget>[
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 150),
                  child: Tooltip(
                    message: path,
                    waitDuration: const Duration(milliseconds: 400),
                    child: Text(
                      path,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: colorScheme.onSurfaceVariant.withValues(
                          alpha: 0.62,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 8),
              Icon(
                OperitIcons.chevron_right_rounded,
                size: 13,
                color: colorScheme.onSurfaceVariant.withValues(alpha: 0.45),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shows the loaded contributors, or the pending state while they resolve.
class _WorkspaceCollaboratorsCard extends StatelessWidget {
  const _WorkspaceCollaboratorsCard({required this.contributions});

  final WorkspaceContributionsState contributions;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final state = contributions;
    if (state is WorkspaceContributionsReady) {
      if (state.usages.isEmpty) {
        return const SizedBox.shrink();
      }
      return _WorkspaceGlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: SizedBox(
          height: 45,
          child: Row(
            children: <Widget>[
              _WorkspaceContributionAvatarStrip(contributions: contributions),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${state.usages.length} 位协作者',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return _WorkspaceGlassCard(
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            '协作者',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 5),
          _WorkspaceContributionStateNotice(contributions: contributions),
        ],
      ),
    );
  }
}

class _WorkspaceMenuAnchor extends StatefulWidget {
  /// Creates the workspace identity menu without duplicating folder controls.
  const _WorkspaceMenuAnchor({required this.onUnbindWorkspace});

  final VoidCallback onUnbindWorkspace;

  /// Owns the workspace menu's expanded appearance.
  @override
  State<_WorkspaceMenuAnchor> createState() => _WorkspaceMenuAnchorState();
}

class _WorkspaceMenuAnchorState extends State<_WorkspaceMenuAnchor> {
  bool _isOpen = false;

  /// Presents unbinding as a left-aligned native menu item, not a centered button.
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return MenuAnchor(
      alignmentOffset: const Offset(0, 4),
      onOpen: () => setState(() => _isOpen = true),
      onClose: () => setState(() => _isOpen = false),
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(
          colorScheme.surfaceContainerHigh,
        ),
        padding: const WidgetStatePropertyAll(EdgeInsets.all(4)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      builder: (context, controller, _) => _WorkspaceMenuButton(
        isOpen: _isOpen,
        onTap: () {
          if (controller.isOpen) {
            controller.close();
          } else {
            controller.open();
          }
        },
      ),
      menuChildren: <Widget>[
        MenuItemButton(
          onPressed: widget.onUnbindWorkspace,
          leadingIcon: const Icon(OperitIcons.link_off_rounded, size: 18),
          style: MenuItemButton.styleFrom(
            foregroundColor: colorScheme.error,
            minimumSize: const Size(180, 44),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          child: const Text('解除绑定'),
        ),
      ],
    );
  }
}

/// Keeps the workspace menu behind one quiet overflow glyph.
class _WorkspaceMenuButton extends StatelessWidget {
  const _WorkspaceMenuButton({required this.isOpen, required this.onTap});

  final bool isOpen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: '工作区菜单',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isOpen
                  ? colorScheme.surfaceContainerHigh
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              OperitIcons.more_horiz_rounded,
              size: 18,
              color: colorScheme.onSurfaceVariant.withValues(alpha: 0.85),
            ),
          ),
        ),
      ),
    );
  }
}

class _WorkspaceContributionAvatarStrip extends StatelessWidget {
  /// Creates the compact avatar strip for successfully loaded contribution usage.
  const _WorkspaceContributionAvatarStrip({required this.contributions});

  final WorkspaceContributionsState contributions;

  /// Preserves catalog order for equal counts without assigning unused sections.
  @override
  Widget build(BuildContext context) {
    final state = contributions;
    if (state is! WorkspaceContributionsReady || state.usages.isEmpty) {
      return const SizedBox.shrink();
    }
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: <Widget>[
        for (final usage in state.usages)
          _WorkspaceContributionAvatar(
            key: ValueKey(usage.identity),
            usage: usage,
          ),
      ],
    );
  }
}

class _WorkspaceContributionStateNotice extends StatelessWidget {
  /// Creates a visible status for pending or failed contribution requests.
  const _WorkspaceContributionStateNotice({required this.contributions});

  final WorkspaceContributionsState contributions;

  /// Displays the real failure instead of presenting an empty successful catalog.
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final Widget status;
    switch (contributions) {
      case WorkspaceContributionsReady():
        return const SizedBox.shrink();
      case WorkspaceContributionsLoading():
        status = _WorkspaceInlineState(
          icon: OperitIcons.sync_rounded,
          text: '正在读取工作区贡献项',
          progress: true,
          color: colors.onSurfaceVariant,
        );
      case WorkspaceContributionsFailed(:final error):
        status = _WorkspaceInlineState(
          icon: OperitIcons.error_outline_rounded,
          text: '工作区贡献项加载失败：$error',
          color: colors.error,
        );
    }
    return Padding(padding: const EdgeInsets.only(top: 8), child: status);
  }
}

class _WorkspaceContributionAvatar extends StatefulWidget {
  /// Creates one plugin-owned preview affordance in the workspace title area.
  const _WorkspaceContributionAvatar({super.key, required this.usage});

  final WorkspaceContributionUsage usage;

  /// Owns the preview request so repeated taps cannot start overlapping dialogs.
  @override
  State<_WorkspaceContributionAvatar> createState() =>
      _WorkspaceContributionAvatarState();
}

class _WorkspaceContributionAvatarState
    extends State<_WorkspaceContributionAvatar> {
  static const _clients = GeneratedCoreProxyClients(ProxyCoreRuntimeBridge());
  bool _presenting = false;

  /// Delegates the untouched preview action to its registered owning route.
  Future<void> _presentPreview() async {
    if (_presenting) {
      return;
    }
    setState(() => _presenting = true);
    try {
      await showEmbeddedContributionDialog(
        route: widget.usage.previewRoute,
        input: widget.usage.previewInput,
        context: context,
        clients: _clients,
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('贡献项预览失败：$error')));
    } finally {
      if (mounted) {
        setState(() => _presenting = false);
      }
    }
  }

  /// Keeps the original circular avatar dimensions and exposes a labeled action.
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final usage = widget.usage;
    final label = '${usage.title} · ${usage.conversationCount} 个对话';
    return Tooltip(
      message: label,
      waitDuration: const Duration(milliseconds: 450),
      child: Semantics(
        button: true,
        label: label,
        enabled: !_presenting,
        child: Material(
          shape: CircleBorder(
            side: BorderSide(
              color: colors.surface.withValues(alpha: 0.90),
              width: 1.4,
            ),
          ),
          color: colors.primaryContainer,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: _presenting ? null : () => unawaited(_presentPreview()),
            child: SizedBox.square(
              dimension: 22,
              child: ChatAvatarImage(
                avatarUri: usage.avatarUri,
                fit: BoxFit.cover,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WorkspaceInlineState extends StatelessWidget {
  /// Creates a compact inline state row for overview subsections.
  const _WorkspaceInlineState({
    required this.icon,
    required this.text,
    required this.color,
    this.progress = false,
  });

  final IconData icon;
  final String text;
  final Color color;
  final bool progress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: <Widget>[
        if (progress)
          SizedBox.square(
            dimension: 14,
            child: CircularProgressIndicator(strokeWidth: 1.8, color: color),
          )
        else
          Icon(icon, size: 15, color: color),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            text,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}
