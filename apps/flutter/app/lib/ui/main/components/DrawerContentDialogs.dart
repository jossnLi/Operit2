// ignore_for_file: file_names

import 'package:flutter/material.dart';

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
    return OperitDialogScaffold(
      title: l10n.chatHistory,
      maxWidth: 420,
      // A finite height puts the action list in a loose [Flexible]. The list
      // then scrolls on a short window instead of pushing Cancel past the
      // dialog's max height.
      maxHeight: MediaQuery.sizeOf(context).height,
      expandContent: false,
      contentPadding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
      ],
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                history.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            _ConversationActionTile(
              icon: OperitIcons.search_rounded,
              label: l10n.messageLocatorSearchMessages,
              onTap: () =>
                  Navigator.of(context).pop(ConversationAction.searchMessages),
            ),
            _ConversationActionTile(
              icon: OperitIcons.star_outline_rounded,
              label: l10n.messageLocatorViewFavorites,
              onTap: () =>
                  Navigator.of(context).pop(ConversationAction.viewFavorites),
            ),
            const Divider(height: 16),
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
            _ConversationActionTile(
              icon: OperitIcons.keyboard_arrow_up_rounded,
              label: l10n.moveUp,
              onTap: canMoveUp
                  ? () => Navigator.of(context).pop(ConversationAction.moveUp)
                  : null,
            ),
            _ConversationActionTile(
              icon: OperitIcons.keyboard_arrow_down_rounded,
              label: l10n.moveDown,
              onTap: canMoveDown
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
                onTap: () => Navigator.of(
                  context,
                ).pop(ConversationAction.moveToWorkspace),
              ),
            _ConversationActionTile(
              icon: OperitIcons.push_pin_outlined,
              label: history.pinned ? l10n.unpin : l10n.pin,
              onTap: () =>
                  Navigator.of(context).pop(ConversationAction.togglePinned),
            ),
            _ConversationActionTile(
              icon: history.locked
                  ? OperitIcons.lock_open_rounded
                  : OperitIcons.lock_outline_rounded,
              label: history.locked ? l10n.unlock : l10n.lock,
              onTap: () =>
                  Navigator.of(context).pop(ConversationAction.toggleLocked),
            ),
            if (history.workspaceId?.trim().isNotEmpty == true)
              _ConversationActionTile(
                icon: OperitIcons.link_off_rounded,
                label: l10n.workspaceUnbindTitle,
                onTap: () => Navigator.of(
                  context,
                ).pop(ConversationAction.unbindWorkspace),
              ),
            if (history.parentChatId != null)
              _ConversationActionTile(
                icon: OperitIcons.vertical_align_top_rounded,
                label: l10n.chatPromoteToRoot,
                onTap: () =>
                    Navigator.of(context).pop(ConversationAction.promoteToRoot),
              ),
            _ConversationActionTile(
              icon: OperitIcons.delete_outline_rounded,
              label: l10n.delete,
              danger: true,
              onTap: () => Navigator.of(context).pop(ConversationAction.delete),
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
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final color = onTap == null
        ? palette.ink3
        : danger
        ? palette.bad
        : palette.ink2;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        height: 44,
        child: Row(
          children: <Widget>[
            Icon(icon, size: 17, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.5, height: 1.4, color: color),
              ),
            ),
          ],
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
