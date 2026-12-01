// ignore_for_file: file_names

import 'package:flutter/material.dart';

import '../../../../core/bridge/ProxyCoreRuntimeBridge.dart';
import '../../../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../common/components/M3LoadingIndicator.dart';
import '../../../common/components/OperitDialog.dart';
import '../../../theme/OperitGlassSurface.dart';
import '../../../theme/OperitSurfaceScrim.dart';
import '../components/SettingsControlStyles.dart';
import 'TerminalProfilesPage.dart';

import 'package:operit2/ui/common/icons/operit_icons.dart';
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
  final Set<String> _selectedWorkspaceNames = <String>{};
  bool _deleteInProgress = false;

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

  Future<void> _confirmDeleteSelected() async {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final count = _selectedWorkspaceNames.length;
    final confirmed = await showOperitDialog<bool>(
      context: context,
      builder: (dialogContext) => OperitDialogScaffold(
        title: l10n.settingsWorkspaceConfirmDeleteTitle,
        maxWidth: 420,
        actions: <Widget>[
          TextButton(
            onPressed: _deleteInProgress
                ? null
                : () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: _deleteInProgress
                ? null
                : () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: scheme.error),
            child: Text(l10n.delete),
          ),
        ],
        child: Text(
          l10n.settingsWorkspaceDeleteConfirmation(count),
          style: TextStyle(
            fontSize: 12.5,
            height: 1.6,
            color: scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
    if (confirmed != true) {
      return;
    }
    await _deleteSelectedWorkspaces();
  }

  Future<void> _deleteSelectedWorkspaces() async {
    final l10n = AppLocalizations.of(context)!;
    final targets = Set<String>.from(_selectedWorkspaceNames);
    setState(() => _deleteInProgress = true);
    try {
      await widget.clients.application
          .workspaceService()
          .deleteUnboundWorkspaces(workspaceNames: targets.toList());
      if (!mounted) {
        return;
      }
      setState(() {
        _selectedWorkspaceNames.clear();
        _future = _load();
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.settingsWorkspaceDeleteFailed('$error'))),
      );
    } finally {
      if (mounted) {
        setState(() => _deleteInProgress = false);
      }
    }
  }

  void _selectAll(List<_UnboundWorkspaceInfo> workspaces) {
    setState(() {
      _selectedWorkspaceNames
        ..clear()
        ..addAll(workspaces.map((workspace) => workspace.name));
    });
  }

  void _clearSelected() {
    setState(() => _selectedWorkspaceNames.clear());
  }

  void _setWorkspaceSelected(String workspaceName, bool selected) {
    if (_deleteInProgress) {
      return;
    }
    setState(() {
      if (selected) {
        _selectedWorkspaceNames.add(workspaceName);
      } else {
        _selectedWorkspaceNames.remove(workspaceName);
      }
    });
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
        final selectedCount = _selectedWorkspaceNames.length;
        final allSelected =
            data.unboundWorkspaces.isNotEmpty &&
            selectedCount == data.unboundWorkspaces.length;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(
              child: ListView(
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
                  _SectionLabel(
                    text: l10n.settingsWorkspaceUnboundTitle,
                    action: data.unboundWorkspaces.isEmpty
                        ? null
                        : _SectionAction(
                            label: allSelected
                                ? l10n.settingsWorkspaceClearAll
                                : l10n.settingsWorkspaceSelectAllCurrentList,
                            onTap: allSelected
                                ? _clearSelected
                                : () => _selectAll(data.unboundWorkspaces),
                          ),
                  ),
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
                    _UnboundList(
                      workspaces: data.unboundWorkspaces,
                      selectedWorkspaceNames: _selectedWorkspaceNames,
                      deleteInProgress: _deleteInProgress,
                      onSelectionChange: _setWorkspaceSelected,
                    ),
                ],
              ),
            ),
            _DeleteBar(
              selectedCount: selectedCount,
              busy: _deleteInProgress,
              onPressed: selectedCount == 0 ? null : _confirmDeleteSelected,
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

class _SectionAction {
  const _SectionAction({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.text, this.action});

  final String text;
  final _SectionAction? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          if (action != null)
            GestureDetector(
              onTap: action!.onTap,
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
                child: Text(
                  action!.label,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
        ],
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
          bottom: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.55),
          ),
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
            bottom: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.55),
            ),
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
  const _UnboundList({
    required this.workspaces,
    required this.selectedWorkspaceNames,
    required this.deleteInProgress,
    required this.onSelectionChange,
  });

  final List<_UnboundWorkspaceInfo> workspaces;
  final Set<String> selectedWorkspaceNames;
  final bool deleteInProgress;
  final void Function(String workspaceName, bool selected) onSelectionChange;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final rows = Column(
      children: <Widget>[
        for (final workspace in workspaces)
          _UnboundWorkspaceRow(
            workspaceInfo: workspace,
            selected: selectedWorkspaceNames.contains(workspace.name),
            deleteInProgress: deleteInProgress,
            onSelectionChange: (selected) =>
                onSelectionChange(workspace.name, selected),
          ),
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
      border: Border.all(
        color: scheme.outlineVariant.withValues(alpha: 0.3),
        width: 0.8,
      ),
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
  const _UnboundWorkspaceRow({
    required this.workspaceInfo,
    required this.selected,
    required this.deleteInProgress,
    required this.onSelectionChange,
  });

  final _UnboundWorkspaceInfo workspaceInfo;
  final bool selected;
  final bool deleteInProgress;
  final ValueChanged<bool> onSelectionChange;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final overWallpaper = OperitSurfaceScrim.isActive(context);
    final markColor = overWallpaper ? scheme.primary : scheme.onSurface;
    final markInk = overWallpaper ? scheme.onPrimary : scheme.surface;
    return InkWell(
      onTap: deleteInProgress ? null : () => onSelectionChange(!selected),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.35),
            ),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(top: 1.5, right: 11),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? markColor : Colors.transparent,
                  border: Border.all(
                    color: selected
                        ? markColor
                        : scheme.onSurfaceVariant.withValues(alpha: 0.45),
                    width: 1.5,
                  ),
                ),
                child: selected
                    ? Icon(
                        OperitIcons.check_rounded,
                        size: 12,
                        color: markInk,
                      )
                    : null,
              ),
            ),
            Expanded(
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
            ),
          ],
        ),
      ),
    );
  }
}

/// Keeps the only destructive action under the thumb, disabled until a pick.
class _DeleteBar extends StatelessWidget {
  const _DeleteBar({
    required this.selectedCount,
    required this.busy,
    required this.onPressed,
  });

  final int selectedCount;
  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 18),
      child: OutlinedButton(
        onPressed: busy ? null : onPressed,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(44),
          shape: const StadiumBorder(),
          foregroundColor: scheme.error,
          backgroundColor: scheme.error.withValues(alpha: 0.05),
          side: BorderSide(color: scheme.error.withValues(alpha: 0.32)),
        ),
        child: busy
            ? SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: scheme.error,
                ),
              )
            : Text(
                l10n.settingsWorkspaceDeleteSelected(selectedCount),
                style: const TextStyle(fontSize: 13.5),
              ),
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
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.36),
        borderRadius: radius,
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.25),
          width: 0.8,
        ),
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
                    Icon(
                      icon,
                      size: 20,
                      color: colorScheme.onSurface,
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Text(
                      title,
                      style: SettingsControlStyles.sectionTitleTextStyle(context),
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
