// ignore_for_file: file_names

import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../data/preferences/UserPreferencesManager.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../main/layout/NavigationLayoutMetrics.dart';
import '../components/SettingsGroup.dart';

/// Global chat input behaviour, expressed as a single grouped block.
class GlobalBehaviorSettingsPanel extends StatelessWidget {
  const GlobalBehaviorSettingsPanel({super.key});

  /// Builds the chat input group.
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
      children: <Widget>[
        SettingsGroupHeader(label: l10n.settingsGlobalBehaviorChatInputSection),
        const SettingsGroup(
          children: <Widget>[
            _EnterSendsMessageControl(),
            _LongPastedTextBehaviorControl(),
          ],
        ),
      ],
    );
  }
}

class _EnterSendsMessageControl extends StatelessWidget {
  const _EnterSendsMessageControl();

  /// Builds the shared Enter switch using the existing layout default if unset.
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ValueListenableBuilder<bool?>(
      valueListenable: UserPreferencesManager.enterSendsMessage,
      builder: (context, enabled, _) => SettingsGroupRow(
        key: const ValueKey('settings.enterSendsMessage'),
        title: l10n.settingsGlobalBehaviorEnterSendsMessage,
        subtitle: l10n.settingsGlobalBehaviorEnterSendsMessageDescription,
        trailing: SettingsGroupSwitch(
          value: enabled ?? useTabletLayoutForContext(context),
          onChanged: (value) => unawaited(
            const UserPreferencesManager().saveEnterSendsMessage(value),
          ),
        ),
        onTap: () => unawaited(
          const UserPreferencesManager().saveEnterSendsMessage(
            !(enabled ?? useTabletLayoutForContext(context)),
          ),
        ),
      ),
    );
  }
}

class _LongPastedTextBehaviorControl extends StatefulWidget {
  const _LongPastedTextBehaviorControl();

  /// Creates the mutable state for the long-paste preference controls.
  @override
  State<_LongPastedTextBehaviorControl> createState() =>
      _LongPastedTextBehaviorControlState();
}

class _LongPastedTextBehaviorControlState
    extends State<_LongPastedTextBehaviorControl> {
  final UserPreferencesManager _preferences = const UserPreferencesManager();

  /// Starts loading persisted long-paste preferences for the settings controls.
  @override
  void initState() {
    super.initState();
    unawaited(_loadSettings());
  }

  /// Loads the persisted long-paste preferences into the shared settings value.
  Future<void> _loadSettings() async {
    try {
      await _preferences.loadLongPastedTextInputSettings();
    } catch (error, stackTrace) {
      debugPrint(
        'Unable to load long pasted text preferences: $error\n$stackTrace',
      );
    }
  }

  /// Persists one complete long-paste preference value.
  Future<void> _saveSettings({
    required bool enabled,
    required int threshold,
  }) async {
    try {
      await _preferences.saveLongPastedTextInputSettings(
        enabled: enabled,
        threshold: threshold,
      );
    } catch (error, stackTrace) {
      debugPrint(
        'Unable to save long pasted text preferences: $error\n$stackTrace',
      );
    }
  }

  /// Publishes the new value and persists it in one place.
  void _update({required bool enabled, required int threshold}) {
    UserPreferencesManager.longPastedTextInputSettings.value =
        LongPastedTextInputSettings(enabled: enabled, threshold: threshold);
    unawaited(_saveSettings(enabled: enabled, threshold: threshold));
  }

  /// Shows the threshold picker as a plain list instead of a long slider.
  Future<void> _chooseThreshold(int current) async {
    final l10n = AppLocalizations.of(context)!;
    final picked = await showOperitThresholdPicker<int>(
      context: context,
      title: l10n.settingsGlobalBehaviorLongPastedTextThreshold,
      current: current,
      options: _thresholdOptions
          .map(
            (threshold) => OperitThresholdOption<int>(
              value: threshold,
              label: l10n.settingsGlobalBehaviorLongPastedTextThresholdValue(
                threshold,
              ),
            ),
          )
          .toList(),
    );
    if (picked != null && picked != current) {
      _update(enabled: true, threshold: picked);
    }
  }

  /// Builds the switch row and, only while enabled, the threshold value row.
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ValueListenableBuilder<LongPastedTextInputSettings>(
      valueListenable: UserPreferencesManager.longPastedTextInputSettings,
      builder: (context, settings, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SettingsGroupRow(
              title: l10n.settingsGlobalBehaviorLongPastedTextAsAttachment,
              subtitle: '超过阈值的内容存成附件，保持对话轻盈',
              trailing: SettingsGroupSwitch(
                value: settings.enabled,
                onChanged: (enabled) =>
                    _update(enabled: enabled, threshold: settings.threshold),
              ),
              onTap: () => _update(
                enabled: !settings.enabled,
                threshold: settings.threshold,
              ),
            ),
            if (settings.enabled) ...<Widget>[
              const SettingsGroupHairline(),
              SettingsGroupRow(
                title: l10n.settingsGlobalBehaviorLongPastedTextThreshold,
                trailing: SettingsGroupValue(
                  l10n.settingsGlobalBehaviorLongPastedTextThresholdValue(
                    settings.threshold,
                  ),
                  emphasized: true,
                ),
                onTap: () => unawaited(_chooseThreshold(settings.threshold)),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Discrete threshold values offered by the picker.
const List<int> _thresholdOptions = <int>[1200, 2000, 4000, 8000, 12000, 20000];
