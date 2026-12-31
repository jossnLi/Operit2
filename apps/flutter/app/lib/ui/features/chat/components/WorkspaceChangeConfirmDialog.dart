// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:operit_ui/operit_ui.dart' show OperitPalette;

import '../../../common/components/OperitDialog.dart';
import '../viewmodel/ChatViewModel.dart';
import 'workspace/WorkspaceFileIcon.dart';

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

  /// Builds a clean confirmation dialog with official file icons and clear impact boundaries.
  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final title = switch (mode) {
      WorkspaceChangeConfirmMode.rollback => '撤销本轮工作区变更？',
      WorkspaceChangeConfirmMode.editAndResend => '确认编辑并重发？',
    };
    final message = switch (mode) {
      WorkspaceChangeConfirmMode.rollback =>
        '工作区将恢复到该消息之前的状态，并删除该消息及之后的对话。',
      WorkspaceChangeConfirmMode.editAndResend =>
        '工作区将恢复到该消息之前的状态，并用编辑后的内容重新发送。',
    };
    final confirmText = switch (mode) {
      WorkspaceChangeConfirmMode.rollback => '确认撤销',
      WorkspaceChangeConfirmMode.editAndResend => '保存并重发',
    };
    final isDestructive = mode == WorkspaceChangeConfirmMode.rollback;

    return OperitDialogScaffold(
      title: title,
      maxWidth: 460,
      showCloseButton: false,
      actions: <Widget>[
        OperitDialogButton(
          label: '取消',
          onTap: () => Navigator.of(context).pop(),
        ),
        OperitDialogButton(
          label: confirmText,
          primary: !isDestructive,
          destructive: isDestructive,
          onTap: () async {
            await onConfirm();
            if (context.mounted) {
              Navigator.of(context).pop();
            }
          },
        ),
      ],
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 380),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              message,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.58,
                color: palette.ink2,
              ),
            ),
            const SizedBox(height: 14),
            if (changes.isEmpty)
              Text(
                '没有检测到工作区文件变化。',
                style: TextStyle(fontSize: 13, color: palette.ink3),
              )
            else
              Flexible(
                child: Container(
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(
                        color: palette.line.withValues(alpha: 0.7),
                        width: 0.8,
                      ),
                      bottom: BorderSide(
                        color: palette.line.withValues(alpha: 0.7),
                        width: 0.8,
                      ),
                    ),
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    itemCount: changes.length,
                    separatorBuilder: (_, _) => Divider(
                      height: 1,
                      thickness: 0.6,
                      color: palette.line.withValues(alpha: 0.45),
                    ),
                    itemBuilder: (context, index) {
                      final change = changes[index];
                      final typeLabel = _changeBadgeLabel(change.changeType);
                      return Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 2,
                          vertical: 8,
                        ),
                        child: Row(
                          children: <Widget>[
                            buildWorkspaceFileIcon(change.path, size: 15),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                _compactDisplayPath(change.path),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontFamily: 'monospace',
                                  color: palette.ink,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              typeLabel,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: isDestructive
                                    ? palette.bad
                                    : palette.ink3,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

String _changeBadgeLabel(Object? changeType) {
  final type = changeType.toString().toLowerCase();
  if (type.contains('delete') || type.contains('remove')) {
    return '恢复';
  }
  if (type.contains('create') || type.contains('add')) {
    return '移除';
  }
  return '回滚';
}

String _compactDisplayPath(String rawPath) {
  final normalized = rawPath.replaceAll('\\', '/');
  final segments = normalized
      .split('/')
      .where((part) => part.isNotEmpty)
      .toList(growable: false);
  if (segments.length <= 2) {
    return normalized;
  }
  return '${segments[segments.length - 2]}/${segments.last}';
}
