// ignore_for_file: file_names

import 'dart:math';
import 'package:flutter/material.dart';
import '../../../../core/proxy/generated/CoreProxyModels.g.dart' as core;
import '../../../../l10n/generated/app_localizations.dart';
import '../../../components/forms/OperitFieldRow.dart';
import '../../../theme/OperitInputDecoration.dart';
import '../components/ApiKeyTextField.dart';

import 'package:operit2/ui/common/components/OperitDialog.dart';
import 'package:operit2/ui/common/icons/operit_icons.dart';
import 'package:operit_ui/operit_ui.dart' show OperitPalette;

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

  /// Creates state for draft dialogs and sequential availability probes.
  @override
  State<ApiKeyPoolEditor> createState() => _ApiKeyPoolEditorState();
}

class _ApiKeyPoolEditorState extends State<ApiKeyPoolEditor> {
  bool _testing = false;
  bool _pause = false;
  int _tested = 0;
  int _total = 0;

  /// 正在等待二次确认的删除目标，行内确认替代全局对话框。
  String? _pendingDeleteId;

  /// Copies an entry while preserving imported identity and usage metadata.
  core.ApiKeyInfo _copy(core.ApiKeyInfo entry, Map<String, Object?> changes) =>
      core.ApiKeyInfo.fromJson({...entry.toJson(), ...changes});

  /// Replaces one draft entry by stable identity.
  void _replace(core.ApiKeyInfo entry) => widget.onChanged([
    for (final current in widget.entries)
      current.id == entry.id ? entry : current,
  ]);

