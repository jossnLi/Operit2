// ignore_for_file: file_names

import 'package:flutter/material.dart';

import '../../../../../../../l10n/generated/app_localizations.dart';
import '../../../../../../common/components/OperitDialog.dart';

/// Keeps application targets readable and confirmation reachable on narrow screens.
Future<bool> showWorkspaceBrowserExternalNavigationDialog(
  BuildContext context,
  String url,
) async {
  final confirmed = await showOperitDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final l10n = AppLocalizations.of(dialogContext)!;
      return OperitDialogScaffold(
        title: l10n.openExternalApplication,
        showCloseButton: true,
        actions: <Widget>[
          OperitDialogButton(
            label: l10n.cancel,
            onTap: () => Navigator.of(dialogContext).pop(false),
          ),
          OperitDialogButton(
            label: l10n.open,
            primary: true,
            onTap: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
        child: SelectableText(url),
      );
    },
  );
  return confirmed == true;
}
