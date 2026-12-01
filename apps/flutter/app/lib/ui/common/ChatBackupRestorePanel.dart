// ignore_for_file: file_names

import 'package:flutter/material.dart';

import '../../core/backup/ChatBackupDirectoryStorage.dart';
import '../../core/backup/ChatBackupService.dart';
import '../../core/proxy/generated/CoreProxyModels.g.dart';
import '../../l10n/generated/app_localizations.dart';
import 'components/ChatSurfaceKit.dart';
import 'components/OperitDialog.dart';

import 'package:operit2/ui/common/icons/operit_icons.dart';
import 'package:operit_ui/operit_ui.dart' show OperitPalette;

/// Browses database backups from a folder chosen for this restore session.
class ChatBackupRestorePanel extends StatefulWidget {
  const ChatBackupRestorePanel({
    super.key,
    this.service,
    this.onRestored,
    this.onBusyChanged,
  }) : _dialog = false;

  const ChatBackupRestorePanel._dialog({required this.service})
    : _dialog = true,
      onRestored = null,
      onBusyChanged = null;

  final ChatBackupService? service;
  final VoidCallback? onRestored;
  final ValueChanged<bool>? onBusyChanged;
  final bool _dialog;

  /// Opens the backup browser without listing files on the settings page.
  static Future<bool?> show(BuildContext context, ChatBackupService service) {
    return showOperitDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => ChatBackupRestorePanel._dialog(service: service),
    );
  }

  /// Creates a fresh restore session for the selected entry point.
  @override
  State<ChatBackupRestorePanel> createState() => _ChatBackupRestorePanelState();
}

class _ChatBackupRestorePanelState extends State<ChatBackupRestorePanel> {
  List<ChatBackupSnapshot> _snapshots = [];
  PersistentDirectory? _source;
  ChatBackupSnapshot? _selected;
  bool _busy = false;
  bool _confirming = false;
  bool _restored = false;
  String? _error;

  /// Resolves the service shared with daily backups.
  ChatBackupService get _service =>
      widget.service ?? ChatBackupService.instance;

