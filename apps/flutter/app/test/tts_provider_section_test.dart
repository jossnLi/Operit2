import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:operit2/core/bridge/OperitRuntimeBridge.dart';
import 'package:operit2/core/link/CoreLinkCodec.dart';
import 'package:operit2/core/link/CoreLinkProtocol.dart';
import 'package:operit2/core/proxy/generated/CoreProxyClients.g.dart';
import 'package:operit2/core/proxy/generated/CoreProxyModels.g.dart' as core;
import 'package:operit2/data/preferences/UserPreferencesManager.dart';
import 'package:operit2/l10n/generated/app_localizations.dart';
import 'package:operit2/ui/features/settings/tts/TtsSettingsPanel.dart';
import 'package:operit2/ui/theme/OperitTheme.dart';

/// Verifies the speech list states the live voice and keeps editing one tap in.
void main() {
  testWidgets('the list names the live voice and opens one provider page', (
    tester,
  ) async {
    final bridge = _TtsSettingsBridge();
    await _pumpSection(tester, bridge);

    expect(find.text('语音合成'), findsOneWidget);
    expect(find.text('系统 TTS'), findsOneWidget);
    expect(find.text('系统默认音色'), findsOneWidget);
    expect(find.text('当前'), findsOneWidget);
    expect(find.text('SiliconFlow'), findsOneWidget);
    expect(find.text('2 个音色'), findsOneWidget);

    await tester.tap(find.text('SiliconFlow'));
    await tester.pumpAndSettle();

    expect(find.text('音色'), findsOneWidget);
    expect(find.text('remote-model · remote-voice'), findsOneWidget);
    expect(find.text('试听'), findsNothing);
    expect(find.text('供应商设置'), findsNothing);

    await tester.tap(find.text('连接'));
    await tester.pumpAndSettle();

    expect(find.text('供应商类型'), findsOneWidget);
    expect(find.text('编辑连接参数'), findsOneWidget);
    expect(find.text('删除供应商'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('switching the live voice from its editor reaches the list', (
    tester,
  ) async {
    final bridge = _TtsSettingsBridge();
    await _pumpSection(tester, bridge);
    await tester.tap(find.text('SiliconFlow'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('remote-model · remote-voice'));
    await tester.pumpAndSettle();
    expect(find.text('编辑 TTS 音色'), findsOneWidget);

    await tester.tap(find.text('设为当前音色'));
    await tester.pump();
    bridge.completeSelection();
    await tester.pumpAndSettle();

    expect(find.text('编辑 TTS 音色'), findsNothing);
    expect(find.text('当前'), findsOneWidget);
    expect(bridge.currentConfigId, 'remote');

    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();

    expect(find.text('remote-model · remote-voice'), findsOneWidget);
    expect(find.text('系统默认音色'), findsNothing);
    expect(find.text('当前'), findsOneWidget);

    // 切换成功的提示条带着 3.5s 的自动消失计时器，测试结束前要让它走完，
    // 否则 teardown 会因为还有 pending timer 而失败。
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('deleting an inactive voice only touches its configuration', (
    tester,
  ) async {
    final bridge = _TtsSettingsBridge();
    await _pumpSection(tester, bridge);
    await tester.tap(find.text('SiliconFlow'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('remote-model · remote-voice'));
    await tester.pumpAndSettle();

    expect(find.text('删除音色'), findsOneWidget);
    await tester.tap(find.text('删除音色'));
    await tester.pumpAndSettle();

    final deletions = bridge.calls.where(
      (call) => call.methodName == 'deleteTtsConfig',
    );
    expect(deletions, hasLength(1));
    expect(deletions.single.args, <String, Object?>{'id': 'remote'});
    expect(bridge.configs.map((config) => config.id), <String>[
      'system',
      'remote-2',
    ]);
    expect(bridge.currentConfigId, 'system');
    expect(tester.takeException(), isNull);
  });

  testWidgets('the live voice still cannot be deleted', (tester) async {
    final bridge = _TtsSettingsBridge();
    await _pumpSection(tester, bridge);
    await tester.tap(find.text('系统 TTS'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('系统默认音色'));
    await tester.pumpAndSettle();

    expect(find.text('编辑 TTS 音色'), findsOneWidget);
    // The editor is a pushed page, so the list underneath is offstage; read the
    // localizations from the editor's own title instead.
    final l10n = AppLocalizations.of(
      tester.element(find.text('编辑 TTS 音色')),
    )!;
    expect(
      find.text(l10n.settingsTtsCurrentConfigCannotDelete),
      findsOneWidget,
    );
    expect(find.text('删除音色'), findsNothing);
    expect(find.text('设为当前音色'), findsNothing);
    expect(
      bridge.calls.where((call) => call.methodName == 'deleteTtsConfig'),
      isEmpty,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('provider settings open the shared editor page', (tester) async {
    final bridge = _TtsSettingsBridge();
    await _pumpSection(tester, bridge);
    await tester.tap(find.text('SiliconFlow'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('连接'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('编辑连接参数'));
    await tester.pumpAndSettle();

    expect(find.text('编辑 TTS 供应商'), findsOneWidget);
    expect(find.text('调整 TTS 连接'), findsOneWidget);
    expect(find.text('SILICONFLOW_TTS'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(DropdownButtonFormField<String>), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a pending selection can complete after the page is removed', (
    tester,
  ) async {
    final bridge = _TtsSettingsBridge();
    await _pumpSection(tester, bridge);
    await tester.tap(find.text('SiliconFlow'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('remote-model · remote-voice'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('设为当前音色'));
    await tester.pump();

    await tester.pumpWidget(const SizedBox.shrink());
    bridge.completeSelection();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}

/// Mounts the synthesis section the same way the settings page does.
Future<void> _pumpSection(
  WidgetTester tester,
  _TtsSettingsBridge bridge,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(600, 1200);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    OperitTheme(
      initialThemePreferenceSnapshot:
          UserPreferencesManager.defaultThemePreferenceSnapshot,
      initialThemeIsReady: false,
      unconfiguredChildEnabled: true,
      hostInteractionHostsEnabled: false,
      child: Scaffold(
        body: SingleChildScrollView(
          child: TtsProviderSection(
            clients: GeneratedCoreProxyClients(bridge),
            initiallyExpanded: false,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Creates a complete voice configuration for the generated Core protocol.
core.CoreOperitModelTtsConfigTtsConfig _config({
  required String id,
  required String name,
  required String providerType,
  String model = '',
  String voice = '',
}) {
  return core.CoreOperitModelTtsConfigTtsConfig(
    id: id,
    name: name,
    providerType: providerType,
    endpoint: '',
    apiKey: '',
    model: model,
    voice: voice,
    responseFormat: 'wav',
    speed: 1,
    httpMethod: 'POST',
    requestBody: '',
    contentType: 'application/json',
    headers: const [],
    responsePipeline: const [],
    createdAt: 0,
    updatedAt: 0,
  );
}

/// Implements only independent TTS configuration calls and rejects domain lookups.
class _TtsSettingsBridge extends OperitRuntimeBridge {
  final List<CoreCallRequest> calls = <CoreCallRequest>[];
  final List<core.CoreOperitModelTtsConfigTtsConfig> configs =
      <core.CoreOperitModelTtsConfigTtsConfig>[
        _config(id: 'system', name: '系统 TTS', providerType: 'SYSTEM_TTS'),
        _config(
          id: 'remote',
          name: 'SiliconFlow',
          providerType: 'SILICONFLOW_TTS',
          model: 'remote-model',
          voice: 'remote-voice',
        ),
        _config(
          id: 'remote-2',
          name: 'SiliconFlow',
          providerType: 'SILICONFLOW_TTS',
          model: 'remote-model',
          voice: 'remote-voice-2',
        ),
      ];
  String currentConfigId = 'system';
  late Completer<Uint8List> selection;
  late String requestedConfigId;

  /// Completes persistence separately from the button tap to expose loading frames.
  void completeSelection() {
    currentConfigId = requestedConfigId;
    selection.complete(encodeCoreLink(<Object?>[0, currentConfigId]));
  }

  /// Records exact method calls and returns encoded Core response values.
  @override
  Future<Uint8List> callBytes(CoreCallRequest request) async {
    calls.add(request);
    final Object? result;
    switch (request.methodName) {
      case 'getAllTtsConfigs':
        result = configs.map((config) => config.toJson()).toList();
      case 'getCurrentTtsConfigId':
        result = currentConfigId;
      case 'getProviderCatalogEntries':
        result = <Object?>[
          const core.TtsProviderCatalogEntry(
            providerTypeId: 'SYSTEM_TTS',
            displayName: '系统 TTS',
            defaultEndpoint: '',
            defaultModel: '',
            defaultResponseFormat: 'wav',
            defaultHttpMethod: 'POST',
            defaultContentType: 'application/json',
            defaultRequestBody: '',
            defaultHeaders: [],
            defaultResponsePipeline: [],
            operations: [],
          ).toJson(),
          const core.TtsProviderCatalogEntry(
            providerTypeId: 'SILICONFLOW_TTS',
            displayName: 'SiliconFlow',
            defaultEndpoint: 'https://api.siliconflow.cn/v1/audio/speech',
            defaultModel: 'FunAudioLLM/CosyVoice2-0.5B',
            defaultResponseFormat: 'mp3',
            defaultHttpMethod: 'POST',
            defaultContentType: 'application/json',
            defaultRequestBody: '',
            defaultHeaders: [],
            defaultResponsePipeline: [],
            operations: [],
          ).toJson(),
        ];
      case 'deleteTtsConfig':
        final id = (request.args as Map)['id'] as String;
        if (id == currentConfigId) {
          throw StateError('The current TTS configuration cannot be deleted');
        }
        final count = configs.length;
        configs.removeWhere((config) => config.id == id);
        result = configs.length != count;
      case 'setCurrentTtsConfigId':
        requestedConfigId = (request.args as Map)['id'] as String;
        selection = Completer<Uint8List>();
        return selection.future;
      default:
        throw UnsupportedError('Unexpected Core call: ${request.methodName}');
    }
    return encodeCoreLink(<Object?>[0, result]);
  }

  /// Rejects push streams because voice selection only issues direct calls.
  @override
  Future<CorePushSink> push(CorePushRequest request) {
    throw UnsupportedError('Push streams are not used by this test');
  }

  /// Rejects watch snapshots because this section loads data through direct calls.
  @override
  Future<CoreEvent> watchSnapshot(CoreWatchRequest request) {
    throw UnsupportedError('Watch snapshots are not used by this test');
  }

  /// Rejects watch streams because this section loads data through direct calls.
  @override
  Stream<CoreEvent> watchStream(CoreWatchRequest request) {
    throw UnsupportedError('Watch streams are not used by this test');
  }
}
