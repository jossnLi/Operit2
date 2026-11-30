// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:operit2/core/proxy/generated/CoreProxyModels.g.dart' as core;
import 'package:operit2/l10n/generated/app_localizations.dart';

/// Function roles currently routed to one provider.
List<core.FunctionType> modelAiBoundFunctionTypes(
  Map<core.FunctionType, core.FunctionModelBinding> bindings,
  String providerId,
) {
  return <core.FunctionType>[
    for (final entry in bindings.entries)
      if (entry.value.providerId == providerId) entry.key,
  ];
}

/// Localized label for one function role.
String modelAiFunctionTypeTitle(
  AppLocalizations l10n,
  core.FunctionType functionType,
) {
  return switch (functionType) {
    core.FunctionType.chat => l10n.settingsModelFunctionChat,
    core.FunctionType.summary => l10n.settingsModelFunctionSummary,
    core.FunctionType.titleGeneration =>
      l10n.settingsModelFunctionTitleGeneration,
    core.FunctionType.memory => l10n.settingsModelFunctionMemory,
    core.FunctionType.uiController => l10n.settingsModelFunctionUiController,
    core.FunctionType.translation => l10n.settingsModelFunctionTranslation,
    core.FunctionType.grep => l10n.settingsModelFunctionGrep,
    core.FunctionType.roleResponsePlanner =>
      l10n.settingsModelFunctionRoleResponsePlanner,
    core.FunctionType.imageRecognition =>
      l10n.settingsModelFunctionImageRecognition,
    core.FunctionType.audioRecognition =>
      l10n.settingsModelFunctionAudioRecognition,
    core.FunctionType.videoRecognition =>
      l10n.settingsModelFunctionVideoRecognition,
  };
}

/// Confirmation dialogs used when deleting a configured provider.
abstract final class ModelAiDeleteProviderDialog {
  /// Explains which functions still point at the provider.
  ///
  /// Returns `true` when the user accepts releasing the non-chat functions.
  static Future<bool?> showBlocked({
    required BuildContext context,
    required List<core.FunctionType> functionTypes,
    required bool canDetach,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (context) {
        final l10n = AppLocalizations.of(context)!;
        final colorScheme = Theme.of(context).colorScheme;
        final names = functionTypes
            .map((functionType) => modelAiFunctionTypeTitle(l10n, functionType))
            .join(' · ');
        return AlertDialog(
          title: Text(l10n.delete),
          content: Text(l10n.settingsModelDeleteProviderBlocked(names)),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: canDetach
                  ? () => Navigator.of(context).pop(true)
                  : null,
              style: FilledButton.styleFrom(
                backgroundColor: colorScheme.error,
                foregroundColor: colorScheme.onError,
              ),
              child: Text(canDetach ? '解除占用并删除' : '先切换聊天模型'),
            ),
          ],
        );
      },
    );
  }

  /// Asks for the final confirmation before deleting a provider.
  static Future<bool?> showConfirm({
    required BuildContext context,
    required String providerName,
    required int modelCount,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (context) {
        final l10n = AppLocalizations.of(context)!;
        final colorScheme = Theme.of(context).colorScheme;
        return AlertDialog(
          title: Text(l10n.delete),
          content: Text(
            l10n.settingsModelDeleteProviderConfirm(providerName, modelCount),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: colorScheme.error,
                foregroundColor: colorScheme.onError,
              ),
              child: Text(l10n.settingsModelDeleteProviderConfirmAction),
            ),
          ],
        );
      },
    );
  }
}
