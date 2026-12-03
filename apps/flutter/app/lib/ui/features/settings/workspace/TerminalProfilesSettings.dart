// ignore_for_file: file_names

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../../../core/proxy/generated/CoreProxyModels.g.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../common/TerminalLabels.dart';
import '../../../common/components/M3LoadingIndicator.dart';
import '../../../common/components/OperitDialog.dart';
import '../../../components/forms/OperitFieldRow.dart';
import '../../../theme/OperitInputDecoration.dart';
import '../../../theme/OperitPageSurface.dart';

import 'package:operit_ui/operit_ui.dart';
import 'WorkspaceSettingsPanel.dart';

/// Edits device-owned profiles using fields registered by the active Core host.
class TerminalProfilesSettings extends StatefulWidget {
  /// Creates a terminal settings section backed by the selected Core connection.
  const TerminalProfilesSettings({super.key, required this.clients});

  final GeneratedCoreProxyClients clients;

  /// Creates the profile editor state.
  @override
  State<TerminalProfilesSettings> createState() =>
      _TerminalProfilesSettingsState();
}

class _TerminalProfilesSettingsState extends State<TerminalProfilesSettings> {
  TerminalProfileSettings? _settings;
  List<TerminalProfileSupport> _support = [];
  List<TerminalDistribution> _distributions = [];
  List<RuntimeTerminalInstall> _installs = [];
  Timer? _pollTimer;
  bool _polling = false;
  Object? _error;
  bool _saving = false;