  /// Opens the configured folder when the restore flow starts.
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load(() async => _service.configuredDirectory);
    });
  }

  /// Keeps the current source on picker cancellation and clears selection when listing a source.
  Future<void> _load(Future<PersistentDirectory?> Function() choose) async {
    if (_busy) return;
    _setBusy(true);
    try {
      final source = await choose();
      if (!mounted || source == null) return;
      setState(() {
        _source = source;
        _selected = null;
        _error = null;
        _snapshots = [];
      });
      final snapshots = await _service.listSnapshots(source);
      if (mounted) setState(() => _snapshots = snapshots);
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) _setBusy(false);
    }
  }

  /// Protects the current source and parent navigation during this operation.
  void _setBusy(bool busy) {
    setState(() => _busy = busy);
    widget.onBusyChanged?.call(busy);
  }

  /// Confirms database replacement and restores from the exact source shown in the browser.
  Future<void> _restore() async {
    final source = _source;
    final selected = _selected;
    if (_busy || source == null || selected == null) return;
    final l10n = AppLocalizations.of(context)!;
    _confirming = true;
    _setBusy(true);
    try {
      final confirmed = await showOperitDialog<bool>(
        context: context,
        builder: (context) => OperitDialogScaffold(
          title: l10n.chatRestoreConfirmTitle,
          maxWidth: 420,
          actions: <Widget>[
            OperitDialogButton(
              label: l10n.cancel,
              onTap: () => Navigator.pop(context, false),
            ),
            OperitDialogButton(
              label: l10n.chatRestoreAction,
              primary: true,
              onTap: () => Navigator.pop(context, true),
            ),
          ],
          child: Text(
            l10n.chatRestoreConfirmDescription(selected.name),
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(fontSize: 12, height: 1.6),
          ),
        ),
      );
      if (confirmed != true || !mounted) return;
      setState(() {
        _confirming = false;
        _error = null;
      });
      await _service.restoreSnapshot(source, selected.name);
      if (!mounted) return;
      setState(() {
        _restored = true;
        _selected = null;
      });
      widget.onRestored?.call();
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) {
        _confirming = false;
        _setBusy(false);
      }
    }
  }

  /// Shows the restore source and dated choices, with one action for the selected backup.
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final palette = OperitPalette.of(context);
    final material = MaterialLocalizations.of(context);
    final source = _source;
    final canRestore = !_busy && !_restored && _selected != null;
    final restoreButton = ChatPrimaryPill(
      label: l10n.chatRestoreSelected,
      onPressed: canRestore ? _restore : null,
      busy: _busy && !_confirming,
    );

    Widget snapshotRow(ChatBackupSnapshot snapshot) {
      final selected = _selected == snapshot;
      final created = DateTime.fromMillisecondsSinceEpoch(snapshot.createdAt);
      final stamp =
          '${material.formatMediumDate(created)}  '
          '${material.formatTimeOfDay(TimeOfDay.fromDateTime(created))}';
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _busy ? null : () => setState(() => _selected = snapshot),
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          decoration: BoxDecoration(
            color: selected ? palette.surfaceAlt : null,
            borderRadius: BorderRadius.circular(10),
          ),
          padding: const EdgeInsets.fromLTRB(12, 7, 10, 7),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      stamp,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.25,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: palette.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      snapshot.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        height: 1.2,
                        color: palette.ink3,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Icon(
                    OperitIcons.check_rounded,
                    size: 15,
                    color: palette.ink2,
                  ),
                ),
            ],
          ),
        ),
      );
    }

    final browser = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          l10n.chatRestoreDescription,
          style: theme.textTheme.bodySmall?.copyWith(
            fontSize: 11.5,
            height: 1.6,
            color: palette.ink2,
          ),
        ),
        if (source != null) ...[
          const SizedBox(height: 8),
          SelectableText(
            source.label,
            maxLines: 2,
            style: TextStyle(fontSize: 11.5, height: 1.5, color: palette.ink3),
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              ChatActionText(
                label: l10n.chatRestoreChooseFolder,
                icon: OperitIcons.folder_open_outlined,
                onPressed: _busy || _restored
                    ? null
                    : () => _load(_service.selectRestoreDirectory),
              ),
              const SizedBox(width: 14),
              ChatActionText(
                label: l10n.chatRestoreRefresh,
                icon: OperitIcons.refresh_rounded,
                onPressed: _busy ? null : () => _load(() async => source),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const ChatHairline(),
        ],
        if (_busy && !_confirming)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: LinearProgressIndicator(minHeight: 2),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: SelectableText(
              _error!,
              style: TextStyle(fontSize: 11.5, color: theme.colorScheme.error),
            ),
          ),
        if (_restored)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(
              l10n.chatRestoreSuccess,
              style: TextStyle(fontSize: 11.5, color: palette.ink2),
            ),
          )
        else if (!_busy &&
            source != null &&
            _error == null &&
            _snapshots.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(
              l10n.chatRestoreEmpty,
              style: TextStyle(fontSize: 11.5, color: palette.ink3),
            ),
          ),
        if (!_restored && _snapshots.isNotEmpty)
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 296),
            child: ListView.separated(
              shrinkWrap: true,
              padding: const EdgeInsets.only(top: 4, bottom: 4),
              itemCount: _snapshots.length,
              separatorBuilder: (_, _) => const SizedBox(height: 1),
              itemBuilder: (context, index) => snapshotRow(_snapshots[index]),
            ),
          ),
        if (!widget._dialog && !_restored && _snapshots.isNotEmpty) ...[
          const SizedBox(height: 10),
          Align(alignment: Alignment.centerRight, child: restoreButton),
        ],
      ],
    );
    if (!widget._dialog) return browser;
    return PopScope(
      canPop: !_busy,
      child: OperitDialogScaffold(
        title: l10n.chatRestoreTitle,
        maxWidth: 520,
        showCloseButton: !_busy,
        onClose: () => Navigator.pop(context, _restored),
        actions: <Widget>[
          ChatActionText(
            label: _restored ? l10n.ok : l10n.cancel,
            onPressed: _busy ? null : () => Navigator.pop(context, _restored),
          ),
          if (!_restored) restoreButton,
        ],
        child: browser,
      ),
    );
  }
}
