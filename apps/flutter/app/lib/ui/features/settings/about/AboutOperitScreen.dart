// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../common/components/OperitDialog.dart';
import '../../../common/OperitLogoMark.dart';
import '../../../../core/update/AppUpdateController.dart';
import '../../../../core/update/AppUpdateModels.dart';
import '../../update/AppUpdateBadge.dart';
import '../../update/AppUpdateDialog.dart';

import 'package:operit_ui/operit_ui.dart' show OperitPalette, OperitRadii;

final Uri _projectUri = Uri.parse('https://github.com/jossnLi/Operit2');
final Uri _documentationUri = Uri.parse(
  'https://github.com/jossnLi/Operit2#readme',
);
final Uri _contactUri = Uri.parse('mailto:aaswordsman@foxmail.com');

class AboutOperitScreen extends StatelessWidget {
  const AboutOperitScreen({super.key});

  /// Builds the Operit2 project information screen.
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 720,
                minHeight: constraints.maxHeight - 40,
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _AboutHeader(),
                  SizedBox(height: 4),
                  _AboutLabel('应用'),
                  _AboutGroup(children: <Widget>[_AboutUpdateRow()]),
                  SizedBox(height: 6),
                  _AboutLabel('项目'),
                  _AboutGroup(
                    children: <Widget>[
                      _AboutRow(
                        title: '项目源码',
                        subtitle: 'github.com/jossnLi/Operit2',
                        onTap: _openProject,
                      ),
                      _AboutRow(
                        title: '使用文档',
                        subtitle: 'README 与命令行说明',
                        onTap: _openDocumentation,
                      ),
                      _AboutRow(
                        title: '开源许可证',
                        value: 'AGPL-3.0',
                        onTap: _openLicenses,
                      ),
                    ],
                  ),
                  SizedBox(height: 6),
                  _AboutLabel('联系'),
                  _AboutGroup(
                    children: <Widget>[
                      _AboutRow(
                        title: '开发者 AAswordman',
                        subtitle: 'aaswordsman@foxmail.com',
                        onTap: _openContact,
                      ),
                    ],
                  ),
                  SizedBox(height: 18),
                  _UnofficialBuildNotice(),
                  SizedBox(height: 20),
                  _CopyrightNotice(),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// One quiet group heading: 10/600, letter-spaced, held outside its card.
class _AboutLabel extends StatelessWidget {
  const _AboutLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 7),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          height: 1.2,
          fontWeight: FontWeight.w600,
          letterSpacing: 1,
          color: palette.ink3,
        ),
      ),
    );
  }
}

/// Groups rows on one plain surface; the hairline between rows does the
/// separating, so the card itself carries no outline.
class _AboutGroup extends StatelessWidget {
  const _AboutGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final rows = <Widget>[];
    for (var index = 0; index < children.length; index++) {
      if (index > 0) {
        rows.add(Divider(height: 1, thickness: 1, color: palette.lineSoft));
      }
      rows.add(children[index]);
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: OperitRadii.surfaceBorder,
      ),
      child: ClipRRect(
        borderRadius: OperitRadii.surfaceBorder,
        // Rows paint ink ripples, so the plain group still owes them a sheet.
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: rows,
          ),
        ),
      ),
    );
  }
}

/// One 46-high row: title, optional subtitle and optional trailing value.
///
/// No trailing icon is drawn on purpose; the destination is spelled out by the
/// subtitle, and the whole row is the target.
class _AboutRow extends StatelessWidget {
  const _AboutRow({
    required this.title,
    required this.onTap,
    this.subtitle,
    this.value,
  });

