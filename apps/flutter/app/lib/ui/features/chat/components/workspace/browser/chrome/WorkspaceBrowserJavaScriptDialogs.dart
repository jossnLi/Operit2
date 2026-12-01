// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:webview_all/webview_all.dart';

import '../../../../../../../l10n/generated/app_localizations.dart';
import '../../../../../../common/components/OperitDialog.dart';
import '../../../../../../components/forms/OperitFieldRow.dart';
import '../../../../../../theme/OperitInputDecoration.dart';

Future<void> showWorkspaceBrowserAlertDialog(
  BuildContext context,
  JavaScriptAlertDialogRequest request,
) async {
  await showOperitDialog<void>(
    context: context,
    builder: (dialogContext) {
      final l10n = AppLocalizations.of(dialogContext)!;
      return OperitDialogScaffold(
        title: _hostLabel(l10n, request.url),
        showCloseButton: true,
        actions: <Widget>[
          OperitDialogButton(
            label: l10n.ok,
            primary: true,
            onTap: () => Navigator.of(dialogContext).pop(),
          ),
        ],
        child: SelectableText(request.message),
      );
    },
  );
}

Future<bool> showWorkspaceBrowserConfirmDialog(
  BuildContext context,
  JavaScriptConfirmDialogRequest request,
) async {
  final result = await showOperitDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final l10n = AppLocalizations.of(dialogContext)!;
      return OperitDialogScaffold(
        title: _hostLabel(l10n, request.url),
        showCloseButton: true,
        actions: <Widget>[
          OperitDialogButton(
            label: l10n.cancel,
            onTap: () => Navigator.of(dialogContext).pop(false),
          ),
          OperitDialogButton(
            label: l10n.ok,
            primary: true,
            onTap: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
        child: SelectableText(request.message),
      );
    },
  );
  return result == true;
}

Future<String> showWorkspaceBrowserPromptDialog(
  BuildContext context,
  JavaScriptTextInputDialogRequest request,
) async {
  final controller = TextEditingController(text: request.defaultText ?? '');
  final result = await showOperitDialog<String>(
    context: context,
    builder: (dialogContext) {
      final l10n = AppLocalizations.of(dialogContext)!;
      return OperitDialogScaffold(
        title: _hostLabel(l10n, request.url),
        showCloseButton: true,
        actions: <Widget>[
          OperitDialogButton(
            label: l10n.cancel,
            onTap: () => Navigator.of(dialogContext).pop(''),
          ),
          OperitDialogButton(
            label: l10n.ok,
            primary: true,
            onTap: () => Navigator.of(dialogContext).pop(controller.text),
          ),
        ],
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SelectableText(request.message),
            const SizedBox(height: 12),
            OperitFieldRow(
              label: l10n.ok,
              child: TextField(
                controller: controller,
                autofocus: true,
                textInputAction: TextInputAction.done,
                decoration: operitSettingsFieldDecoration(),
                onSubmitted: (value) =>
                    Navigator.of(dialogContext).pop(value),
              ),
            ),
          ],
        ),
      );
    },
  );
  controller.dispose();
  return result ?? '';
}

String _hostLabel(AppLocalizations l10n, String url) {
  final uri = Uri.tryParse(url);
  if (uri == null || uri.host.isEmpty) {
    return l10n.webPage;
  }
  return uri.host;
}
