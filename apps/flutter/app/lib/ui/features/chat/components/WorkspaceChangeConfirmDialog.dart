// ignore_for_file: file_names

import 'package:flutter/material.dart';

import '../../../common/components/OperitDialog.dart';
import '../viewmodel/ChatViewModel.dart';

import 'package:operit2/ui/common/icons/operit_icons.dart';

enum WorkspaceChangeConfirmMode { rollback, editAndResend }

class WorkspaceChangeConfirmDialog extends StatelessWidget {
  const WorkspaceChangeConfirmDialog({
    super.key,
    required this.mode,
    required this.changes,
    required this.onConfirm,
  });

  final WorkspaceChangeConfirmMode mode;
  final List<WorkspaceFileChange> changes;
  final Future<void> Function() onConfirm;

  /// Builds a bounded confirmation dialog with a scrollable file change list.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final title = switch (mode) {
      WorkspaceChangeConfirmMode.rollback => '确认回滚工作区',
      WorkspaceChangeConfirmMode.editAndResend => '确认编辑并重发',
    };
    final message = switch (mode) {
      WorkspaceChangeConfirmMode.rollback => '这会把工作区恢复到该消息之前的状态，并删除该消息及之后的对话。',
      WorkspaceChangeConfirmMode.editAndResend =>
        '这会把工作区恢复到该消息之前的状态，并用编辑后的内容重新发送。',
    };
    final confirmText = switch (mode) {
      WorkspaceChangeConfirmMode.rollback => '确认回滚',
      WorkspaceChangeConfirmMode.editAndResend => '保存并重发',
    };

    return OperitDialogScaffold(
      title: title,
      maxWidth: 560,
      showCloseButton: true,
      actions: <Widget>[
        OperitDialogButton(
          label: '取消',
          onTap: () => Navigator.of(context).pop(),
        ),
        OperitDialogButton(
          label: confirmText,
          primary: true,
          onTap: () async {
            await onConfirm();
            if (context.mounted) {
              Navigator.of(context).pop();
            }
          },
        ),
      ],
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(message),
            const SizedBox(height: 12),
            if (changes.isEmpty)
              Text(
                '没有检测到工作区文件变化。',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: changes.length,
                  separatorBuilder: (context, index) =>
                      const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final change = changes[index];
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        _iconForChange(change.changeType),
                        size: 18,
                        color: colorScheme.primary,
                      ),
                      title: Text(
                        change.path,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${change.changeType} · ${change.changedLines} 行',
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

IconData _iconForChange(Object? changeType) {
  final type = changeType.toString().toLowerCase();
  if (type.contains('delete')) {
    return OperitIcons.delete_outline_rounded;
  }
  if (type.contains('create') || type.contains('add')) {
    return OperitIcons.add_circle_outline_rounded;
  }
  return OperitIcons.edit_outlined;
}