  final String title;
  final String? subtitle;
  final String? value;
  final void Function(BuildContext context) onTap;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final subtitleText = subtitle;
    final valueText = value;
    return InkWell(
      onTap: () => onTap(context),
      splashFactory: NoSplash.splashFactory,
      overlayColor: WidgetStatePropertyAll<Color>(
        palette.ink.withValues(alpha: 0.04),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.2,
                      color: palette.ink,
                    ),
                  ),
                  if (subtitleText != null) ...<Widget>[
                    const SizedBox(height: 3),
                    Text(
                      subtitleText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.2,
                        color: palette.ink3,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (valueText != null) ...<Widget>[
              const SizedBox(width: 12),
              Text(
                valueText,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.2,
                  color: palette.ink3,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AboutHeader extends StatefulWidget {
  /// Creates the application identity header.
  const _AboutHeader();

  /// Creates the state that reads installed application metadata.
  @override
  State<_AboutHeader> createState() => _AboutHeaderState();
}

class _AboutHeaderState extends State<_AboutHeader> {
  late final Future<String> _appVersion;

  /// Starts one metadata read for this header instance.
  @override
  void initState() {
    super.initState();
    _appVersion = _readAppVersion();
  }

  /// Reads the version and build number from the installed application package.
  Future<String> _readAppVersion() async {
    final packageInfo = await PackageInfo.fromPlatform();
    if (packageInfo.version.trim().isEmpty ||
        packageInfo.buildNumber.trim().isEmpty) {
      throw StateError('Application package version or build number is empty.');
    }
    return '${packageInfo.version}+${packageInfo.buildNumber}';
  }

  /// Builds the application identity header without a coloured plate behind it.
  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Column(
      children: <Widget>[
        const SizedBox(height: 10),
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: palette.surfaceAlt,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: palette.lineSoft, width: 1),
          ),
          alignment: Alignment.center,
          child: OperitLogoMark(size: 26, color: palette.ink),
        ),
        const SizedBox(height: 13),
        Text(
          'Operit2',
          style: TextStyle(
            fontSize: 19,
            height: 1.2,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.1,
            color: palette.ink,
          ),
        ),
        const SizedBox(height: 5),
        FutureBuilder<String>(
          future: _appVersion,
          builder: (context, snapshot) {
            final style = TextStyle(
              fontSize: 12,
              height: 1.2,
              color: palette.ink3,
            );
            if (snapshot.hasError) {
              return Text(
                '版本信息读取失败',
                style: style.copyWith(color: palette.bad),
                textAlign: TextAlign.center,
              );
            }
            if (snapshot.connectionState != ConnectionState.done) {
              return Text('正在读取版本信息…', style: style);
            }
            return Text('版本 ${snapshot.requireData}', style: style);
          },
        ),
      ],
    );
  }
}

/// Presents update discovery and progress as an ordinary settings row.
class _AboutUpdateRow extends StatelessWidget {
  /// Creates the About-page update entry.
  const _AboutUpdateRow();

  /// Checks explicitly when needed and opens the shared update flow.
  Future<void> _openUpdates(
    BuildContext context,
    AppUpdateController controller,
  ) async {
    if (!controller.visible) await controller.check(force: true);
    if (!context.mounted) return;
    if (controller.visible) {
      await showAppUpdateDialog(context, controller: controller);
    } else if (controller.error == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('当前已是最新版本')));
    }
  }

  /// Shows the update state where a trailing value would normally sit.
  @override
  Widget build(BuildContext context) {
    final controller =
        AppUpdateScope.maybeOf(context) ?? AppUpdateController.instance;
    final palette = OperitPalette.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final checking = controller.phase == AppUpdatePhase.checking;
        final status = checking
            ? '正在检查…'
            : controller.visible
            ? controller.busy
                  ? '更新至 ${controller.release!.version}'
                  : '发现 ${controller.release!.version}'
            : controller.error != null
            ? '检查失败，重试'
            : '已是最新';
        return InkWell(
          onTap: checking ? null : () => _openUpdates(context, controller),
          splashFactory: NoSplash.splashFactory,
          overlayColor: WidgetStatePropertyAll<Color>(
            palette.ink.withValues(alpha: 0.04),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    '检查更新',
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.2,
                      color: palette.ink,
                    ),
                  ),
                ),
                if (checking) ...<Widget>[
                  SizedBox.square(
                    dimension: 12,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.6,
                      color: palette.ink3,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Text(
                  status,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.2,
                    color: controller.error != null && !checking
                        ? palette.bad
                        : palette.ink3,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _UnofficialBuildNotice extends StatelessWidget {
  const _UnofficialBuildNotice();

  /// Builds the unofficial-build notice shown on the about screen.
  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 11, 14, 12),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        '非官方构建 · 由个人维护，不代表官方项目及其维护者。',
        style: TextStyle(fontSize: 11.5, height: 1.55, color: palette.ink2),
      ),
    );
  }
}

