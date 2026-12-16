// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:operit2/ui/common/icons/operit_icons.dart';
import 'package:operit_ui/operit_ui.dart' show OperitPalette;

import '../../../../core/bridge/ProxyCoreRuntimeBridge.dart';
import '../../../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../common/TerminalLabels.dart';
import '../../../common/components/M3LoadingIndicator.dart';
import '../../../theme/OperitGlassSurface.dart';
import '../components/SettingsControlStyles.dart';
import 'TerminalProfilesPage.dart';

class WorkspaceSettingsPanel extends StatefulWidget {
  const WorkspaceSettingsPanel({super.key, GeneratedCoreProxyClients? clients})
    : clients =
          clients ?? const GeneratedCoreProxyClients(ProxyCoreRuntimeBridge());

  final GeneratedCoreProxyClients clients;

  @override
  State<WorkspaceSettingsPanel> createState() => _WorkspaceSettingsPanelState();
}

class _WorkspaceSettingsPanelState extends State<WorkspaceSettingsPanel> {
  Future<_WorkspaceSettingsData>? _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_WorkspaceSettingsData> _load() async {
    final summary = await widget.clients.application
        .workspaceService()
        .workspaceManagementSummary();
    String? defaultTerminalLabel;
    try {
      final profiles = await widget.clients.servicesRuntimeTerminalService
          .terminalProfileSettings();
      for (final item in profiles.profiles) {
        if (item.id == profiles.defaultProfileId) {
          defaultTerminalLabel = item.name;
          if (mounted) {
            defaultTerminalLabel = TerminalLabels.profileName(
              AppLocalizations.of(context)!,
              item,
            );
          }
          break;
        }
      }
    } catch (_) {
      // Keep workspace overview resilient if terminal profiles fail to load.
    }

    return _WorkspaceSettingsData(
      chatHistoryCount: summary.chatHistoryCount,
      boundChatCount: summary.boundChatCount,
      workspaceRoot: summary.workspaceRoot,
      defaultTerminalName: defaultTerminalLabel,
      unboundWorkspaces: summary.unboundWorkspaces
          .map(
            (workspace) => _UnboundWorkspaceInfo(
              name: workspace.name,
              fullPath: workspace.fullPath,
            ),
          )
          .toList(growable: false),
    );
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  Future<void> _openTerminalProfiles() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => TerminalProfilesPage(clients: widget.clients),
      ),
    );
    if (mounted) {
      _reload();
    }
  }

  Future<void> _copyRootPath(String path) async {
    await Clipboard.setData(ClipboardData(text: path));
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('已复制工作区根目录路径')));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final palette = OperitPalette.of(context);
    return FutureBuilder<_WorkspaceSettingsData>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          Error.throwWithStackTrace(snapshot.error!, snapshot.stackTrace!);
        }
        final data = snapshot.data;
        if (data == null) {
          return const M3LoadingPane();
        }
        final terminalSubtitle = data.defaultTerminalName != null &&
                data.defaultTerminalName!.isNotEmpty
            ? '默认使用 ${data.defaultTerminalName}'
            : '管理设备终端配置与发行版';
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
          children: <Widget>[
            _WorkspaceOverviewCard(
              boundChatCount: data.boundChatCount,
              chatHistoryCount: data.chatHistoryCount,
              unboundCount: data.unboundWorkspaces.length,
            ),
            const SizedBox(height: 18),
            const _WorkspaceSectionHeader(label: '环境与会话'),
            _WorkspaceCard(
              children: <Widget>[
                _WorkspaceActionRow(
                  icon: OperitIcons.terminal_rounded,
                  title: l10n.terminalProfilesTitle,
                  subtitle: terminalSubtitle,
                  trailing: Icon(
                    OperitIcons.chevron_right_rounded,
                    size: 16,
                    color: palette.ink3,
                  ),
                  onTap: _openTerminalProfiles,
                ),
                _WorkspaceActionRow(
                  icon: OperitIcons.language_rounded,
                  title: '浏览器与网页自动化',
                  subtitle: '随对话按需隔离运行，支持 WebVisit',
                  showTopDivider: true,
                  trailing: Text(
                    '就绪',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: palette.ok,
                    ),
                  ),
                ),
                _WorkspaceRootRow(
                  label: l10n.settingsWorkspaceInternalRoot,
                  path: data.workspaceRoot,
                  onCopy: () => _copyRootPath(data.workspaceRoot),
                ),
              ],
            ),
            const SizedBox(height: 18),
            _WorkspaceSectionHeader(
              label: '${l10n.settingsWorkspaceUnboundTitle} · ${data.unboundWorkspaces.length}',
              trailingLabel: l10n.settingsWorkspaceUnboundSubtitle,
            ),
            if (data.unboundWorkspaces.isEmpty)
              _WorkspaceCard(
                children: <Widget>[
                  _WorkspaceActionRow(
                    icon: OperitIcons.check_circle_outline_rounded,
                    iconColor: palette.ok,
                    title: l10n.settingsWorkspaceNoUnbound,
                    subtitle: '所有工作区目录均与对话保持绑定',
                  ),
                ],
              )
            else
              _WorkspaceCard(
                children: <Widget>[
                  for (var i = 0; i < data.unboundWorkspaces.length; i++)
                    _UnboundWorkspaceRow(
                      workspaceInfo: data.unboundWorkspaces[i],
                      showTopDivider: i > 0,
                    ),
                ],
              ),
          ],
        );
      },
    );
  }
}

