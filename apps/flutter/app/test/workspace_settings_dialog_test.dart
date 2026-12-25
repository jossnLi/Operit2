import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:operit2/core/bridge/OperitRuntimeBridge.dart';
import 'package:operit2/core/link/CoreLinkCodec.dart';
import 'package:operit2/core/link/CoreLinkProtocol.dart';
import 'package:operit2/core/proxy/generated/CoreProxyClients.g.dart';
import 'package:operit2/core/proxy/generated/CoreProxyModels.g.dart'
    as core_proxy;
import 'package:operit2/data/preferences/UserPreferencesManager.dart';
import 'package:operit2/l10n/generated/app_localizations.dart';
import 'package:operit2/ui/main/components/DrawerContentDialogs.dart';
import 'package:operit2/ui/theme/OperitTheme.dart';

void main() {
  testWidgets(
    'WorkspaceSettingsDialog lists mounted folders, protects the last mount, and unmounts extras',
    (tester) async {
      final unmounted = <String>[];
      final bridge = _WorkspaceDialogBridge(
        onUnmount: (name) => unmounted.add(name),
      );
      final workspace = core_proxy.Workspace(
        id: 'ws-1',
        name: 'Operit',
        folders: <core_proxy.WorkspaceFolder>[
          const core_proxy.WorkspaceFolder(
            name: 'shared',
            path: 'vfs://node-1/workspaces/shared',
          ),
          const core_proxy.WorkspaceFolder(
            name: 'docs',
            path: 'vfs://node-1/Users/demo/docs',
          ),
        ],
        createdAt: 1,
        updatedAt: 1,
      );

      await tester.pumpWidget(
        OperitTheme(
          initialThemePreferenceSnapshot:
              UserPreferencesManager.defaultThemePreferenceSnapshot,
          initialThemeIsReady: false,
          unconfiguredChildEnabled: true,
          hostInteractionHostsEnabled: false,
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('zh'),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => WorkspaceSettingsDialog.show(
                    context,
                    workspace,
                    GeneratedCoreProxyClients(bridge).chatRuntimeHolderMain,
                  ),
                  child: const Text('open-settings'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open-settings'));
      await tester.pumpAndSettle();

      expect(find.text('Operit（2 个文件夹）'), findsOneWidget);
      expect(find.text('shared'), findsOneWidget);
      expect(find.text('docs'), findsOneWidget);
      expect(find.text('共享'), findsOneWidget);
      expect(find.text('本机'), findsOneWidget);

      final removeButtons = find.byTooltip('卸载文件夹');
      expect(removeButtons, findsNWidgets(2));
      await tester.tap(removeButtons.last);
      await tester.pumpAndSettle();

      expect(unmounted, <String>['docs']);
      expect(find.text('Operit（1 个文件夹）'), findsOneWidget);
      expect(find.text('docs'), findsNothing);
      expect(find.byTooltip('至少保留一个挂载目录'), findsOneWidget);
    },
  );
}

class _WorkspaceDialogBridge extends OperitRuntimeBridge {
  _WorkspaceDialogBridge({required this.onUnmount});

  final void Function(String folderName) onUnmount;

  @override
  Future<Uint8List> callBytes(CoreCallRequest request) async {
    if (request.methodName == 'unmountWorkspaceFolder') {
      final args = request.args as Map<Object?, Object?>;
      final folderName = args['folderName'] as String;
      onUnmount(folderName);
      final updated = const core_proxy.Workspace(
        id: 'ws-1',
        name: 'Operit',
        folders: <core_proxy.WorkspaceFolder>[
          core_proxy.WorkspaceFolder(
            name: 'shared',
            path: 'vfs://node-1/workspaces/shared',
          ),
        ],
        createdAt: 1,
        updatedAt: 2,
      );
      return encodeCoreLink(<Object?>[0, updated.toJson()]);
    }
    return encodeCoreLink(<Object?>[0, null]);
  }

  @override
  Future<CorePushSink> push(CorePushRequest request) =>
      throw UnimplementedError();

  @override
  Stream<CoreEvent> watchStream(CoreWatchRequest request) =>
      const Stream<CoreEvent>.empty();

  @override
  Future<CoreEvent> watchSnapshot(CoreWatchRequest request) =>
      throw UnimplementedError();
}