  /// Creates an opaque identifier without including the credential in metadata.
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
    final route = DialogRoute<bool>(
      context: context,
      builder: (context) => OperitDialogScaffold(
        title: entry == null
            ? l10n.settingsModelAddApiKey
            : l10n.settingsModelEditApiKey,
        maxWidth: 520,
        showCloseButton: true,
        actions: [
          OperitDialogButton(
            label: l10n.cancel,
            onTap: () => Navigator.pop(context, false),
          ),
          OperitDialogButton(
            label: l10n.save,
            primary: true,
            onTap: () {
              if (form.currentState!.validate()) Navigator.pop(context, true);
            },
          ),
        ],
        child: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Form(
              key: form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OperitFieldRow(
                    label: l10n.settingsModelApiKeyName,
                    child: TextFormField(
                      controller: name,
                      style: TextStyle(
                        fontSize: 13,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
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
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final saved = await Navigator.of(context).push(route);
    if (saved == true && mounted) {
      if (entry != null) {
        final changed = keyText.text.trim() != entry.key;
        _replace(
          _copy(entry, {
            'name': name.text.trim(),
            'key': keyText.text.trim(),
            if (changed) ...{
              'availabilityStatus': 'UNTESTED',
              'usageCount': 0,
              'lastUsed': 0,
              'errorCount': 0,
            },
          }),
        );
      } else {
        final seen = widget.entries.map((entry) => entry.key.trim()).toSet();
        final keys = keyText.text
            .split(RegExp(r'\r?\n'))
            .map((value) => value.trim())
            .where((value) => value.isNotEmpty && seen.add(value))
            .toList();
        widget.onChanged([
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
    await route.completed;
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
        workingPool = [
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
      widget.onChanged([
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

  /// Maps persisted availability values to localized labels.
  String _status(
    AppLocalizations l10n,
    core.ApiKeyAvailabilityStatus status,
  ) => switch (status) {
    core.ApiKeyAvailabilityStatus.untested => l10n.settingsModelPoolUntested,
    core.ApiKeyAvailabilityStatus.available => l10n.settingsModelPoolAvailable,
    core.ApiKeyAvailabilityStatus.unavailable =>
      l10n.settingsModelPoolUnavailable,
  };

  /// 名称优先；没有名称时用 Key 的头尾缩写，避免把整串凭据摊在界面上。
  String _label(core.ApiKeyInfo entry) {
    final name = entry.name.trim();
    if (name.isNotEmpty) return name;
    final key = entry.key.trim();
    if (key.isEmpty) return '—';
    if (key.length <= 8) return key;
    final head = key.startsWith('sk-') ? 'sk-' : key.substring(0, 3);
    return '$head…${key.substring(key.length - 4)}';
  }

  /// 状态点只用 ok / warn / bad 三色，未测试走中性灰。
  Color _statusDot(
    OperitPalette palette,
    core.ApiKeyAvailabilityStatus status,
  ) => switch (status) {
    core.ApiKeyAvailabilityStatus.available => palette.ok,
    core.ApiKeyAvailabilityStatus.unavailable => palette.bad,
    core.ApiKeyAvailabilityStatus.untested => palette.ink3.withValues(
      alpha: 0.42,
    ),
  };

  /// 标题 + 计数副标题 + 开关；内容区随开关展开或收起。
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final palette = OperitPalette.of(context);
    final summary = widget.enabled
        ? '${l10n.settingsModelApiKeyPoolSpareCount(widget.entries.length)}'
              ' · ${l10n.settingsModelApiKeyPoolSwitchHint}'
        : l10n.settingsModelApiKeyPoolOffHint;

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      l10n.settingsModelApiKeyPool,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.25,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.1,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      summary,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: palette.ink3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Transform.scale(
                scale: 0.88,
                child: Switch(
                  key: const ValueKey('api-key-pool-toggle'),
                  value: widget.enabled,
                  onChanged: _testing ? null : widget.onEnabledChanged,
                ),
              ),
            ],
          ),
          // 开关与内容联动：关掉就收起内容区，别留着“关着却还摆空态”。
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: widget.enabled
                ? _poolBody(context, l10n: l10n, palette: palette)
                : const SizedBox(width: double.infinity, height: 0),
          ),
        ],
      ),
    );
  }

  /// 展开后的内容：空态一行，或者 Key 列表加一行添加。
  Widget _poolBody(
    BuildContext context, {
    required AppLocalizations l10n,
    required OperitPalette palette,
  }) {
    final theme = Theme.of(context);
    final isEmpty = widget.entries.isEmpty;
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
      builder: (field) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (isEmpty)
              _emptyRow(context, l10n: l10n, palette: palette)
            else ...<Widget>[
              for (final entry in widget.entries) _keyRow(context, entry, l10n),
              _addRow(context, l10n: l10n, palette: palette),
            ],
            if (field.hasError)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  field.errorText!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 12,
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
            if (_testing) ...<Widget>[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: const LinearProgressIndicator(minHeight: 2),
              ),
              const SizedBox(height: 6),
              Text(
                l10n.settingsModelTestProgress(_tested, _total),
                style: TextStyle(fontSize: 12, color: palette.ink3),
              ),
            ],
            if (widget.onTestEntry == null && !isEmpty && !_testing)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  l10n.settingsModelPoolNeedsModel,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: palette.ink3,
                  ),
                ),
              ),
            if (!_testing && !isEmpty) _secondaryActions(context, l10n),
          ],
        ),
      ),
    );
  }

  /// 空态收成一行：左边说明，右边动作，整行可点。
  Widget _emptyRow(
    BuildContext context, {
    required AppLocalizations l10n,
    required OperitPalette palette,
  }) {
    return InkWell(
      key: const ValueKey('api-key-pool-empty'),
      borderRadius: BorderRadius.circular(12),
      onTap: _testing ? null : _edit,
      child: SizedBox(
        height: 44,
        child: Row(
          children: <Widget>[
            Text(
              l10n.settingsModelApiKeyPoolEmptyShort,
              style: TextStyle(fontSize: 13.5, color: palette.ink3),
            ),
            const Spacer(),
            _actionLabel(
              context,
              label: l10n.settingsModelApiKeyPoolAdd,
              palette: palette,
            ),
          ],
        ),
      ),
    );
  }

  /// 列表末尾的添加行，替代原来的居中实心按钮。
  Widget _addRow(
    BuildContext context, {
    required AppLocalizations l10n,
    required OperitPalette palette,
  }) {
    return InkWell(
      key: const ValueKey('api-key-pool-add'),
      borderRadius: BorderRadius.circular(10),
      onTap: _testing ? null : _edit,
      child: SizedBox(
        height: 38,
        child: Row(
          children: <Widget>[
            _actionLabel(
              context,
              label: l10n.settingsModelApiKeyPoolAddKey,
              palette: palette,
            ),
          ],
        ),
      ),
    );
  }

  /// 行尾动作：细加号 + 文案，不用实心按钮。
  Widget _actionLabel(
    BuildContext context, {
    required String label,
    required OperitPalette palette,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(
          OperitIcons.add_rounded,
          size: 13,
          color: palette.ink.withValues(alpha: 0.86),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            color: palette.ink.withValues(alpha: 0.86),
          ),
        ),
      ],
    );
  }

  /// 一行一个 Key：状态点 + 名称 + 状态 + 删除；点行进编辑。
  Widget _keyRow(
    BuildContext context,
    core.ApiKeyInfo entry,
    AppLocalizations l10n,
  ) {
    if (_pendingDeleteId == entry.id) {
      return _confirmRow(context, entry, l10n);
    }
    final scheme = Theme.of(context).colorScheme;
    final palette = OperitPalette.of(context);
    final dim =
        !entry.isEnabled ||
        entry.availabilityStatus == core.ApiKeyAvailabilityStatus.unavailable;
    return InkWell(
      key: ValueKey('api-key-pool-row-${entry.id}'),
      borderRadius: BorderRadius.circular(10),
      onTap: _testing ? null : () => _edit(entry),
      child: SizedBox(
        height: 46,
        child: Row(
          children: <Widget>[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: _statusDot(palette, entry.availabilityStatus),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _label(entry),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  letterSpacing: 0.2,
                  color: scheme.onSurface.withValues(alpha: dim ? 0.55 : 0.92),
                ),
              ),
            ),
            Text(
              _status(l10n, entry.availabilityStatus),
              style: TextStyle(fontSize: 12, color: palette.ink3),
            ),
            const SizedBox(width: 2),
            IconButton(
              tooltip: l10n.delete,
              onPressed: _testing
                  ? null
                  : () => setState(() => _pendingDeleteId = entry.id),
              padding: EdgeInsets.zero,
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints.tightFor(width: 30, height: 30),
              icon: Icon(
                OperitIcons.close_rounded,
                size: 15,
                color: palette.ink3.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 行内二次确认，删一个 Key 不弹全局对话框。
  Widget _confirmRow(
    BuildContext context,
    core.ApiKeyInfo entry,
    AppLocalizations l10n,
  ) {
    final palette = OperitPalette.of(context);
    final error = Theme.of(context).colorScheme.error;
    return SizedBox(
      height: 46,
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              '删除这个 Key？',
              style: TextStyle(fontSize: 13, color: palette.ink2),
            ),
          ),
          TextButton(
            onPressed: () => setState(() => _pendingDeleteId = null),
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 30),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              textStyle: const TextStyle(fontSize: 13),
            ),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () {
              setState(() => _pendingDeleteId = null);
              widget.onChanged(
                widget.entries.where((item) => item.id != entry.id).toList(),
              );
            },
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 30),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              textStyle: const TextStyle(fontSize: 13),
              foregroundColor: error,
            ),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
  }

  /// 低强调的次级动作：添加当前单 Key、测试、重置状态。
  Widget _secondaryActions(BuildContext context, AppLocalizations l10n) {
    final palette = OperitPalette.of(context);
    final style = TextButton.styleFrom(
      minimumSize: const Size(0, 28),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      textStyle: const TextStyle(fontSize: 12),
      foregroundColor: palette.ink3,
    );
    final single = widget.singleKey.trim();
    return Align(
      alignment: Alignment.centerRight,
      child: Wrap(
        spacing: 2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          if (single.isNotEmpty &&
              !widget.entries.any((entry) => entry.key.trim() == single))
            TextButton(
              onPressed: () => widget.onChanged([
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
              ]),
              style: style,
              child: Text(l10n.settingsModelPoolAddSingle),
            ),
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
    );
  }
}
