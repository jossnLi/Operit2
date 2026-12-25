// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:operit_folder_access/operit_folder_access.dart';

import '../../../core/proxy/generated/CoreProxyClients.g.dart'
    show GeneratedChatRuntimeHolderMainCoreProxy;
import '../../../core/proxy/generated/CoreProxyModels.g.dart' as core_proxy;
import '../../../l10n/generated/app_localizations.dart';
import '../../common/components/OperitDialog.dart';

import 'package:operit2/ui/common/icons/operit_icons.dart';
import 'package:operit_ui/operit_ui.dart' show OperitPalette;

enum ConversationAction {
  searchMessages,
  viewFavorites,
  openInWindow,
  rename,
  moveUp,
  moveDown,
  bindWorkspace,
  moveToWorkspace,
  togglePinned,
  toggleLocked,
  promoteToRoot,
  unbindWorkspace,
  delete,
}

class RenameConversationDialog extends StatefulWidget {
  const RenameConversationDialog({super.key, required this.history});

  final core_proxy.ChatHistoryListItem history;

  @override
  State<RenameConversationDialog> createState() =>
      _RenameConversationDialogState();
}

class _RenameConversationDialogState extends State<RenameConversationDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.history.title,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return OperitDialogScaffold(
      title: l10n.renameConversationTitle,
      contentPadding: const EdgeInsets.fromLTRB(22, 4, 22, 4),
      actionsPadding: const EdgeInsets.fromLTRB(22, 6, 22, 16),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: Text(l10n.save),
        ),
      ],
      child: TextField(
        controller: _controller,
        autofocus: true,
        decoration: InputDecoration(labelText: l10n.newTitleLabel),
        textInputAction: TextInputAction.done,
        onSubmitted: (value) => Navigator.of(context).pop(value),
      ),
    );
  }
}

class DeleteConversationDialog extends StatelessWidget {
  const DeleteConversationDialog({super.key, required this.history});

  final core_proxy.ChatHistoryListItem history;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return OperitConfirmDialog(
      title: l10n.deleteConversationTitle,
      message: l10n.deleteConversationMessage(history.title),
      confirmLabel: l10n.delete,
      cancelLabel: l10n.cancel,
      destructive: true,
      confirmValue: true,
    );
  }
}

class DeleteWorkspaceDialog extends StatelessWidget {
  const DeleteWorkspaceDialog({
    super.key,
    required this.name,
    this.recordMissing = false,
  });

  final String name;
  final bool recordMissing;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return OperitConfirmDialog(
      title: '删除工作区',
      message: recordMissing
          ? '该工作区的项目记录已缺失。确定解除所有会话与该工作区的绑定，并从侧边栏移除？\n\n会话和文件会保留。'
          : '确定删除工作区“$name”？\n\n共享默认区域及其中的文件将被删除，所有会话与该工作区的绑定及目录挂载将解除。会话和挂载目录中的原始文件会保留。',
      confirmLabel: l10n.delete,
      cancelLabel: l10n.cancel,
      destructive: true,
      confirmValue: true,
    );
  }
}

class WorkspaceSettingsDialog extends StatefulWidget {
  /// Edits mounted folders for the selected workspace independently of active chats.
  const WorkspaceSettingsDialog({
    super.key,
    required this.workspace,
    required this.core,
  });

  final core_proxy.Workspace workspace;
  final GeneratedChatRuntimeHolderMainCoreProxy core;

  /// Opens the standalone workspace folder-mount settings dialog.
  static Future<void> show(
    BuildContext context,
    core_proxy.Workspace workspace,
    GeneratedChatRuntimeHolderMainCoreProxy core,
  ) => showOperitDialog<void>(
    context: context,
    builder: (_) => WorkspaceSettingsDialog(workspace: workspace, core: core),
  );

  @override
  State<WorkspaceSettingsDialog> createState() =>
      _WorkspaceSettingsDialogState();
}

class _WorkspaceSettingsDialogState extends State<WorkspaceSettingsDialog> {
  late core_proxy.Workspace _workspace = widget.workspace;
  bool _mutating = false;
  String? _error;

  Future<void> _addFolder() async {
    if (_mutating) return;
    final source = await OperitFolderAccess.pickWorkspaceDirectory();
    if (!mounted || source == null) return;
    setState(() {
      _mutating = true;
      _error = null;
    });
    try {
      final updated = await widget.core.mountWorkspaceFolder(
        workspaceId: _workspace.id,
        source: source.encode(),
      );
      if (!mounted) return;
      setState(() {
        _workspace = updated;
        _mutating = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _mutating = false;
        _error = error.toString();
      });
    }
  }

  Future<void> _removeFolder(core_proxy.WorkspaceFolder folder) async {
    if (_mutating || _workspace.folders.length <= 1) return;
    setState(() {
      _mutating = true;
      _error = null;
    });
    try {
      final updated = await widget.core.unmountWorkspaceFolder(
        workspaceId: _workspace.id,
        folderName: folder.name,
        folderPath: folder.path,
      );
      if (!mounted) return;
      setState(() {
        _workspace = updated;
        _mutating = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _mutating = false;
        _error = error.toString();
      });
    }
  }

