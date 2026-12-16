// ignore_for_file: file_names

import 'dart:math';
import 'package:flutter/material.dart';
import '../../../../core/proxy/generated/CoreProxyModels.g.dart' as core;
import '../../../../l10n/generated/app_localizations.dart';
import '../../../components/forms/OperitFieldRow.dart';
import '../../../components/model_ai/ModelAiSurfaces.dart';
import '../../../theme/OperitGlassSurface.dart';
import '../../../theme/OperitInputDecoration.dart';
import '../../../theme/OperitSurfaceScrim.dart';
import '../components/ApiKeyTextField.dart';

import 'package:operit2/ui/common/components/OperitDialog.dart';
import 'package:operit2/ui/common/icons/operit_icons.dart';

/// Edits a provider's draft key pool without writing application preferences.
class ApiKeyPoolEditor extends StatefulWidget {
  /// Creates the pool controls and an optional explicit credential probe.
  const ApiKeyPoolEditor({
    super.key,
    required this.enabled,
    required this.entries,
    required this.onEnabledChanged,
    required this.onChanged,
    this.onTestEntry,
    this.onTestingChanged,
    this.singleKey = '',
    this.onResetHealth,
  });

  final bool enabled;
  final List<core.ApiKeyInfo> entries;
  final ValueChanged<bool> onEnabledChanged;
  final ValueChanged<List<core.ApiKeyInfo>> onChanged;
  final Future<core.ApiKeyInfo> Function(core.ApiKeyInfo)? onTestEntry;
  final ValueChanged<bool>? onTestingChanged;
  final String singleKey;
  final Future<void> Function()? onResetHealth;

  @override
  State<ApiKeyPoolEditor> createState() => _ApiKeyPoolEditorState();
}

class _ApiKeyPoolEditorState extends State<ApiKeyPoolEditor> {
  bool _testing = false;
  bool _pause = false;
  int _tested = 0;
  int _total = 0;

  core.ApiKeyInfo _copy(core.ApiKeyInfo entry, Map<String, Object?> changes) =>
      core.ApiKeyInfo.fromJson(<String, Object?>{...entry.toJson(), ...changes});

  void _replace(core.ApiKeyInfo entry) => widget.onChanged(<core.ApiKeyInfo>[
    for (final current in widget.entries)
      current.id == entry.id ? entry : current,
  ]);

