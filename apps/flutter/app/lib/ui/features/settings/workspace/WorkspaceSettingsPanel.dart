// ignore_for_file: file_names

import 'package:flutter/material.dart';

import '../../../../core/bridge/ProxyCoreRuntimeBridge.dart';
import '../../../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../common/components/M3LoadingIndicator.dart';

import '../../../theme/OperitGlassSurface.dart';
import '../../../theme/OperitSurfaceScrim.dart';
import '../components/SettingsControlStyles.dart';
import 'TerminalProfilesPage.dart';

import 'package:operit2/ui/common/icons/operit_icons.dart';
import 'package:operit_ui/operit_ui.dart' show OperitPalette;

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

    return _WorkspaceSettingsData(
      chatHistoryCount: summary.chatHistoryCount,
      boundChatCount: summary.boundChatCount,
      workspaceRoot: summary.workspaceRoot,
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

  void _openTerminalProfiles() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => TerminalProfilesPage(clients: widget.clients),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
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
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
          children: <Widget>[
            _SummaryLine(
              boundChatCount: data.boundChatCount,
              chatHistoryCount: data.chatHistoryCount,
              unboundCount: data.unboundWorkspaces.length,
            ),
            _SectionLabel(text: l10n.settingsWorkspaceBoundOverview),
            _RootPathRow(
              label: l10n.settingsWorkspaceInternalRoot,
              path: data.workspaceRoot,
            ),
            _LinkRow(
              title: l10n.terminalProfilesTitle,
              onTap: _openTerminalProfiles,
            ),
            const SizedBox(height: 22),
            _SectionLabel(text: l10n.settingsWorkspaceUnboundTitle),
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                l10n.settingsWorkspaceUnboundSubtitle,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.55,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            if (data.unboundWorkspaces.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Text(
                  l10n.settingsWorkspaceNoUnbound,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else
              _UnboundList(workspaces: data.unboundWorkspaces),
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
  });

  final int chatHistoryCount;
  final int boundChatCount;
  final String workspaceRoot;
  final List<_UnboundWorkspaceInfo> unboundWorkspaces;
}

class _UnboundWorkspaceInfo {
  const _UnboundWorkspaceInfo({required this.name, required this.fullPath});

  final String name;
  final String fullPath;
}

/// States the three counts once instead of repeating them per card.
class _SummaryLine extends StatelessWidget {
  const _SummaryLine({
    required this.boundChatCount,
    required this.chatHistoryCount,
    required this.unboundCount,
  });

  final int boundChatCount;
  final int chatHistoryCount;
  final int unboundCount;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 6, 0, 18),
      child: Text(
        l10n.settingsWorkspaceSummaryLine(
          boundChatCount,
          chatHistoryCount,
          unboundCount,
        ),
        style: TextStyle(
          fontSize: 12,
          height: 1.4,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.3,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// Shows the sandbox root as a wrapped mono line instead of a bold key/value.
class _RootPathRow extends StatelessWidget {
  const _RootPathRow({required this.label, required this.path});

  final String label;
  final String path;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: OperitPalette.of(context).lineSoft),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 5),
          SelectableText(
            path,
            style: TextStyle(
              fontSize: 11,
              height: 1.5,
              fontFamily: 'monospace',
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// A single quiet row that opens a page of its own.
class _LinkRow extends StatelessWidget {
  const _LinkRow({required this.title, required this.onTap});

  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: OperitPalette.of(context).lineSoft),
          ),
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                title,
                style: TextStyle(fontSize: 13.5, color: scheme.onSurface),
              ),
            ),
            Icon(
              OperitIcons.chevron_right_rounded,
              size: 18,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
            ),
          ],
        ),
      ),
    );
  }
}

/// Keeps the unreferenced folders legible over wallpaper without stacking cards.
class _UnboundList extends StatelessWidget {
  const _UnboundList({required this.workspaces});

  final List<_UnboundWorkspaceInfo> workspaces;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final rows = Column(
      children: <Widget>[
        for (final workspace in workspaces)
          _UnboundWorkspaceRow(workspaceInfo: workspace),
      ],
    );
    final needsPanel =
        OperitSurfaceScrim.isActive(context) ||
        Theme.of(context).brightness == Brightness.dark;
    if (!needsPanel) {
      return rows;
    }
    return OperitGlassSurface(
      color: scheme.surface.withValues(alpha: 0.42),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: OperitPalette.of(context).line, width: 0.8),
      layer: OperitGlassSurfaceLayer.card,
      clip: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: rows,
      ),
    );
  }
}

class _UnboundWorkspaceRow extends StatelessWidget {
  const _UnboundWorkspaceRow({required this.workspaceInfo});

  final _UnboundWorkspaceInfo workspaceInfo;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: OperitPalette.of(context).lineSoft),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            workspaceInfo.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            workspaceInfo.fullPath,
            softWrap: true,
            style: TextStyle(
              fontSize: 10.5,
              height: 1.45,
              fontFamily: 'monospace',
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            l10n.settingsWorkspaceNotUsedByAnyChat,
            style: TextStyle(
              fontSize: 10,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.8),
            ),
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
