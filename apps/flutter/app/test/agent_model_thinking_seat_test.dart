import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:operit2/core/bridge/OperitRuntimeBridge.dart';
import 'package:operit2/core/link/CoreLinkCodec.dart';
import 'package:operit2/core/link/CoreLinkProtocol.dart';
import 'package:operit2/core/proxy/generated/CoreProxyClients.g.dart';
import 'package:operit2/core/proxy/generated/CoreProxyModels.g.dart' as core;
import 'package:operit2/data/preferences/UserPreferencesManager.dart';
import 'package:operit2/ui/features/chat/components/style/input/agent/AgentModelThinkingSeat.dart';
import 'package:operit2/ui/theme/OperitTheme.dart';
import 'package:operit_ui/operit_ui.dart';

void main() {
  testWidgets(
    'AgentModelThinkingSeat shows effort label for single-off, always-on, and multi-level models',
    (tester) async {
      final bridge = _ThinkingSeatBridge(
        settings: const core.ModelThinkingSettings(
          spec: core.ModelThinkingSpec(
            supported: false,
            toggle: false,
            efforts: <core.ThinkingLevel>[],
            budget: null,
          ),
          source: core.ThinkingSpecSource.catalog,
          catalog: null,
          levels: <core.ThinkingLevelOption>[
            core.ThinkingLevelOption(
              level: core.ThinkingLevel.off,
              budgetTokens: null,
            ),
          ],
          current: core.ThinkingLevel.off,
          chosen: false,
        ),
      );
      await _pumpSeat(tester, bridge);
      expect(find.text('agnes-3.0-flash'), findsOneWidget);
      expect(find.text('off'), findsOneWidget);

      bridge.settings = const core.ModelThinkingSettings(
        spec: core.ModelThinkingSpec(
          supported: true,
          toggle: false,
          efforts: <core.ThinkingLevel>[],
          budget: null,
        ),
        source: core.ThinkingSpecSource.catalog,
        catalog: null,
        levels: <core.ThinkingLevelOption>[],
        current: null,
        chosen: false,
      );
      await _pumpSeat(
        tester,
        bridge,
        binding: const core.FunctionModelBinding(
          providerId: 'p1',
          modelId: 'agnes-always-on',
          followsChat: false,
        ),
      );
      expect(find.text('on'), findsOneWidget);

      bridge.settings = const core.ModelThinkingSettings(
        spec: core.ModelThinkingSpec(
          supported: true,
          toggle: true,
          efforts: <core.ThinkingLevel>[
            core.ThinkingLevel.low,
            core.ThinkingLevel.medium,
            core.ThinkingLevel.high,
          ],
          budget: null,
        ),
        source: core.ThinkingSpecSource.catalog,
        catalog: null,
        levels: <core.ThinkingLevelOption>[
          core.ThinkingLevelOption(
            level: core.ThinkingLevel.low,
            budgetTokens: null,
          ),
          core.ThinkingLevelOption(
            level: core.ThinkingLevel.medium,
            budgetTokens: null,
          ),
          core.ThinkingLevelOption(
            level: core.ThinkingLevel.high,
            budgetTokens: null,
          ),
        ],
        current: core.ThinkingLevel.medium,
        chosen: true,
      );
      await _pumpSeat(
        tester,
        bridge,
        binding: const core.FunctionModelBinding(
          providerId: 'p1',
          modelId: 'gpt-5.6-luna',
          followsChat: false,
        ),
      );
      expect(find.text('medium'), findsOneWidget);
    },
  );

  testWidgets(
    'ThemeAgentComposerBody keeps symmetric left/right edge spacing for 32dp targets',
    (tester) async {
      await tester.pumpWidget(
        OperitTheme(
          initialThemePreferenceSnapshot:
              UserPreferencesManager.defaultThemePreferenceSnapshot,
          initialThemeIsReady: false,
          unconfiguredChildEnabled: true,
          hostInteractionHostsEnabled: false,
          child: Scaffold(
            body: Center(
              child: SizedBox(
                width: 360,
                child: ThemeComposerCard(
                  inputStyle: ThemePreferenceDefaults.INPUT_STYLE_AGENT,
                  floating: true,
                  transparentSurface: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ThemeAgentComposerBody(
                      editor: const SizedBox(height: 24),
                      attachment: ThemeComposerIconTarget(
                        key: const ValueKey('composer.attach'),
                        icon: OperitIcons.add_rounded,
                        color: Colors.black,
                        onTap: () {},
                        tooltip: 'add',
                        size: 21,
                        targetSize: 32,
                      ),
                      action: ThemeComposerActionButton(
                        key: const ValueKey('composer.action'),
                        processing: false,
                        progress: null,
                        background: Colors.grey,
                        foreground: Colors.black,
                        icon: OperitIcons.mic_none_rounded,
                        tooltip: 'mic',
                        onPressed: () {},
                        buttonSize: 32,
                        contentSize: 32,
                        iconSize: 16,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final surfaceRect = tester.getRect(
        find.byKey(const ValueKey<String>('chat.input.surface')),
      );
      final attachRect = tester.getRect(
        find.byKey(const ValueKey('composer.attach')),
      );
      final actionRect = tester.getRect(
        find.byKey(const ValueKey('composer.action')),
      );
      expect(
        attachRect.left - surfaceRect.left,
        closeTo(16.0 - ThemeAgentComposerBody.leadingVisualOffset, 0.1),
      );
      expect(surfaceRect.right - actionRect.right, closeTo(16.0, 0.1));
    },
  );

  testWidgets(
    'ThemeClassicComposerBody keeps symmetric 16dp outer spacing and aligns leading action',
    (tester) async {
      await tester.pumpWidget(
        OperitTheme(
          initialThemePreferenceSnapshot:
              UserPreferencesManager.defaultThemePreferenceSnapshot,
          initialThemeIsReady: false,
          unconfiguredChildEnabled: true,
          hostInteractionHostsEnabled: false,
          child: Scaffold(
            body: Center(
              child: SizedBox(
                width: 360,
                child: ThemeComposerCard(
                  inputStyle: ThemePreferenceDefaults.INPUT_STYLE_CLASSIC,
                  floating: true,
                  transparentSurface: false,
                  child: ThemeClassicComposerBody(
                    inputExpanded: false,
                    editor: const SizedBox(height: 24),
                    attachment: ThemeComposerIconTarget(
                      key: const ValueKey('classic.attach'),
                      icon: OperitIcons.add_rounded,
                      color: Colors.black,
                      onTap: () {},
                      tooltip: 'add',
                      size: 20,
                      targetSize: 32,
                    ),
                    action: ThemeComposerActionButton(
                      key: const ValueKey('classic.action'),
                      processing: false,
                      progress: null,
                      background: Colors.blue,
                      foreground: Colors.white,
                      icon: OperitIcons.mic_none_rounded,
                      tooltip: 'mic',
                      onPressed: () {},
                      buttonSize: 32,
                      contentSize: 32,
                      iconSize: 16,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final surfaceRect = tester.getRect(
        find.byKey(const ValueKey<String>('chat.input.surface')),
      );
      final attachRect = tester.getRect(
        find.byKey(const ValueKey('classic.attach')),
      );
      final actionRect = tester.getRect(
        find.byKey(const ValueKey('classic.action')),
      );
      final leftInset =
          attachRect.left -
          surfaceRect.left +
          ThemeClassicComposerBody.leadingVisualOffset;
      final rightInset = surfaceRect.right - actionRect.right;
      expect(leftInset, closeTo(rightInset, 0.1));
      expect(rightInset, closeTo(17.0, 0.1));
    },
  );
}

Future<void> _pumpSeat(
  WidgetTester tester,
  _ThinkingSeatBridge bridge, {
  core.FunctionModelBinding binding = const core.FunctionModelBinding(
    providerId: 'p1',
    modelId: 'agnes-3.0-flash',
    followsChat: false,
  ),
}) async {
  await tester.pumpWidget(
    OperitTheme(
      initialThemePreferenceSnapshot:
          UserPreferencesManager.defaultThemePreferenceSnapshot,
      initialThemeIsReady: false,
      unconfiguredChildEnabled: true,
      hostInteractionHostsEnabled: false,
      child: Scaffold(
        body: Center(
          child: AgentModelThinkingSeat(
            clients: GeneratedCoreProxyClients(bridge),
            modelLabel: binding.modelId,
            providerTypeId: 'anthropic',
            providerName: 'Anthropic',
            chatBinding: binding,
            modelProfiles: const <core.ProviderProfile>[],
            fullModelPickerOpen: false,
            anchorLink: LayerLink(),
            anchorKey: GlobalKey(),
            onOpenFullModelPicker: () {},
            onSelectQuickModel: (_, _) async {},
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class _ThinkingSeatBridge extends OperitRuntimeBridge {
  _ThinkingSeatBridge({required this.settings});

  core.ModelThinkingSettings settings;

  @override
  Future<Uint8List> callBytes(CoreCallRequest request) async {
    final Object? result = switch (request.methodName) {
      'getThinkingSettingsForModel' => settings.toJson(),
      _ => null,
    };
    return encodeCoreLink(<Object?>[0, result]);
  }

  @override
  Future<CorePushSink> push(CorePushRequest request) {
    throw UnsupportedError('Push streams are not used by this test');
  }

  @override
  Future<CoreEvent> watchSnapshot(CoreWatchRequest request) {
    throw UnsupportedError('Watch snapshots are not used by this test');
  }

  @override
  Stream<CoreEvent> watchStream(CoreWatchRequest request) {
    throw UnsupportedError('Watch streams are not used by this test');
  }
}