  String _newId() {
    final random = Random.secure();
    return List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  /// Adds one or several newline-separated keys, or edits an existing entry.
  Future<void> _edit([core.ApiKeyInfo? entry]) async {
    final l10n = AppLocalizations.of(context)!;
    final name = TextEditingController(text: entry?.name ?? '');
    final keyText = TextEditingController(text: entry?.key ?? '');
    final form = GlobalKey<FormState>();
    var draftEnabled = entry?.isEnabled ?? true;
    var confirmingDelete = false;
    var probingSingle = false;
    var currentStatus =
        entry?.availabilityStatus ?? core.ApiKeyAvailabilityStatus.untested;

    final action = await showDialog<_EditResult>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final palette = ModelAiPalette.of(context);
          return OperitDialogScaffold(
            title: entry == null
                ? l10n.settingsModelAddApiKey
                : l10n.settingsModelEditApiKey,
            maxWidth: 520,
            showCloseButton: true,
            actions: <Widget>[
              if (entry != null && !confirmingDelete)
                OperitDialogButton(
                  label: l10n.delete,
                  destructive: true,
                  onTap: probingSingle
                      ? null
                      : () => setDialogState(() => confirmingDelete = true),
                ),
              if (entry != null && confirmingDelete) ...<Widget>[
                OperitDialogButton(
                  label: l10n.cancel,
                  onTap: () => setDialogState(() => confirmingDelete = false),
                ),
                OperitDialogButton(
                  label: l10n.delete,
                  destructive: true,
                  onTap: () => Navigator.pop(dialogContext, _EditResult.delete),
                ),
              ] else ...<Widget>[
                OperitDialogButton(
                  label: l10n.cancel,
                  onTap: probingSingle
                      ? null
                      : () => Navigator.pop(dialogContext, _EditResult.cancel),
                ),
                OperitDialogButton(
                  label: l10n.save,
                  primary: true,
                  onTap: probingSingle
                      ? null
                      : () {
                          if (form.currentState!.validate()) {
                            Navigator.pop(dialogContext, _EditResult.save);
                          }
                        },
                ),
              ],
            ],
            child: SizedBox(
              width: 480,
              child: SingleChildScrollView(
                child: Form(
                  key: form,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      OperitFieldRow(
                        label: l10n.settingsModelApiKeyName,
                        child: TextFormField(
                          controller: name,
                          style: TextStyle(fontSize: 13, color: palette.text),
                          decoration: operitSettingsFieldDecoration(
                            hint: l10n.settingsModelApiKeyName,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      OperitFieldRow(
                        label: l10n.settingsModelApiKey,
                        multiLine: entry == null,
                        helperText: entry == null
                            ? l10n.settingsModelPoolPaste
                            : null,
                        child: ApiKeyTextField(
                          key: const ValueKey('pool-key-input'),
                          controller: keyText,
                          labelText: '',
                          minLines: entry == null ? 3 : 1,
                          maxLines: entry == null ? 6 : 1,
                          decoration: operitSettingsFieldDecoration(),
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                              ? l10n.settingsModelApiKey
                              : null,
                        ),
                      ),
                      if (entry != null) ...<Widget>[
                        const SizedBox(height: 14),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                '启用此 Key',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                  color: palette.text,
                                ),
                              ),
                            ),
                            Switch.adaptive(
                              value: draftEnabled,
                              onChanged: probingSingle
                                  ? null
                                  : (value) => setDialogState(
                                      () => draftEnabled = value,
                                    ),
                            ),
                          ],
                        ),
                        if (widget.onTestEntry != null) ...<Widget>[
                          const SizedBox(height: 6),
                          Row(
                            children: <Widget>[
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: _statusDot(
                                    palette,
                                    currentStatus,
                                    draftEnabled,
                                  ),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  draftEnabled
                                      ? _status(l10n, currentStatus)
                                      : '已停用',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: _statusColor(
                                      palette,
                                      currentStatus,
                                      draftEnabled,
                                    ),
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: probingSingle
                                    ? null
                                    : () async {
                                        if (!form.currentState!.validate()) {
                                          return;
                                        }
                                        setDialogState(
                                          () => probingSingle = true,
                                        );
                                        try {
                                          final draft = _copy(entry, {
                                            'name': name.text.trim(),
                                            'key': keyText.text.trim(),
                                            'isEnabled': draftEnabled,
                                          });
                                          final result = await widget
                                              .onTestEntry!(draft);
                                          if (!dialogContext.mounted) return;
                                          setDialogState(() {
                                            currentStatus =
                                                result.availabilityStatus;
                                          });
                                          _replace(result);
                                        } finally {
                                          if (dialogContext.mounted) {
                                            setDialogState(
                                              () => probingSingle = false,
                                            );
                                          }
                                        }
                                      },
                                child: Text(
                                  probingSingle ? '检测中…' : '立即检测',
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );

    if (!mounted) {
      name.dispose();
      keyText.dispose();
      return;
    }

    if (action == _EditResult.delete && entry != null) {
      widget.onChanged(
        widget.entries.where((item) => item.id != entry.id).toList(),
      );
    } else if (action == _EditResult.save) {
      if (entry != null) {
        final nextKey = keyText.text.trim();
        final keyChanged = nextKey != entry.key;
        _replace(
          _copy(entry, {
            'name': name.text.trim(),
            'key': nextKey,
            'isEnabled': draftEnabled,
            if (keyChanged) ...{
              'availabilityStatus': 'UNTESTED',
              'usageCount': 0,
              'lastUsed': 0,
              'errorCount': 0,
            },
          }),
        );
      } else {
        final seen = widget.entries.map((item) => item.key.trim()).toSet();
        final keys = keyText.text
            .split(RegExp(r'\r?\n'))
            .map((value) => value.trim())
            .where((value) => value.isNotEmpty && seen.add(value))
            .toList();
        widget.onChanged(<core.ApiKeyInfo>[
          ...widget.entries,
          for (var i = 0; i < keys.length; i++)
            core.ApiKeyInfo(
              id: _newId(),
              key: keys[i],
              name: keys.length == 1
                  ? name.text.trim()
                  : '${name.text.trim()} ${i + 1}'.trim(),
              isEnabled: true,
              availabilityStatus: core.ApiKeyAvailabilityStatus.untested,
              usageCount: 0,
              lastUsed: 0,
              errorCount: 0,
            ),
        ]);
      }
    }
    name.dispose();
    keyText.dispose();
  }

  /// Tests enabled, untested entries and pauses after any in-flight probe finishes.
  Future<void> _test() async {
    final pending = widget.entries
        .where(
          (entry) =>
              entry.isEnabled &&
              entry.availabilityStatus ==
                  core.ApiKeyAvailabilityStatus.untested,
        )
        .toList();
    setState(() {
      _testing = true;
      _pause = false;
      _tested = 0;
      _total = pending.length;
    });
    widget.onTestingChanged?.call(true);
    var workingPool = List.of(widget.entries);
    try {
      for (final entry in pending) {
        if (_pause || !mounted) break;
        final result = await widget.onTestEntry!(entry);
        if (!mounted) break;
        workingPool = <core.ApiKeyInfo>[
          for (final current in workingPool)
            current.id == result.id ? result : current,
        ];
        widget.onChanged(workingPool);
        setState(() => _tested++);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) {
        setState(() => _testing = false);
        widget.onTestingChanged?.call(false);
      }
    }
  }

  /// Clears explicit test marks and the runtime's temporary credential fault state.
  Future<void> _resetHealth() async {
    try {
      await widget.onResetHealth?.call();
      if (!mounted) return;
      widget.onChanged(<core.ApiKeyInfo>[
        for (final entry in widget.entries)
          _copy(entry, {'availabilityStatus': 'UNTESTED'}),
      ]);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    }
  }

  void _importSingleKey(AppLocalizations l10n) {
    final single = widget.singleKey.trim();
    if (single.isEmpty ||
        widget.entries.any((entry) => entry.key.trim() == single)) {
      return;
    }
    widget.onChanged(<core.ApiKeyInfo>[
      ...widget.entries,
      core.ApiKeyInfo(
        id: _newId(),
        key: single,
        name: l10n.settingsModelApiKey,
        isEnabled: true,
        availabilityStatus: core.ApiKeyAvailabilityStatus.untested,
        usageCount: 0,
        lastUsed: 0,
        errorCount: 0,
      ),
    ]);
  }

  String _status(
    AppLocalizations l10n,
    core.ApiKeyAvailabilityStatus status,
  ) => switch (status) {
    core.ApiKeyAvailabilityStatus.untested => l10n.settingsModelPoolUntested,
    core.ApiKeyAvailabilityStatus.available => l10n.settingsModelPoolAvailable,
    core.ApiKeyAvailabilityStatus.unavailable =>
      l10n.settingsModelPoolUnavailable,
  };

  String _maskKey(String raw) {
    final key = raw.trim();
    if (key.isEmpty) return '—';
    if (key.length <= 8) return key;
    final head = key.startsWith('sk-') ? 'sk-' : key.substring(0, 3);
    return '$head•••${key.substring(key.length - 4)}';
  }

  String _label(core.ApiKeyInfo entry) {
    final name = entry.name.trim();
    return name.isNotEmpty ? name : _maskKey(entry.key);
  }

  String _formatLastUsed(int epochMs) {
    if (epochMs <= 0) return '';
    final diff = DateTime.now().difference(
      DateTime.fromMillisecondsSinceEpoch(epochMs),
    );
    if (diff.inSeconds < 60) return '刚刚';
    if (diff.inMinutes < 60) return '${diff.inMinutes}分钟前';
    if (diff.inHours < 24) return '${diff.inHours}小时前';
    return '${diff.inDays}天前';
  }

  String _metaLine(core.ApiKeyInfo entry) {
    final parts = <String>[_maskKey(entry.key)];
    if (entry.usageCount > 0) {
      parts.add('调用 ${entry.usageCount}');
    } else {
      parts.add('尚未调用');
    }
    if (entry.errorCount > 0 &&
        entry.availabilityStatus == core.ApiKeyAvailabilityStatus.unavailable) {
      parts.add('异常 ${entry.errorCount} 次');
    } else {
      final used = _formatLastUsed(entry.lastUsed);
      if (used.isNotEmpty) {
        parts.add(used);
      }
    }
    return parts.join(' · ');
  }

  Color _statusDot(
    ModelAiPalette palette,
    core.ApiKeyAvailabilityStatus status,
    bool enabled,
  ) {
    if (!enabled) {
      return palette.textTertiary.withValues(alpha: 0.28);
    }
    return switch (status) {
      core.ApiKeyAvailabilityStatus.available => palette.success,
      core.ApiKeyAvailabilityStatus.unavailable => palette.danger,
      core.ApiKeyAvailabilityStatus.untested => palette.textTertiary.withValues(
        alpha: 0.45,
      ),
    };
  }

  Color _statusColor(
    ModelAiPalette palette,
    core.ApiKeyAvailabilityStatus status,
    bool enabled,
  ) {
    if (!enabled) return palette.textTertiary;
    return switch (status) {
      core.ApiKeyAvailabilityStatus.available => palette.success,
      core.ApiKeyAvailabilityStatus.unavailable => palette.danger,
      core.ApiKeyAvailabilityStatus.untested => palette.textTertiary,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final palette = ModelAiPalette.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _buildToggleCard(context, l10n: l10n, palette: palette),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: widget.enabled
              ? _poolBody(context, l10n: l10n, palette: palette)
              : const SizedBox(width: double.infinity, height: 0),
        ),
      ],
    );
  }

  Widget _buildToggleCard(
    BuildContext context, {
    required AppLocalizations l10n,
    required ModelAiPalette palette,
  }) {
    final total = widget.entries.length;
    final enabledCount = widget.entries.where((e) => e.isEnabled).length;
    final okCount = widget.entries
        .where(
          (e) =>
              e.isEnabled &&
              e.availabilityStatus == core.ApiKeyAvailabilityStatus.available,
        )
        .length;

    final summary = !widget.enabled
        ? l10n.settingsModelApiKeyPoolOffHint
        : total == 0
        ? '${l10n.settingsModelApiKeyPoolSpareCount(0)} · ${l10n.settingsModelApiKeyPoolSwitchHint}'
        : '共 $total 个 · $enabledCount 个已启用 · $okCount 个可用';

    return OperitGlassSurface(
      color: OperitSurfaceScrim.panelTint(context),
      borderRadius: BorderRadius.circular(ModelAiMetrics.cardRadius),
      border: Border.all(color: OperitSurfaceScrim.panelBorder(context)),
      layer: OperitGlassSurfaceLayer.card,
      material: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 13, 12, 13),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    l10n.settingsModelApiKeyPool,
                    style: TextStyle(
                      fontSize: 14.5,
                      height: 1.3,
                      fontWeight: FontWeight.w600,
                      color: palette.text,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    summary,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color: palette.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Switch.adaptive(
              key: const ValueKey('api-key-pool-toggle'),
              value: widget.enabled,
              onChanged: _testing ? null : widget.onEnabledChanged,
            ),
          ],
        ),
      ),
    );
  }

  Widget _poolBody(
    BuildContext context, {
    required AppLocalizations l10n,
    required ModelAiPalette palette,
  }) {
    final isEmpty = widget.entries.isEmpty;
    final single = widget.singleKey.trim();
    final canImportSingle =
        single.isNotEmpty &&
        !widget.entries.any((entry) => entry.key.trim() == single);

    return FormField<bool>(
      validator: (_) {
        final enabled = widget.entries.where(
          (entry) => entry.isEnabled && entry.key.trim().isNotEmpty,
        );
        return !enabled.any(
              (entry) =>
                  entry.availabilityStatus !=
                  core.ApiKeyAvailabilityStatus.unavailable,
            )
            ? l10n.settingsModelPoolNoEligible
            : null;
      },
      builder: (field) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ModelAiSectionLabel(
            title: 'Key 列表',
            action: canImportSingle
                ? GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _testing ? null : () => _importSingleKey(l10n),
                    child: Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: Text(
                        l10n.settingsModelPoolAddSingle,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: palette.accent,
                        ),
                      ),
                    ),
                  )
                : null,
          ),
          OperitGlassSurface(
            color: OperitSurfaceScrim.panelTint(context),
            borderRadius: BorderRadius.circular(ModelAiMetrics.cardRadius),
            border: Border.all(color: OperitSurfaceScrim.panelBorder(context)),
            layer: OperitGlassSurfaceLayer.card,
            material: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (var i = 0; i < widget.entries.length; i++) ...<Widget>[
                  if (i > 0) _rowDivider(palette),
                  _keyRow(context, widget.entries[i], l10n, palette),
                ],
                if (!isEmpty) _rowDivider(palette),
                _addRow(context, l10n: l10n, palette: palette, isEmpty: isEmpty),
              ],
            ),
          ),
          if (field.hasError)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
              child: Text(
                field.errorText!,
                style: TextStyle(fontSize: 12, color: palette.danger),
              ),
            ),
          if (_testing) ...<Widget>[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: const LinearProgressIndicator(minHeight: 2),
            ),
            const SizedBox(height: 6),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    l10n.settingsModelTestProgress(_tested, _total),
                    style: TextStyle(fontSize: 12, color: palette.textTertiary),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _pause = true),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 28),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    textStyle: const TextStyle(fontSize: 12),
                  ),
                  child: Text(l10n.cancel),
                ),
              ],
            ),
          ],
          if (!_testing && !isEmpty)
            _secondaryActions(context, l10n: l10n, palette: palette),
        ],
      ),
    );
  }

  Widget _rowDivider(ModelAiPalette palette) => Padding(
    padding: const EdgeInsets.only(left: 16),
    child: Container(
      height: 1,
      color: palette.border.withValues(alpha: 0.45),
    ),
  );

  Widget _keyRow(
    BuildContext context,
    core.ApiKeyInfo entry,
    AppLocalizations l10n,
    ModelAiPalette palette,
  ) {
    final dim = !entry.isEnabled;
    final statusText = entry.isEnabled
        ? _status(l10n, entry.availabilityStatus)
        : '已停用';

    return InkWell(
      key: ValueKey('api-key-pool-row-${entry.id}'),
      onTap: _testing ? null : () => _edit(entry),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          children: <Widget>[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: _statusDot(
                  palette,
                  entry.availabilityStatus,
                  entry.isEnabled,
                ),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Opacity(
                opacity: dim ? 0.48 : 1.0,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      _label(entry),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: palette.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _metaLine(entry),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              statusText,
              style: TextStyle(
                fontSize: 12,
                color: _statusColor(
                  palette,
                  entry.availabilityStatus,
                  entry.isEnabled,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.chevron_right_rounded,
              size: 17,
              color: palette.textTertiary.withValues(alpha: 0.7),
            ),
          ],
        ),
      ),
    );
  }

  Widget _addRow(
    BuildContext context, {
    required AppLocalizations l10n,
    required ModelAiPalette palette,
    required bool isEmpty,
  }) {
    return InkWell(
      key: ValueKey(isEmpty ? 'api-key-pool-empty' : 'api-key-pool-add'),
      onTap: _testing ? null : () => _edit(),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          children: <Widget>[
            Icon(OperitIcons.add_rounded, size: 16, color: palette.accent),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isEmpty
                    ? l10n.settingsModelApiKeyPoolAdd
                    : l10n.settingsModelApiKeyPoolAddKey,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: palette.accent,
                ),
              ),
            ),
            if (isEmpty)
              Text(
                l10n.settingsModelApiKeyPoolEmptyShort,
                style: TextStyle(fontSize: 12, color: palette.textTertiary),
              ),
          ],
        ),
      ),
    );
  }

  Widget _secondaryActions(
    BuildContext context, {
    required AppLocalizations l10n,
    required ModelAiPalette palette,
  }) {
    final style = TextButton.styleFrom(
      minimumSize: const Size(0, 30),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      textStyle: const TextStyle(fontSize: 12.5),
      foregroundColor: palette.textSecondary,
    );
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Align(
        alignment: Alignment.centerRight,
        child: Wrap(
          spacing: 6,
          children: <Widget>[
            if (widget.onTestEntry != null)
              TextButton(
                onPressed: _test,
                style: style,
                child: Text(l10n.settingsModelPoolTest),
              ),
            TextButton(
              onPressed: _resetHealth,
              style: style,
              child: Text(l10n.settingsModelPoolClearMarks),
            ),
          ],
        ),
      ),
    );
  }
}

enum _EditResult { cancel, save, delete }