class _WorkspaceSettingsData {
  const _WorkspaceSettingsData({
    required this.chatHistoryCount,
    required this.boundChatCount,
    required this.workspaceRoot,
    required this.unboundWorkspaces,
    this.defaultTerminalName,
  });

  final int chatHistoryCount;
  final int boundChatCount;
  final String workspaceRoot;
  final List<_UnboundWorkspaceInfo> unboundWorkspaces;
  final String? defaultTerminalName;
}

class _UnboundWorkspaceInfo {
  const _UnboundWorkspaceInfo({required this.name, required this.fullPath});

  final String name;
  final String fullPath;
}

class _WorkspaceOverviewCard extends StatelessWidget {
  const _WorkspaceOverviewCard({
    required this.boundChatCount,
    required this.chatHistoryCount,
    required this.unboundCount,
  });

  final int boundChatCount;
  final int chatHistoryCount;
  final int unboundCount;

  @override
  Widget build(BuildContext context) {
    return _WorkspaceCard(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          child: Row(
            children: <Widget>[
              Expanded(
                child: _OverviewMetric(
                  value: '$boundChatCount',
                  label: '已绑定聊天',
                ),
              ),
              _VerticalDivider(),
              Expanded(
                child: _OverviewMetric(
                  value: '$chatHistoryCount',
                  label: '全部对话',
                ),
              ),
              _VerticalDivider(),
              Expanded(
                child: _OverviewMetric(
                  value: '$unboundCount',
                  label: '未使用目录',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _VerticalDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 30,
      color: OperitPalette.of(context).lineSoft,
    );
  }
}

class _OverviewMetric extends StatelessWidget {
  const _OverviewMetric({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          value,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: palette.ink,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(fontSize: 11.5, color: palette.ink3),
        ),
      ],
    );
  }
}

class _WorkspaceSectionHeader extends StatelessWidget {
  const _WorkspaceSectionHeader({required this.label, this.trailingLabel});

  final String label;
  final String? trailingLabel;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 0, 6, 7),
      child: Row(
        children: <Widget>[
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: palette.ink3,
            ),
          ),
          if (trailingLabel != null) ...[
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                trailingLabel!,
                textAlign: TextAlign.end,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: palette.ink3),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _WorkspaceCard extends StatelessWidget {
  const _WorkspaceCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return OperitGlassSurface(
      color: palette.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: palette.line),
      layer: OperitGlassSurfaceLayer.card,
      clip: true,
      material: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

class _WorkspaceActionRow extends StatelessWidget {
  const _WorkspaceActionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.iconColor,
    this.trailing,
    this.onTap,
    this.showTopDivider = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color? iconColor;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool showTopDivider;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Container(
      decoration: showTopDivider
          ? BoxDecoration(
              border: Border(top: BorderSide(color: palette.lineSoft)),
            )
          : null,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
            child: Row(
              children: <Widget>[
                Icon(icon, size: 18, color: iconColor ?? palette.ink3),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: palette.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: palette.ink3,
                        ),
                      ),
                    ],
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: 10),
                  trailing!,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WorkspaceRootRow extends StatelessWidget {
  const _WorkspaceRootRow({
    required this.label,
    required this.path,
    required this.onCopy,
  });

  final String label;
  final String path;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: palette.lineSoft)),
      ),
      padding: const EdgeInsets.fromLTRB(15, 13, 8, 13),
      child: Row(
        children: <Widget>[
          Icon(OperitIcons.folder_outlined, size: 18, color: palette.ink3),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: palette.ink,
                  ),
                ),
                const SizedBox(height: 3),
                SelectableText(
                  path,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.4,
                    fontFamily: 'monospace',
                    color: palette.ink2,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: '复制路径',
            onPressed: onCopy,
            icon: Icon(
              OperitIcons.content_copy_rounded,
              size: 16,
              color: palette.ink3,
            ),
          ),
        ],
      ),
    );
  }
}

class _UnboundWorkspaceRow extends StatelessWidget {
  const _UnboundWorkspaceRow({
    required this.workspaceInfo,
    required this.showTopDivider,
  });

  final _UnboundWorkspaceInfo workspaceInfo;
  final bool showTopDivider;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Container(
      decoration: showTopDivider
          ? BoxDecoration(
              border: Border(top: BorderSide(color: palette.lineSoft)),
            )
          : null,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
      child: Row(
        children: <Widget>[
          Icon(OperitIcons.folder_outlined, size: 18, color: palette.ink3),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  workspaceInfo.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: palette.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  workspaceInfo.fullPath,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontFamily: 'monospace',
                    color: palette.ink3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            '未绑定',
            style: TextStyle(fontSize: 12, color: palette.ink3),
          ),
        ],
      ),
    );
  }
}

class WorkspaceSectionCard extends StatelessWidget {
  const WorkspaceSectionCard({
    super.key,
    required this.title,
    this.icon,
    required this.children,
  });

  final String title;
  final IconData? icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(16);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: OperitGlassSurface(
        color: OperitPalette.of(context).surface,
        borderRadius: radius,
        border: Border.all(color: OperitPalette.of(context).line),
        material: true,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 20, color: colorScheme.onSurface),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Text(
                      title,
                      style: SettingsControlStyles.sectionTitleTextStyle(
                        context,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}