  /// Loads the saved profiles and host-registered editing capabilities together.
  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  /// Replaces the visible snapshot only after both Core reads complete.
  Future<void> _load() async {
    try {
      final api = widget.clients.servicesRuntimeTerminalService;
      final (settings, support, distributions, installs) = await (
        api.terminalProfileSettings(),
        api.terminalProfileSupport(),
        api.terminalDistributions(),
        api.terminalDistributionInstalls(),
      ).wait;
      if (!mounted) return;
      setState(() {
        _settings = settings;
        _support = support;
        _distributions = distributions;
        _installs = installs;
        _error = null;
      });
      _schedulePoll();
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  /// Stops UI observation while Core-owned installation workers retain their lifetime.
  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  /// Recognizes terminal job states from the shared installation protocol.
  bool _finished(RuntimeTerminalInstall job) =>
      const {'completed', 'failed', 'cancelled'}.contains(job.state);

  /// Polls only while a Core-owned job is active, including jobs started before reconnecting.
  void _schedulePoll() {
    _pollTimer?.cancel();
    if (_installs.any((job) => !_finished(job))) {
      _pollTimer = Timer.periodic(
        const Duration(seconds: 1),
        (_) => unawaited(_pollInstalls()),
      );
    }
  }

  /// Refreshes completed profiles without issuing overlapping polling requests.
  Future<void> _pollInstalls() async {
    if (_polling) return;
    _polling = true;
    try {
      final api = widget.clients.servicesRuntimeTerminalService;
      final installs = await api.terminalDistributionInstalls();
      final completed = installs.any(
        (job) =>
            job.state == 'completed' &&
            !_installs.any(
              (old) =>
                  old.installId == job.installId && old.state == 'completed',
            ),
      );
      final settings = completed ? await api.terminalProfileSettings() : null;
      if (!mounted) return;
      setState(() {
        _installs = installs;
        if (settings != null) _settings = settings;
        _error = null;
      });
      _schedulePoll();
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      _polling = false;
    }
  }

  /// Names a fresh instance so the same distribution can be installed more than once.
  Future<void> _download(TerminalDistribution distribution) async {
    final l10n = AppLocalizations.of(context)!;
    var instanceName = distribution.name;
    final name = await showOperitDialog<String>(
      context: context,
      builder: (context) => OperitDialogScaffold(
        title: l10n.terminalDistributionDownload,
        showCloseButton: true,
        actions: [
          OperitDialogButton(
            label: l10n.cancel,
            onTap: () => Navigator.pop(context),
          ),
          OperitDialogButton(
            label: l10n.terminalDistributionDownload,
            primary: true,
            onTap: () => Navigator.pop(context, instanceName.trim()),
          ),
        ],
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${distribution.name} · ${distribution.architecture}'),
            if (distribution.notice.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(distribution.notice),
            ],
            const SizedBox(height: 16),
            OperitFieldRow(
              label: l10n.terminalProfileName,
              child: TextFormField(
                initialValue: distribution.name,
                onChanged: (value) => instanceName = value,
                decoration: operitSettingsFieldDecoration(
                  hint: l10n.terminalProfileName,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (!mounted || name == null) return;
    try {
      final job = await widget.clients.servicesRuntimeTerminalService
          .startTerminalDistributionInstall(
            distributionId: distribution.id,
            name: name,
          );
      if (!mounted) return;
      setState(() => _installs = [..._installs, job]);
      _schedulePoll();
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  /// Requests cancellation and lets Core finish cleaning its private staging files.
  Future<void> _cancelInstall(RuntimeTerminalInstall job) async {
    try {
      await widget.clients.servicesRuntimeTerminalService
          .cancelTerminalDistributionInstall(installId: job.installId);
      await _pollInstalls();
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  /// Translates installation protocol phases into localized user-facing text.
  String _installState(AppLocalizations l10n, String state) => switch (state) {
    'queued' => l10n.terminalInstallQueued,
    'downloading' => l10n.terminalInstallDownloading,
    'verifying' => l10n.terminalInstallVerifying,
    'extracting' => l10n.terminalInstallExtracting,
    'completed' => l10n.terminalInstallCompleted,
    'cancelled' => l10n.terminalInstallCancelled,
    'failed' => l10n.terminalInstallFailed,
    _ => state,
  };

  /// Publishes a complete validated registry and retains the last saved UI state on failure.
  Future<void> _save(TerminalProfileSettings settings) async {
    setState(() => _saving = true);
    try {
      final saved = await widget.clients.servicesRuntimeTerminalService
          .saveTerminalProfileSettings(settings: settings);
      if (mounted) {
        setState(() {
          _settings = saved;
          _error = null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Opens the standalone profile editor page without changing the default implicitly.
  Future<void> _edit([TerminalProfile? existing]) async {
    final profile = await Navigator.of(context).push<TerminalProfile>(
      MaterialPageRoute<TerminalProfile>(
        fullscreenDialog: true,
        builder: (context) =>
            _TerminalProfileEditorPage(profile: existing, support: _support),
      ),
    );
    if (!mounted || profile == null) return;
    final settings = _settings!;
    final profiles = [...settings.profiles];
    final index = profiles.indexWhere((entry) => entry.id == profile.id);
    if (index == -1) {
      profiles.add(profile);
    } else {
      profiles[index] = profile;
    }
    await _save(
      TerminalProfileSettings(
        schemaVersion: settings.schemaVersion,
        revision: settings.revision,
        defaultProfileId: settings.defaultProfileId,
        profiles: profiles,
      ),
    );
  }

  /// Deletes a non-default profile after explaining that its running sessions stay open.
  Future<void> _delete(TerminalProfile profile) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showOperitDialog<bool>(
      context: context,
      builder: (context) => OperitConfirmDialog(
        title: l10n.terminalProfileDelete,
        message: l10n.terminalProfileDeleteDescription,
        confirmLabel: l10n.delete,
        cancelLabel: l10n.cancel,
        destructive: true,
        confirmValue: true,
        cancelValue: false,
      ),
    );
    if (!mounted || confirmed != true) return;
    final settings = _settings!;
    await _save(
      TerminalProfileSettings(
        schemaVersion: settings.schemaVersion,
        revision: settings.revision,
        defaultProfileId: settings.defaultProfileId,
        profiles: settings.profiles
            .where((entry) => entry.id != profile.id)
            .toList(),
      ),
    );
  }

  /// Shows saved profiles, download options, and running installs as one
  /// themed surface that matches the surrounding settings cards.
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final settings = _settings;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 卡片区块 1：终端配置
        WorkspaceSectionCard(
          title: l10n.terminalProfilesTitle,
          children: [
            Text(
              l10n.terminalProfilesDescription,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.7,
                color: OperitPalette.of(context).ink3,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              SelectableText('$_error', style: TextStyle(color: scheme.error)),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(onPressed: _load, child: Text(l10n.retry)),
              ),
            ],
            if (settings == null && _error == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 18),
                child: M3LoadingIndicator(),
              ),
            if (settings != null) ...[
              const SizedBox(height: 12),
              RadioGroup<String>(
                groupValue: settings.defaultProfileId,
                onChanged: (id) {
                  if (id != null && !_saving) {
                    unawaited(
                      _save(
                        TerminalProfileSettings(
                          schemaVersion: settings.schemaVersion,
                          revision: settings.revision,
                          defaultProfileId: id,
                          profiles: settings.profiles,
                        ),
                      ),
                    );
                  }
                },
                child: Column(
                  children: [
                    for (final profile in settings.profiles)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _TerminalProfileCard(
                          profile: profile,
                          selected: settings.defaultProfileId == profile.id,
                          saving: _saving,
                          onSelect: () => _save(
                            TerminalProfileSettings(
                              schemaVersion: settings.schemaVersion,
                              revision: settings.revision,
                              defaultProfileId: profile.id,
                              profiles: settings.profiles,
                            ),
                          ),
                          onEdit: () => _edit(profile),
                          onDelete: settings.defaultProfileId == profile.id
                              ? null
                              : () => _delete(profile),
                        ),
                      ),
                  ],
                ),
              ),
              if (_saving)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      minHeight: 2,
                      backgroundColor: OperitPalette.of(context).line,
                      color: OperitPalette.of(context).ink,
                    ),
                  ),
                ),
              _TerminalAddTile(
                enabled: !_saving && _support.isNotEmpty,
                label: l10n.terminalProfileAdd,
                onTap: _edit,
              ),
            ],
          ],
        ),

        // 卡片区块 2：下载 Linux 发行版
        if (_distributions.isNotEmpty || _installs.isNotEmpty)
          WorkspaceSectionCard(
            title: l10n.terminalDistributionsTitle,
            children: [
              Text(
                l10n.terminalDistributionsDescription,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.7,
                  color: OperitPalette.of(context).ink3,
                ),
              ),
              const SizedBox(height: 12),
              for (final distribution in _distributions)
                _TerminalDistributionTile(
                  distribution: distribution,
                  enabled: !_saving,
                  onDownload: () => _download(distribution),
                ),
              for (final job in _installs)
                _TerminalInstallTile(
                  job: job,
                  stateLabel: _installState(l10n, job.state),
                  finished: _finished(job),
                  onCancel: () => _cancelInstall(job),
                ),
            ],
          ),
      ],
    );
  }
}

/// Rounded tile that opens the standalone profile editor page.
class _TerminalAddTile extends StatelessWidget {
  const _TerminalAddTile({
    required this.enabled,
    required this.label,
    required this.onTap,
  });

  final bool enabled;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          height: 44,
          child: Row(
            children: [
              Icon(
                OperitIcons.add_rounded,
                size: 16,
                color: enabled ? palette.ink2 : palette.ink3,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: enabled ? palette.ink : palette.ink3,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Download option for one Linux distribution.
class _TerminalDistributionTile extends StatelessWidget {
  const _TerminalDistributionTile({
    required this.distribution,
    required this.enabled,
    required this.onDownload,
  });

  final TerminalDistribution distribution;
  final bool enabled;
  final VoidCallback onDownload;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final size = (distribution.downloadBytes / 1048576).toStringAsFixed(1);
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: palette.line)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    distribution.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.35,
                      color: palette.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${distribution.architecture} · $size MB',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: palette.ink3),
                  ),
                  if (distribution.notice.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      distribution.notice,
                      style: TextStyle(
                        fontSize: 10.5,
                        height: 1.45,
                        color: palette.ink3,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: enabled ? onDownload : null,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  child: Text(
                    '下载',
                    style: TextStyle(
                      fontSize: 12,
                      color: enabled ? palette.ink : palette.ink3,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Progress row for one running or finished install job.
class _TerminalInstallTile extends StatelessWidget {
  const _TerminalInstallTile({
    required this.job,
    required this.stateLabel,
    required this.finished,
    required this.onCancel,
  });

  final RuntimeTerminalInstall job;
  final String stateLabel;
  final bool finished;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final progress = job.state == 'downloading' && job.totalBytes > 0
        ? (job.downloadedBytes / job.totalBytes).clamp(0.0, 1.0)
        : null;
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: palette.line)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    job.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.35,
                      color: palette.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    stateLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: palette.ink3),
                  ),
                  if (!finished) ...[
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 2,
                        backgroundColor: palette.line,
                        color: palette.ink,
                      ),
                    ),
                  ],
                  if (job.error != null) ...[
                    const SizedBox(height: 4),
                    SelectableText(
                      job.error!,
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.5,
                        color: palette.bad,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (!finished) ...[
              const SizedBox(width: 10),
              Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: onCancel,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    child: Text(
                      '取消',
                      style: TextStyle(fontSize: 12, color: palette.ink3),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One saved terminal profile as a selectable card with inline actions.
class _TerminalProfileCard extends StatelessWidget {
  const _TerminalProfileCard({
    required this.profile,
    required this.selected,
    required this.saving,
    required this.onSelect,
    required this.onEdit,
    required this.onDelete,
  });

  final TerminalProfile profile;
  final bool selected;
  final bool saving;
  final VoidCallback onSelect;
  final VoidCallback onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final palette = OperitPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: palette.line)),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: saving || selected ? null : onSelect,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              TerminalLabels.profileName(l10n, profile),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.35,
                                fontWeight: selected
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                                color: palette.ink,
                              ),
                            ),
                          ),
                          if (selected) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: palette.surfaceAlt,
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                '默认',
                                style: TextStyle(
                                  fontSize: 10,
                                  height: 1.2,
                                  color: palette.ink3,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        TerminalLabels.implementation(
                          l10n,
                          profile.terminal,
                          profile.terminalType,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: palette.ink3),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    onTap: saving ? null : onEdit,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      child: Text(
                        l10n.edit,
                        style: TextStyle(fontSize: 12, color: palette.ink2),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l10n.delete,
                  visualDensity: VisualDensity.compact,
                  onPressed: saving || onDelete == null ? null : onDelete,
                  icon: Icon(
                    OperitIcons.delete_outline_rounded,
                    size: 16,
                    color: onDelete == null
                        ? palette.ink3.withValues(alpha: 0.5)
                        : palette.ink3,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Edits a host-declared implementation on its own themed page.
class _TerminalProfileEditorPage extends StatefulWidget {
  /// Creates an editor page for a new profile or an existing saved profile.
  const _TerminalProfileEditorPage({this.profile, required this.support});
  final TerminalProfile? profile;
  final List<TerminalProfileSupport> support;

  /// Creates the form state.
  @override
  State<_TerminalProfileEditorPage> createState() =>
      _TerminalProfileEditorPageState();
}

class _TerminalProfileEditorPageState
    extends State<_TerminalProfileEditorPage> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  String? _initialDisplayName;
  final Map<String, TextEditingController> _options = {};
  late TerminalProfileSupport _implementation;

  /// Initializes the saved implementation and its registered fields.
  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.profile?.name ?? '');
    _implementation = widget.profile == null
        ? widget.support.first
        : widget.support.firstWhere(
            (entry) =>
                entry.terminal == widget.profile!.terminal &&
                entry.terminalType == widget.profile!.terminalType,
          );
    for (final field
        in widget.support.expand((entry) => entry.fields).toSet()) {
      _options[field] = TextEditingController(
        text: widget.profile?.options[field] ?? '',
      );
    }
  }

  /// Shows the translated default while retaining its stored name on an unchanged save.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialDisplayName != null) return;
    final profile = widget.profile;
    _initialDisplayName = profile == null
        ? ''
        : TerminalLabels.profileName(AppLocalizations.of(context)!, profile);
    _name.text = _initialDisplayName!;
  }

  /// Releases all text controllers when the dialog closes.
  @override
  void dispose() {
    _name.dispose();
    for (final controller in _options.values) {
      controller.dispose();
    }
    super.dispose();
  }

  /// Validates structured arguments before returning the edited profile.
  void _submit() {
    if (!_form.currentState!.validate()) return;
    Navigator.pop(
      context,
      TerminalProfile(
        id:
            widget.profile?.id ??
            'user_${DateTime.now().microsecondsSinceEpoch}',
        name: widget.profile != null && _name.text == _initialDisplayName
            ? widget.profile!.name
            : _name.text.trim(),
        nameKey: _name.text == _initialDisplayName
            ? widget.profile?.nameKey
            : null,
        terminal: _implementation.terminal,
        terminalType: _implementation.terminalType,
        options: {
          for (final field in _implementation.fields)
            if (_options[field]!.text.trim().isNotEmpty)
              field: _options[field]!.text.trim(),
        },
      ),
    );
  }

  /// Labels the protocol field registered by the host.
  String _label(AppLocalizations l10n, String field) => switch (field) {
    'rootfs' => l10n.terminalProfileRootfs,
    'executable' => l10n.terminalProfileExecutable,
    'arguments' => l10n.terminalProfileArguments,
    'wslDistribution' => l10n.terminalProfileWslDistribution,
    _ => field,
  };

  /// Validates the JSON argument array without interpreting shell text.
  String? _validateOption(String field, String? text) {
    if (field != 'arguments' || text == null || text.trim().isEmpty) {
      return null;
    }
    try {
      final value = jsonDecode(text);
      if (value is List &&
          value.every(
            (entry) => entry is String && !entry.contains('\u0000'),
          )) {
        return null;
      }
    } on FormatException {
      /* Report malformed structured arguments below. */
    }
    return AppLocalizations.of(context)!.terminalProfileArgumentsError;
  }

  /// Builds a themed editor page from the host's supported configuration fields.
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isEditing = widget.profile != null;
    return OperitPageSurface.backdrop(
      context,
      Scaffold(
        // The editor is a pushed route: it fills from the shared page surface
        // rule, so an enabled wallpaper keeps running and a solid theme keeps
        // its own fill without either one showing the previous page through.
        backgroundColor: OperitPageSurface.fill(context),
        appBar: AppBar(
          leadingWidth: 44,
          titleSpacing: 0,
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 0,
          leading: IconButton(
            tooltip: '返回',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(OperitIcons.chevron_left_rounded),
          ),
          title: Text(
            isEditing ? l10n.terminalProfileEdit : l10n.terminalProfileAdd,
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: TextButton(onPressed: _submit, child: Text(l10n.save)),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
            children: [
              Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    OperitFieldRow(
                      label: l10n.terminalProfileName,
                      child: TextFormField(
                        controller: _name,
                        textInputAction: TextInputAction.next,
                        decoration: operitSettingsFieldDecoration(
                          hint: l10n.terminalProfileName,
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? l10n.terminalProfileNameRequired
                            : null,
                      ),
                    ),
                    const SizedBox(height: 20),
                    _TerminalImplementationSelector(
                      label: l10n.terminalProfileImplementation,
                      options: widget.support,
                      selected: _implementation,
                      onSelected: (entry) =>
                          setState(() => _implementation = entry),
                    ),
                    if (_implementation.fields.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: Text(
                          l10n.terminalProfileNoOptions,
                          style: TextStyle(
                            fontSize: 11.5,
                            height: 1.6,
                            color: OperitPalette.of(context).ink3,
                          ),
                        ),
                      ),
                    for (final field in _implementation.fields)
                      Padding(
                        padding: const EdgeInsets.only(top: 18),
                        child: OperitFieldRow(
                          label: _label(l10n, field),
                          multiLine: field == 'arguments',
                          helperText: switch (field) {
                            'rootfs' => l10n.terminalProfileRootfsHelp,
                            'arguments' => l10n.terminalProfileArgumentsHelp,
                            'wslDistribution' => l10n.terminalProfileWslHelp,
                            _ => null,
                          },
                          child: TextFormField(
                            controller: _options[field],
                            minLines: 1,
                            maxLines: field == 'arguments' ? 4 : 2,
                            decoration: operitSettingsFieldDecoration(
                              hint: _label(l10n, field),
                            ),
                            validator: (value) => _validateOption(field, value),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Implementation choice drawn as themed glass tiles instead of a dropdown
/// menu, so the hierarchy (field → options → helper text) stays readable.
class _TerminalImplementationSelector extends StatelessWidget {
  const _TerminalImplementationSelector({
    required this.label,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final List<TerminalProfileSupport> options;
  final TerminalProfileSupport selected;
  final ValueChanged<TerminalProfileSupport> onSelected;

  /// Compares protocol identity rather than object identity from Core reads.
  bool _isSelected(TerminalProfileSupport entry) =>
      entry.terminal == selected.terminal &&
      entry.terminalType == selected.terminalType;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 4, bottom: 8),
          child: Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.2,
            ),
          ),
        ),
        for (final entry in options)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _TerminalImplementationTile(
              label: TerminalLabels.implementation(
                l10n,
                entry.terminal,
                entry.terminalType,
              ),
              selected: _isSelected(entry),
              onTap: () => onSelected(entry),
            ),
          ),
      ],
    );
  }
}

/// One selectable implementation row: icon, name, interpreter and a square
/// check that mirrors the selection state used across settings pages.
class _TerminalImplementationTile extends StatelessWidget {
  const _TerminalImplementationTile({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final parts = label.split(' / ');
    final name = parts.first;
    final interpreter = parts.length > 1 ? parts.sublist(1).join(' / ') : '';
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: palette.line)),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.35,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w400,
                          color: palette.ink,
                        ),
                      ),
                      if (interpreter.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            interpreter,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11, color: palette.ink3),
                          ),
                        ),
                    ],
                  ),
                ),
                if (selected) ...[
                  const SizedBox(width: 8),
                  Text(
                    '已选',
                    style: TextStyle(fontSize: 11, color: palette.ink3),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
