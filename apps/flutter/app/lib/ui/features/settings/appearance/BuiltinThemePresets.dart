// ignore_for_file: file_names

import '../../../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../../../data/preferences/UserPreferencesManager.dart';

class BuiltinThemePreset {
  const BuiltinThemePreset({
    required this.name,
    required this.overrides,
  });

  final String name;
  final Map<String, Object?> overrides;

  Map<String, Object?> buildSnapshot() {
    return <String, Object?>{
      ...UserPreferencesManager.defaultThemePreferenceSnapshot.toJson(),
      ...overrides,
    };
  }
}

const List<BuiltinThemePreset> builtinThemePresets = <BuiltinThemePreset>[
  BuiltinThemePreset(
    name: '晴空蓝',
    overrides: <String, Object?>{
      'themeMode': 'light',
      'useCustomColors': true,
      'customPrimaryColor': 0xFF2563EB,
      'customSecondaryColor': 0xFF60A5FA,
      'userChatStyle': UserPreferencesManager.CHAT_STYLE_BUBBLE,
      'aiChatStyle': UserPreferencesManager.CHAT_STYLE_BUBBLE,
      'transparentSurfaceEnabled': true,
    },
  ),
  BuiltinThemePreset(
    name: '深夜极客',
    overrides: <String, Object?>{
      'themeMode': 'dark',
      'useCustomColors': true,
      'customPrimaryColor': 0xFF3B82F6,
      'customSecondaryColor': 0xFF1D4ED8,
      'userChatStyle': UserPreferencesManager.CHAT_STYLE_CURSOR,
      'aiChatStyle': UserPreferencesManager.CHAT_STYLE_CURSOR,
      'transparentSurfaceEnabled': false,
    },
  ),
  BuiltinThemePreset(
    name: '暖阳纸墨',
    overrides: <String, Object?>{
      'themeMode': 'light',
      'useCustomColors': true,
      'customPrimaryColor': 0xFFD97757,
      'customSecondaryColor': 0xFFE5987E,
      'userChatStyle': UserPreferencesManager.CHAT_STYLE_BUBBLE,
      'aiChatStyle': UserPreferencesManager.CHAT_STYLE_BUBBLE,
      'transparentSurfaceEnabled': false,
    },
  ),
];

const String _prefsFileName = 'user_preferences';
const String _presetsVersionKey = 'builtin_theme_presets_version';
const int _currentPresetsVersion = 1;

/// Seeds built-in theme presets once without overriding existing user themes.
Future<void> ensureBuiltinThemePresets(GeneratedCoreProxyClients clients) async {
  try {
    final prefs = clients.preferencesPreferenceStorageManager;
    final stored = await prefs.getPreferences(
      fileName: _prefsFileName,
      keys: const <String>[_presetsVersionKey],
    );
    final version = stored[_presetsVersionKey];
    if (version is int && version >= _currentPresetsVersion) {
      return;
    }

    final manager = clients.application.themeConfigManager();
    final existing = await manager.list();
    final existingNames = existing.map((item) => item.name.trim()).toSet();

    for (final preset in builtinThemePresets) {
      if (existingNames.contains(preset.name)) {
        continue;
      }
      await manager.create(
        name: preset.name,
        snapshot: preset.buildSnapshot(),
      );
      existingNames.add(preset.name);
    }

    await prefs.setPreferences(
      fileName: _prefsFileName,
      values: const <String, Object?>{
        _presetsVersionKey: _currentPresetsVersion,
      },
    );
  } catch (_) {
    // Keep theme hub resilient if preferences storage is unavailable in tests.
  }
}
