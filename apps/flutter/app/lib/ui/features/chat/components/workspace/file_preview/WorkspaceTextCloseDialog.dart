// ignore_for_file: file_names

import 'package:flutter/material.dart';

import '../../../../../common/components/OperitDialog.dart';
import '../../../../../../l10n/generated/app_localizations.dart';
import 'WorkspaceTextDocument.dart';

/// Requires an explicit save or discard decision before closing a dirty tab.
Future<bool> confirmWorkspaceTextClose(
  BuildContext context, {
  required WorkspaceTextDocument document,
  required Future<void> Function(String text) write,
}) async {
  final l10n = AppLocalizations.of(context)!;
  final confirmed = await showOperitDialog<bool>(
    context: context,
    builder: (dialogContext) => ListenableBuilder(
      listenable: document,
      builder: (context, child) => OperitDialogScaffold(
        title: l10n.workspaceUnsavedChangesTitle,
        showCloseButton: true,
        actions: <Widget>[
          OperitDialogButton(
            label: l10n.workspaceDiscardChanges,
            onTap: document.isSaving
                ? null
                : () => Navigator.of(dialogContext).pop(true),
          ),
          OperitDialogButton(
            label: l10n.save,
            primary: true,
            onTap: document.isSaving
                ? null
                : () async {
                    await document.save(write);
                    if (dialogContext.mounted && !document.isDirty) {
                      Navigator.of(dialogContext).pop(true);
                    }
                  },
          ),
        ],
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(l10n.workspaceUnsavedChangesMessage),
            if (document.saveError != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                document.saveError.toString(),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
    ),
  );
  return confirmed == true;
}