class _CopyrightNotice extends StatelessWidget {
  const _CopyrightNotice();

  /// Builds the project copyright notice.
  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Text(
      '© 2025 - 2026 Operit. 保留所有权利。',
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 11, height: 1.3, color: palette.ink3),
    );
  }
}

Future<void> _openProject(BuildContext context) {
  return _launchExternalUri(context, _projectUri);
}

Future<void> _openDocumentation(BuildContext context) {
  return _launchExternalUri(context, _documentationUri);
}

Future<void> _openContact(BuildContext context) {
  return _launchExternalUri(context, _contactUri);
}

Future<void> _openLicenses(BuildContext context) {
  return _showOpenSourceLicenses(context);
}

class _OpenSourceComponent {
  const _OpenSourceComponent({
    required this.name,
    required this.license,
    required this.description,
  });

  final String name;
  final String license;
  final String description;
}

const List<_OpenSourceComponent> _openSourceComponents = <_OpenSourceComponent>[
  _OpenSourceComponent(
    name: 'Operit2',
    license: 'AGPL-3.0',
    description: 'AI workspace application and runtime.',
  ),
  _OpenSourceComponent(
    name: 'Flutter',
    license: 'BSD-3-Clause',
    description: 'Cross-platform application framework.',
  ),
  _OpenSourceComponent(
    name: 'xterm',
    license: 'MIT',
    description: 'Embedded terminal widget.',
  ),
  _OpenSourceComponent(
    name: 'flutter_math_fork',
    license: 'Apache-2.0',
    description: 'LaTeX and mathematical expression rendering.',
  ),
  _OpenSourceComponent(
    name: 'liquid_glass_widgets',
    license: 'MIT',
    description: 'Glass surface widgets used by the app theme.',
  ),
  _OpenSourceComponent(
    name: 'webview_all',
    license: 'MIT',
    description: 'Cross-platform WebView integration.',
  ),
];

/// Opens an external URI using the platform handler.
///
/// When no activity can handle the URI (for example no browser or mail app),
/// copies the address to the clipboard and notifies the user instead of
/// surfacing an unhandled platform exception.
Future<void> _launchExternalUri(BuildContext context, Uri uri) async {
  try {
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched) {
      throw StateError('Unable to open $uri');
    }
  } catch (_) {
    await Clipboard.setData(ClipboardData(text: uri.toString()));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('没有应用能打开此链接，已复制到剪贴板：${uri.toString()}')),
      );
    }
  }
}

/// Opens the bundled component license list as quiet rows.
Future<void> _showOpenSourceLicenses(BuildContext context) {
  return showOperitDialog<void>(
    context: context,
    builder: (dialogContext) {
      final palette = OperitPalette.of(dialogContext);
      return OperitDialogScaffold(
        title: '开源许可证',
        maxWidth: 560,
        showCloseButton: true,
        actions: <Widget>[
          OperitDialogButton(
            label: '关闭',
            primary: true,
            onTap: () => Navigator.of(dialogContext).pop(),
          ),
        ],
        child: SizedBox(
          width: 520,
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: _openSourceComponents.length,
            separatorBuilder: (_, _) =>
                Divider(height: 1, thickness: 1, color: palette.lineSoft),
            itemBuilder: (context, index) {
              final component = _openSourceComponents[index];
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            component.name,
                            style: TextStyle(
                              fontSize: 13.5,
                              height: 1.2,
                              color: palette.ink,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            component.description,
                            style: TextStyle(
                              fontSize: 11.5,
                              height: 1.3,
                              color: palette.ink3,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      component.license,
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.2,
                        color: palette.ink3,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );
    },
  );
}
