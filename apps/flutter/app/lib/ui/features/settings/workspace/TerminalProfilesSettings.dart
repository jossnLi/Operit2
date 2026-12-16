// ignore_for_file: file_names

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:operit_ui/operit_ui.dart';

import '../../../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../../../core/proxy/generated/CoreProxyModels.g.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../common/TerminalLabels.dart';
import '../../../common/components/M3LoadingIndicator.dart';
import '../../../common/components/OperitDialog.dart';
import '../../../components/forms/OperitFieldRow.dart';
import '../../../theme/OperitGlassSurface.dart';
import '../../../theme/OperitInputDecoration.dart';
import '../../../theme/OperitPageSurface.dart';

/// Edits device-owned profiles using fields registered by the active Core host.
class TerminalProfilesSettings extends StatefulWidget {
  /// Creates a terminal settings section backed by the selected Core connection.
  const TerminalProfilesSettings({super.key, required this.clients});

  final GeneratedCoreProxyClients clients;

  @override
  State<TerminalProfilesSettings> createState() =>
      TerminalProfilesSettingsState();
}

class TerminalProfilesSettingsState extends State<TerminalProfilesSettings> {
  TerminalProfileSettings? _settings;
  List<TerminalProfileSupport> _support = [];
  List<TerminalDistribution> _distributions = [];
  List<RuntimeTerminalInstall> _installs = [];
  Timer? _pollTimer;
  bool _polling = false;
  Object? _error;
  bool _saving = false;

  /// Opens the standalone profile creator when triggered from the page bar.
  void addProfile() {
    if (_saving || _support.isEmpty || _settings == null) {
      return;
    }
    unawaited(_edit());
  }

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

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

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  bool _finished(RuntimeTerminalInstall job) =>
      const {'completed', 'failed', 'cancelled'}.contains(job.state);

  void _schedulePoll() {
    _pollTimer?.cancel();
    if (_installs.any((job) => !_finished(job))) {
      _pollTimer = Timer.periodic(
        const Duration(seconds: 1),
        (_) => unawaited(_pollInstalls()),
      );
    }
  }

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