  (IconData, String) _scopeForPath(String path) {
    final address = Uri.parse(path);
    final local = address.scheme == 'vfs'
        ? address.path
        : address.hasAuthority
        ? '/${address.host}${address.path}'
        : address.path;
    if (local.startsWith('/virtual/')) {
      return (OperitIcons.folder_outlined, '外部');
    }
    if (local.startsWith('/workspaces/')) {
      return (OperitIcons.cloud_outlined, '共享');
    }
    return (OperitIcons.computer_rounded, '本机');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final folders = _workspace.folders;
    return OperitDialogScaffold(
      title: '${_workspace.name}（${folders.length} 个文件夹）',
      maxWidth: 500,
      actions: <Widget>[
        TextButton.icon(
          onPressed: _mutating ? null : _addFolder,
          icon: const Icon(OperitIcons.add_rounded, size: 18),
          label: const Text('挂载文件夹'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.close),
        ),
      ],
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 380),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (_error case final message?) ...<Widget>[
                Text(
                  message,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.error,
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (folders.isEmpty)
                Text(
                  '暂无挂载文件夹',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              for (var i = 0; i < folders.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(height: 8),
                _buildFolderCard(context, folders[i], folders.length <= 1),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFolderCard(
    BuildContext context,
    core_proxy.WorkspaceFolder folder,
    bool isLast,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final (icon, scope) = _scopeForPath(folder.path);
    return Container(
      key: ValueKey(folder.path),
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 18, color: scheme.primary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        folder.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: ShapeDecoration(
                        color: scheme.primary.withValues(alpha: 0.11),
                        shape: const StadiumBorder(),
                      ),
                      child: Text(
                        scope,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.primary,
                          fontSize: 10.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                SelectableText(
                  folder.path,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(OperitIcons.remove_rounded, size: 18),
            tooltip: isLast ? '至少保留一个挂载目录' : '卸载文件夹',
            onPressed: isLast || _mutating ? null : () => _removeFolder(folder),
          ),
        ],
      ),
    );
  }
}

class ConversationActionDialog extends StatelessWidget {
  const ConversationActionDialog({
    super.key,
    required this.history,
    required this.canOpenInWindow,
    required this.canMoveUp,
    required this.canMoveDown,
    this.canMoveToWorkspace = false,
  });

  final core_proxy.ChatHistoryListItem history;
  final bool canOpenInWindow;
  final bool canMoveUp;
  final bool canMoveDown;
  final bool canMoveToWorkspace;

  /// Offers chat actions and explicit detachment for existing workspace bindings.
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final palette = OperitPalette.of(context);
    final listActions = <Widget>[
      if (canOpenInWindow)
        _ConversationActionTile(
          icon: OperitIcons.open_in_new_rounded,
          label: '在新窗口打开',
          onTap: () =>
              Navigator.of(context).pop(ConversationAction.openInWindow),
        ),
      _ConversationActionTile(
        icon: OperitIcons.edit_outlined,
        label: l10n.editTitle,
        onTap: () => Navigator.of(context).pop(ConversationAction.rename),
      ),
      _ConversationOrderRow(
        upLabel: l10n.moveUp,
        downLabel: l10n.moveDown,
        onMoveUp: canMoveUp
            ? () => Navigator.of(context).pop(ConversationAction.moveUp)
            : null,
        onMoveDown: canMoveDown
            ? () => Navigator.of(context).pop(ConversationAction.moveDown)
            : null,
      ),
      _ConversationActionTile(
        icon: OperitIcons.folder_open_outlined,
        label: '项目绑定',
        onTap: () =>
            Navigator.of(context).pop(ConversationAction.bindWorkspace),
      ),
      if (canMoveToWorkspace)
        _ConversationActionTile(
          icon: OperitIcons.drive_file_move_outlined,
          label: '移动到项目',
          onTap: () =>
              Navigator.of(context).pop(ConversationAction.moveToWorkspace),
        ),
      _ConversationActionTile(
        icon: OperitIcons.push_pin_outlined,
        label: history.pinned ? l10n.unpin : l10n.pin,
        onTap: () => Navigator.of(context).pop(ConversationAction.togglePinned),
      ),
      _ConversationActionTile(
        icon: history.locked
            ? OperitIcons.lock_open_rounded
            : OperitIcons.lock_outline_rounded,
        label: history.locked ? l10n.unlock : l10n.lock,
        onTap: () => Navigator.of(context).pop(ConversationAction.toggleLocked),
      ),
      if (history.workspaceId?.trim().isNotEmpty == true)
        _ConversationActionTile(
          icon: OperitIcons.link_off_rounded,
          label: l10n.workspaceUnbindTitle,
          onTap: () =>
              Navigator.of(context).pop(ConversationAction.unbindWorkspace),
        ),
      if (history.parentChatId != null)
        _ConversationActionTile(
          icon: OperitIcons.vertical_align_top_rounded,
          label: l10n.chatPromoteToRoot,
          onTap: () =>
              Navigator.of(context).pop(ConversationAction.promoteToRoot),
        ),
    ];

    return OperitDialogScaffold(
      title: history.title,
      maxWidth: 400,
      maxHeight: MediaQuery.sizeOf(context).height * 0.86,
      expandContent: false,
      showCloseButton: true,
      contentPadding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: _ConversationQuickButton(
                    icon: OperitIcons.search_rounded,
                    label: l10n.messageLocatorSearchMessages,
                    onTap: () => Navigator.of(
                      context,
                    ).pop(ConversationAction.searchMessages),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ConversationQuickButton(
                    icon: OperitIcons.star_outline_rounded,
                    label: l10n.messageLocatorViewFavorites,
                    onTap: () => Navigator.of(
                      context,
                    ).pop(ConversationAction.viewFavorites),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(
                color: Theme.of(
                  context,
                ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.48),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: palette.lineSoft),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  for (var i = 0; i < listActions.length; i++) ...<Widget>[
                    if (i > 0)
                      Padding(
                        padding: const EdgeInsets.only(left: 42),
                        child: Container(height: 1, color: palette.lineSoft),
                      ),
                    listActions[i],
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(
                color: palette.bad.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: palette.bad.withValues(alpha: 0.16)),
              ),
              clipBehavior: Clip.antiAlias,
              child: _ConversationActionTile(
                icon: OperitIcons.delete_outline_rounded,
                label: l10n.delete,
                danger: true,
                centered: true,
                onTap: () =>
                    Navigator.of(context).pop(ConversationAction.delete),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConversationQuickButton extends StatelessWidget {
  const _ConversationQuickButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Material(
      color: Theme.of(
        context,
      ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.48),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: palette.lineSoft),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(icon, size: 16, color: palette.ink2),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: palette.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConversationOrderRow extends StatelessWidget {
  const _ConversationOrderRow({
    required this.upLabel,
    required this.downLabel,
    required this.onMoveUp,
    required this.onMoveDown,
  });

  final String upLabel;
  final String downLabel;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return SizedBox(
      height: 42,
      child: Row(
        children: <Widget>[
          Expanded(
            child: _ConversationOrderSegment(
              icon: OperitIcons.keyboard_arrow_up_rounded,
              label: upLabel,
              onTap: onMoveUp,
            ),
          ),
          Container(width: 1, height: 20, color: palette.lineSoft),
          Expanded(
            child: _ConversationOrderSegment(
              icon: OperitIcons.keyboard_arrow_down_rounded,
              label: downLabel,
              onTap: onMoveDown,
            ),
          ),
        ],
      ),
    );
  }
}

class _ConversationOrderSegment extends StatelessWidget {
  const _ConversationOrderSegment({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final color = onTap == null ? palette.ink3.withValues(alpha: 0.55) : palette.ink2;
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 42,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(icon, size: 17, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(fontSize: 12.5, color: color),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConversationActionTile extends StatelessWidget {
  const _ConversationActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
    this.centered = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool danger;
  final bool centered;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final color = onTap == null
        ? palette.ink3
        : danger
        ? palette.bad
        : palette.ink;
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 42,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            mainAxisAlignment: centered
                ? MainAxisAlignment.center
                : MainAxisAlignment.start,
            children: <Widget>[
              Icon(icon, size: 17, color: danger ? palette.bad : palette.ink2),
              const SizedBox(width: 11),
              if (centered)
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: color,
                  ),
                )
              else
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, height: 1.4, color: color),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class WorkspacePickerDialog extends StatelessWidget {
  const WorkspacePickerDialog({
    super.key,
    required this.workspaces,
    this.currentWorkspaceId,
  });

  final List<core_proxy.Workspace> workspaces;
  final String? currentWorkspaceId;

  @override
  Widget build(BuildContext context) {
    final choices = workspaces
        .where((workspace) => workspace.id != currentWorkspaceId)
        .toList(growable: false);
    return OperitDialogScaffold(
      title: '移动到项目',
      contentPadding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
      actionsPadding: const EdgeInsets.fromLTRB(22, 6, 22, 16),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
      ],
      child: SizedBox(
        width: 360,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 360),
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: choices.length,
            separatorBuilder: (_, _) => Divider(
              height: 1,
              thickness: 1,
              color: OperitPalette.of(context).lineSoft,
            ),
            itemBuilder: (context, index) {
              final workspace = choices[index];
              final folderSummary = workspace.folders
                  .map((folder) => folder.path)
                  .join('\n');
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                minVerticalPadding: 10,
                leading: Icon(
                  OperitIcons.folder_special_outlined,
                  size: 17,
                  color: OperitPalette.of(context).ink3,
                ),
                title: Text(
                  workspace.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.35,
                    color: OperitPalette.of(context).ink,
                  ),
                ),
                subtitle: Text(
                  folderSummary,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.45,
                    color: OperitPalette.of(context).ink3,
                  ),
                ),
                onTap: () => Navigator.of(context).pop(workspace.id),
              );
            },
          ),
        ),
      ),
    );
  }
}