  Future<void> _cancelInstall(RuntimeTerminalInstall job) async {
    try {
      await widget.clients.servicesRuntimeTerminalService
          .cancelTerminalDistributionInstall(installId: job.installId);
      await _pollInstalls();
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final settings = _settings;
    final palette = OperitPalette.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _TerminalSectionHeader(label: '已配置终端 · 点击设为默认'),
        _TerminalCard(
          children: [
            if (_error != null)
              Padding(
                padding: const EdgeInsets.all(15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SelectableText(
                      '$_error',
                      style: TextStyle(color: scheme.error),
                    ),
                    const SizedBox(height: 6),
                    TextButton(onPressed: _load, child: Text(l10n.retry)),
                  ],
                ),
              ),
            if (settings == null && _error == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 22),
                child: M3LoadingIndicator(),
              ),
            if (settings != null) ...[
              for (var i = 0; i < settings.profiles.length; i++)
                _TerminalProfileRow(
                  profile: settings.profiles[i],
                  selected: settings.defaultProfileId == settings.profiles[i].id,
                  saving: _saving,
                  showTopDivider: i > 0,
                  onSelect: () => _save(
                    TerminalProfileSettings(
                      schemaVersion: settings.schemaVersion,
                      revision: settings.revision,
                      defaultProfileId: settings.profiles[i].id,
                      profiles: settings.profiles,
                    ),
                  ),
                  onEdit: () => _edit(settings.profiles[i]),
                  onDelete: settings.defaultProfileId == settings.profiles[i].id
                      ? null
                      : () => _delete(settings.profiles[i]),
                ),
              if (_saving)
                LinearProgressIndicator(
                  minHeight: 2,
                  backgroundColor: palette.lineSoft,
                  color: palette.ink,
                ),
            ],
          ],
        ),
        if (_distributions.isNotEmpty || _installs.isNotEmpty) ...[
          const SizedBox(height: 18),
          _TerminalSectionHeader(label: l10n.terminalDistributionsTitle),
          _TerminalCard(
            children: [
              for (var i = 0; i < _installs.length; i++)
                _TerminalInstallRow(
                  job: _installs[i],
                  stateLabel: _installState(l10n, _installs[i].state),
                  finished: _finished(_installs[i]),
                  showTopDivider: i > 0,
                  onCancel: () => _cancelInstall(_installs[i]),
                ),
              for (var i = 0; i < _distributions.length; i++)
                _TerminalDistributionRow(
                  distribution: _distributions[i],
                  enabled: !_saving,
                  showTopDivider: _installs.isNotEmpty || i > 0,
                  onDownload: () => _download(_distributions[i]),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _TerminalSectionHeader extends StatelessWidget {
  const _TerminalSectionHeader({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 0, 6, 7),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: palette.ink3,
        ),
      ),
    );
  }
}

class _TerminalCard extends StatelessWidget {
  const _TerminalCard({required this.children});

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

class _TerminalProfileRow extends StatelessWidget {
  const _TerminalProfileRow({
    required this.profile,
    required this.selected,
    required this.saving,
    required this.showTopDivider,
    required this.onSelect,
    required this.onEdit,
    required this.onDelete,
  });

  final TerminalProfile profile;
  final bool selected;
  final bool saving;
  final bool showTopDivider;
  final VoidCallback onSelect;
  final VoidCallback onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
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
          onTap: saving || selected ? null : onSelect,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(15, 12, 8, 12),
            child: Row(
              children: [
                if (selected)
                  Icon(
                    OperitIcons.check_circle_outline_rounded,
                    size: 18,
                    color: palette.ink,
                  )
                else
                  Container(
                    width: 17,
                    height: 17,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: palette.ink3.withValues(alpha: 0.45),
                        width: 1.5,
                      ),
                    ),
                  ),
                const SizedBox(width: 12),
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
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: palette.ink,
                              ),
                            ),
                          ),
                          if (selected) ...[
                            const SizedBox(width: 7),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: palette.surfaceAlt,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '默认',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: palette.ink2,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        TerminalLabels.implementation(
                          l10n,
                          profile.terminal,
                          profile.terminalType,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: palette.ink3),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: l10n.edit,
                  visualDensity: VisualDensity.compact,
                  onPressed: saving ? null : onEdit,
                  icon: Icon(
                    OperitIcons.edit_outlined,
                    size: 16,
                    color: palette.ink3,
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
                        ? palette.ink3.withValues(alpha: 0.35)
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

class _TerminalDistributionRow extends StatelessWidget {
  const _TerminalDistributionRow({
    required this.distribution,
    required this.enabled,
    required this.showTopDivider,
    required this.onDownload,
  });

  final TerminalDistribution distribution;
  final bool enabled;
  final bool showTopDivider;
  final VoidCallback onDownload;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final size = (distribution.downloadBytes / 1048576).toStringAsFixed(1);
    return Container(
      decoration: showTopDivider
          ? BoxDecoration(
              border: Border(top: BorderSide(color: palette.lineSoft)),
            )
          : null,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
      child: Row(
        children: [
          Icon(OperitIcons.memory_rounded, size: 18, color: palette.ink3),
          const SizedBox(width: 12),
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
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: palette.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  distribution.notice.isNotEmpty
                      ? '${distribution.architecture} · $size MB · ${distribution.notice}'
                      : '${distribution.architecture} · $size MB',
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
          const SizedBox(width: 10),
          Material(
            color: palette.surfaceAlt,
            borderRadius: BorderRadius.circular(999),
            child: InkWell(
              onTap: enabled ? onDownload : null,
              borderRadius: BorderRadius.circular(999),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      OperitIcons.download_outlined,
                      size: 14,
                      color: enabled ? palette.ink : palette.ink3,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '下载',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: enabled ? palette.ink : palette.ink3,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TerminalInstallRow extends StatelessWidget {
  const _TerminalInstallRow({
    required this.job,
    required this.stateLabel,
    required this.finished,
    required this.showTopDivider,
    required this.onCancel,
  });

  final RuntimeTerminalInstall job;
  final String stateLabel;
  final bool finished;
  final bool showTopDivider;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final progress = job.state == 'downloading' && job.totalBytes > 0
        ? (job.downloadedBytes / job.totalBytes).clamp(0.0, 1.0)
        : null;
    final pctText = progress != null
        ? ' · ${(progress * 100).round()}%'
        : '';
    return Container(
      decoration: showTopDivider
          ? BoxDecoration(
              border: Border(top: BorderSide(color: palette.lineSoft)),
            )
          : null,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              OperitIcons.memory_rounded,
              size: 18,
              color: palette.ink3,
            ),
          ),
          const SizedBox(width: 12),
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
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: palette.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$stateLabel$pctText',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: palette.ink3),
                ),
                if (!finished) ...[
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 2.5,
                      backgroundColor: palette.lineSoft,
                      color: palette.ink,
                    ),
                  ),
                ],
                if (job.error != null) ...[
                  const SizedBox(height: 4),
                  SelectableText(
                    job.error!,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.45,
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
              color: palette.surfaceAlt,
              borderRadius: BorderRadius.circular(999),
              child: InkWell(
                onTap: onCancel,
                borderRadius: BorderRadius.circular(999),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: Text(
                    '取消',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: palette.ink,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Edits a host-declared implementation on its own themed page.
class _TerminalProfileEditorPage extends StatefulWidget {
  const _TerminalProfileEditorPage({this.profile, required this.support});
  final TerminalProfile? profile;
  final List<TerminalProfileSupport> support;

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

  @override
  void dispose() {
    _name.dispose();
    for (final controller in _options.values) {
      controller.dispose();
    }
    super.dispose();
  }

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

  String _label(AppLocalizations l10n, String field) => switch (field) {
    'rootfs' => l10n.terminalProfileRootfs,
    'executable' => l10n.terminalProfileExecutable,
    'arguments' => l10n.terminalProfileArguments,
    'wslDistribution' => l10n.terminalProfileWslDistribution,
    _ => field,
  };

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

  Future<void> _pickImplementation() async {
    final chosen = await _ImplementationPickerSheet.show(
      context: context,
      options: widget.support,
      selected: _implementation,
    );
    if (chosen != null && mounted) {
      setState(() => _implementation = chosen);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final palette = OperitPalette.of(context);
    final isEditing = widget.profile != null;
    final implLabel = TerminalLabels.implementation(
      l10n,
      _implementation.terminal,
      _implementation.terminalType,
    );
    return OperitPageSurface.backdrop(
      context,
      Scaffold(
        backgroundColor: OperitPageSurface.fill(context),
        appBar: AppBar(
          leadingWidth: 44,
          titleSpacing: 0,
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 0,
          leading: IconButton(
            tooltip: l10n.cancel,
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(OperitIcons.close_rounded, size: 20),
          ),
          title: Text(
            isEditing ? l10n.terminalProfileEdit : l10n.terminalProfileAdd,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 14),
              child: Center(
                child: Material(
                  color: palette.ink,
                  borderRadius: BorderRadius.circular(999),
                  child: InkWell(
                    onTap: _submit,
                    borderRadius: BorderRadius.circular(999),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 15,
                        vertical: 6,
                      ),
                      child: Text(
                        l10n.save,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: palette.surface,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                const _TerminalSectionHeader(label: '基础信息'),
                _TerminalCard(
                  children: [
                    _InlineFormRow(
                      label: l10n.terminalProfileName,
                      child: TextFormField(
                        controller: _name,
                        textInputAction: TextInputAction.next,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: palette.ink,
                        ),
                        decoration: InputDecoration.collapsed(
                          hintText: l10n.terminalProfileName,
                          hintStyle: TextStyle(color: palette.ink3),
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? l10n.terminalProfileNameRequired
                            : null,
                      ),
                    ),
                    _InlineFormRow(
                      label: l10n.terminalProfileImplementation,
                      showTopDivider: true,
                      onTap: widget.support.length > 1
                          ? _pickImplementation
                          : null,
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              implLabel.replaceAll(' / ', ' · '),
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: palette.ink,
                              ),
                            ),
                          ),
                          if (widget.support.length > 1)
                            Icon(
                              OperitIcons.chevron_right_rounded,
                              size: 16,
                              color: palette.ink3,
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const _TerminalSectionHeader(label: '环境与启动参数'),
                _TerminalCard(
                  children: [
                    if (_implementation.fields.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(15),
                        child: Text(
                          l10n.terminalProfileNoOptions,
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.5,
                            color: palette.ink3,
                          ),
                        ),
                      ),
                    for (var i = 0; i < _implementation.fields.length; i++)
                      _InlineFormRow(
                        label: _label(l10n, _implementation.fields[i]),
                        showTopDivider: i > 0,
                        helpText: switch (_implementation.fields[i]) {
                          'rootfs' => l10n.terminalProfileRootfsHelp,
                          'arguments' => l10n.terminalProfileArgumentsHelp,
                          'wslDistribution' => l10n.terminalProfileWslHelp,
                          _ => null,
                        },
                        child: TextFormField(
                          controller: _options[_implementation.fields[i]],
                          minLines: 1,
                          maxLines:
                              _implementation.fields[i] == 'arguments' ? 4 : 2,
                          style: TextStyle(
                            fontSize: 13,
                            fontFamily: 'monospace',
                            color: palette.ink,
                          ),
                          decoration: InputDecoration.collapsed(
                            hintText: _label(l10n, _implementation.fields[i]),
                            hintStyle: TextStyle(
                              fontFamily: null,
                              color: palette.ink3.withValues(alpha: 0.7),
                            ),
                          ),
                          validator: (value) =>
                              _validateOption(_implementation.fields[i], value),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InlineFormRow extends StatelessWidget {
  const _InlineFormRow({
    required this.label,
    required this.child,
    this.helpText,
    this.showTopDivider = false,
    this.onTap,
  });

  final String label;
  final Widget child;
  final String? helpText;
  final bool showTopDivider;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final body = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: palette.ink3,
            ),
          ),
          const SizedBox(height: 6),
          child,
          if (helpText != null && helpText!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              helpText!,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.45,
                color: palette.ink3,
              ),
            ),
          ],
        ],
      ),
    );
    return Container(
      decoration: showTopDivider
          ? BoxDecoration(
              border: Border(top: BorderSide(color: palette.lineSoft)),
            )
          : null,
      child: onTap == null
          ? body
          : Material(
              type: MaterialType.transparency,
              child: InkWell(onTap: onTap, child: body),
            ),
    );
  }
}

class _ImplementationPickerSheet extends StatelessWidget {
  const _ImplementationPickerSheet({
    required this.options,
    required this.selected,
  });

  final List<TerminalProfileSupport> options;
  final TerminalProfileSupport selected;

  static Future<TerminalProfileSupport?> show({
    required BuildContext context,
    required List<TerminalProfileSupport> options,
    required TerminalProfileSupport selected,
  }) {
    return showModalBottomSheet<TerminalProfileSupport>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) =>
          _ImplementationPickerSheet(options: options, selected: selected),
    );
  }

  bool _isSelected(TerminalProfileSupport entry) =>
      entry.terminal == selected.terminal &&
      entry.terminalType == selected.terminalType;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final palette = OperitPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 10),
            Center(
              child: Container(
                width: 34,
                height: 4,
                decoration: BoxDecoration(
                  color: palette.line,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 8, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.terminalProfileImplementation,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: palette.ink,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(
                      OperitIcons.close_rounded,
                      size: 20,
                      color: palette.ink3,
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 20),
                itemCount: options.length,
                separatorBuilder: (_, _) => const SizedBox(height: 4),
                itemBuilder: (context, index) {
                  final entry = options[index];
                  final picked = _isSelected(entry);
                  final label = TerminalLabels.implementation(
                    l10n,
                    entry.terminal,
                    entry.terminalType,
                  );
                  return Material(
                    color: picked ? palette.surfaceAlt : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => Navigator.of(context).pop(entry),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                label.replaceAll(' / ', ' · '),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: picked
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                  color: palette.ink,
                                ),
                              ),
                            ),
                            if (picked)
                              Icon(
                                OperitIcons.check_circle_outline_rounded,
                                size: 18,
                                color: palette.ink,
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
