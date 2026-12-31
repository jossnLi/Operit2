// ignore_for_file: file_names

import 'dart:async';
import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:operit2/l10n/generated/app_localizations.dart';
import 'style/MessageHeaderMetadata.dart';

import '../../../common/components/OperitDialog.dart';
import '../../../theme/OperitGlassSurface.dart';
import '../../../theme/OperitSurfaceScrim.dart';
import 'package:operit_ui/operit_ui.dart' show OperitPalette;

import '../../../../core/logging/ClientLogger.dart';
import '../../../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../../../core/proxy/generated/CoreProxyModels.g.dart' as core_proxy;
import '../../../common/interactions/MessagePressShield.dart';
import '../../../common/icons/MaterialIconNameResolver.dart';
import '../../../../util/ChatMarkupRegex.dart';
import '../viewmodel/ChatViewModel.dart';
import 'MessageCopyPreview.dart';
import '../../packages/screens/ToolPkgUiLauncherScreen.dart';

import 'package:operit2/ui/common/icons/operit_icons.dart';

typedef MessageTimestampAction = Future<void> Function(int timestamp);
typedef MessageTimestampBoolAction = Future<bool> Function(int timestamp);
typedef MessageTimestampSelectionAction = void Function(int timestamp);
typedef MessageSelectionAction = void Function(ChatUiMessage message);
typedef MessageVariantAction =
    Future<void> Function(int timestamp, int variantIndex);
typedef MessageFavoriteAction =
    Future<void> Function(int timestamp, bool isFavorite);
typedef MessageVoiceAction = Future<void> Function(ChatUiMessage message);

class MessageContextMenu extends StatefulWidget {
  /// Creates message actions with the owning chat's current execution state.
  const MessageContextMenu({
    super.key,
    required this.message,
    required this.chatId,
    required this.messageIndex,
    required this.clients,
    required this.packageManager,
    required this.onToggleFavoriteMessage,
    this.splitMarkdownContent,
    required this.child,
    this.onDeleteMessage,
    this.onDeleteMessagesFrom,
    this.onDeleteMessageVariant,
    this.onRollbackToMessage,
    this.onSelectMessageToEdit,
    this.onRegenerateMessage,
    this.isChatBusy = false,
    this.onInsertSummary,
    this.onCreateBranch,
    this.onReplyToMessage,
    this.onPlayVoice,
    this.onToggleMultiSelectMode,
    this.onRefresh,
  });

  final ChatUiMessage message;
  final String chatId;
  final int messageIndex;
  final GeneratedCoreProxyClients clients;
  final GeneratedApplicationPackageManagerCoreProxy packageManager;
  final MessageFavoriteAction onToggleFavoriteMessage;
  final MarkdownCopySplitter? splitMarkdownContent;
  final MessageTimestampAction? onDeleteMessage;
  final MessageTimestampBoolAction? onDeleteMessagesFrom;
  final MessageVariantAction? onDeleteMessageVariant;
  final MessageTimestampSelectionAction? onRollbackToMessage;
  final MessageSelectionAction? onSelectMessageToEdit;
  final MessageTimestampAction? onRegenerateMessage;
  final bool isChatBusy;
  final ValueChanged<ChatUiMessage>? onInsertSummary;
  final MessageTimestampAction? onCreateBranch;
  final ValueChanged<ChatUiMessage>? onReplyToMessage;
  final MessageVoiceAction? onPlayVoice;
  final MessageTimestampSelectionAction? onToggleMultiSelectMode;
  final Future<void> Function()? onRefresh;
  final Widget child;

  @override
  State<MessageContextMenu> createState() => _MessageContextMenuState();
}

class _MessageContextMenuState extends State<MessageContextMenu> {
  static const Duration _longPressDuration = Duration(milliseconds: 500);
  static const double _longPressMoveTolerance = 12;

  Offset? _longPressStartPosition;
  int? _longPressPointer;
  Timer? _longPressTimer;
  final MessagePressShieldController _pressShieldController =
      MessagePressShieldController();

  bool get _isActionable {
    return widget.message.sender == 'user' || widget.message.sender == 'ai';
  }

  @override
  Widget build(BuildContext context) {
    return MessagePressShield(
      controller: _pressShieldController,
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _isActionable ? _handlePointerDown : null,
        onPointerMove: _isActionable ? _handlePointerMove : null,
        onPointerUp: _isActionable
            ? (event) => _cancelLongPress(pointer: event.pointer)
            : null,
        onPointerCancel: _isActionable
            ? (event) => _cancelLongPress(pointer: event.pointer)
            : null,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onSecondaryTap: _isActionable ? _showContextMenu : null,
          child: widget.child,
        ),
      ),
    );
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (event.buttons != kPrimaryButton) {
      return;
    }
    _longPressPointer = event.pointer;
    _longPressStartPosition = event.position;
    scheduleMicrotask(() {
      if (!mounted || _longPressPointer != event.pointer) {
        return;
      }
      if (_pressShieldController.isPointerShielded(event.pointer)) {
        _longPressPointer = null;
        _longPressStartPosition = null;
        return;
      }
      _longPressTimer?.cancel();
      _longPressTimer = Timer(_longPressDuration, () {
        _longPressTimer = null;
        if (!mounted) {
          return;
        }
        _showContextMenu();
      });
    });
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (_longPressPointer != event.pointer) {
      return;
    }
    final startPosition = _longPressStartPosition;
    if (startPosition == null) {
      return;
    }
    if ((event.position - startPosition).distance > _longPressMoveTolerance) {
      _cancelLongPress(pointer: event.pointer);
    }
  }

  void _cancelLongPress({int? pointer}) {
    if (pointer != null && _longPressPointer != pointer) {
      return;
    }
    _longPressTimer?.cancel();
    _longPressTimer = null;
    _longPressStartPosition = null;
    _longPressPointer = null;
  }

  /// Presents the message actions as a grouped bottom sheet.
  Future<void> _showContextMenu() async {
    _cancelLongPress();
    final useEnglish = Localizations.localeOf(context).languageCode == 'en';
    final toolPkgItems = widget.message.isHiddenUserPlaceholder
        ? const <core_proxy.ToolPkgChatMessageMenuItem>[]
        : await widget.packageManager.getToolPkgChatMessageMenuItems(
            sender: widget.message.sender,
            useEnglish: useEnglish,
          );
    if (!mounted) {
      return;
    }
    final entries = _sheetEntries(toolPkgItems);
    final isAi = widget.message.sender == 'ai';
    final previewText = widget.message.isHiddenUserPlaceholder
        ? ''
        : cleanMessageContent(
            widget.message.copySourceText,
          ).replaceAll(RegExp(r'\s+'), ' ').trim();
    final quickActions = <_MessageMenuSheetEntry>[];
    for (final action in const <_MessageMenuAction>[
      _MessageMenuAction.copy,
      _MessageMenuAction.multiSelect,
      _MessageMenuAction.favorite,
      _MessageMenuAction.reply,
      _MessageMenuAction.editAndResend,
    ]) {
      if (quickActions.length >= 4) {
        break;
      }
      for (final entry in entries) {
        if (entry.builtInAction == action && !quickActions.contains(entry)) {
          quickActions.add(entry);
          break;
        }
      }
    }
    final quickSelections = quickActions
        .map((entry) => entry.selection)
        .toSet();
    final listEntries = entries
        .where(
          (entry) =>
              entry.builtInAction != _MessageMenuAction.delete &&
              !quickSelections.contains(entry.selection),
        )
        .toList(growable: false);
    _MessageMenuSheetEntry? deleteEntry;
    for (final entry in entries) {
      if (entry.builtInAction == _MessageMenuAction.delete) {
        deleteEntry = entry;
        break;
      }
    }
    final selection = await showOperitSheet<_MessageMenuSelection>(
      context: context,
      builder: (sheetContext) => _MessageActionSheet(
        senderLabel: isAi ? 'Operit' : '你',
        previewText: previewText,
        isAi: isAi,
        quickActions: quickActions,
        listEntries: listEntries,
        deleteEntry: deleteEntry,
        onSelected: (value) => Navigator.of(sheetContext).pop(value),
      ),
    );
    if (!mounted || selection == null) {
      return;
    }
    await _handleAction(selection);
  }

  @override
  void dispose() {
    _cancelLongPress();
    super.dispose();
  }

  /// Builds the sheet entries for the selected message in reading order.
  List<_MessageMenuSheetEntry> _sheetEntries(
    List<core_proxy.ToolPkgChatMessageMenuItem> toolPkgItems,
  ) {
    final message = widget.message;
    final isHidden = message.isHiddenUserPlaceholder;
    final l10n = AppLocalizations.of(context);
    final entries = <_MessageMenuSheetEntry>[
      if (!isHidden)
        _sheetEntry(
          value: _MessageMenuAction.copy,
          icon: OperitIcons.content_copy_outlined,
          label: '复制消息',
        ),
      _sheetEntry(
        value: _MessageMenuAction.favorite,
        icon: message.isFavorite
            ? OperitIcons.star_rounded
            : OperitIcons.star_outline_rounded,
        label: message.isFavorite
            ? (l10n?.messageLocatorRemoveFavorite ?? '取消收藏')
            : (l10n?.messageLocatorAddFavorite ?? '收藏消息'),
      ),
      if (message.sender == 'user') ...<_MessageMenuSheetEntry>[
        if (!isHidden)
          _sheetEntry(
            value: _MessageMenuAction.editAndResend,
            icon: OperitIcons.edit_outlined,
            label: '编辑并重发',
          ),
        _sheetEntry(
          value: _MessageMenuAction.rollback,
          icon: OperitIcons.delete_sweep_outlined,
          label: '回滚到此处',
        ),
      ],
      if (message.sender == 'ai') ...<_MessageMenuSheetEntry>[
        _sheetEntry(
          value: _MessageMenuAction.regenerate,
          icon: OperitIcons.refresh_rounded,
          label: '重新生成',
          enabled: !widget.isChatBusy && widget.onRegenerateMessage != null,
        ),
        _sheetEntry(
          value: _MessageMenuAction.modifyMemory,
          icon: OperitIcons.psychology_outlined,
          label: '修改记忆',
        ),
        _sheetEntry(
          value: _MessageMenuAction.playVoice,
          icon: OperitIcons.volume_up_outlined,
          label: '生成/播放语音',
        ),
        if (message.variantCount > 1)
          _sheetEntry(
            value: _MessageMenuAction.deleteVariant,
            icon: OperitIcons.delete_outline_rounded,
            label: '删除当前变体',
          ),
      ],
      _sheetEntry(
        value: _MessageMenuAction.delete,
        icon: OperitIcons.delete_outline_rounded,
        label: '删除',
        destructive: true,
      ),
      if (message.sender == 'ai')
        _sheetEntry(
          value: _MessageMenuAction.reply,
          icon: OperitIcons.reply_rounded,
          label: '回复',
        ),
      _sheetEntry(
        value: _MessageMenuAction.insertSummary,
        icon: OperitIcons.summarize_outlined,
        label: '插入总结',
      ),
      _sheetEntry(
        value: _MessageMenuAction.createBranch,
        icon: OperitIcons.alt_route_rounded,
        label: '创建分支',
      ),
      _sheetEntry(
        value: _MessageMenuAction.info,
        icon: OperitIcons.info_outline_rounded,
        label: '信息',
      ),
      _sheetEntry(
        value: _MessageMenuAction.multiSelect,
        icon: OperitIcons.checklist_rounded,
        label: '多选',
      ),
      if (!isHidden && toolPkgItems.isNotEmpty)
        for (final item in toolPkgItems)
          _MessageMenuSheetEntry(
            selection: _MessageMenuSelection.toolPkg(item),
            icon: item.icon == null
                ? null
                : MaterialIconNameResolver.resolve(item.icon!),
            label: item.title,
          ),
    ];
    return entries;
  }

  _MessageMenuSheetEntry _sheetEntry({
    required _MessageMenuAction value,
    required IconData icon,
    required String label,
    bool enabled = true,
    bool destructive = false,
  }) {
    return _MessageMenuSheetEntry(
      selection: _MessageMenuSelection.builtIn(value),
      icon: icon,
      label: label,
      enabled: enabled,
      destructive: destructive,
    );
  }

  /// Runs the chosen built-in command or ToolPkg menu callback.
  Future<void> _handleAction(_MessageMenuSelection selection) async {
    final toolPkgItem = selection.toolPkgItem;
    if (toolPkgItem != null) {
      await _runToolPkgMenuItem(toolPkgItem);
      return;
    }
    switch (selection.builtInAction!) {
      case _MessageMenuAction.copy:
        await showOperitSheet<void>(
          context: context,
          builder: (context) => MessageCopyPreviewSheet(
            markdownText: cleanMessageContent(widget.message.copySourceText),
            splitMarkdownContent: widget.splitMarkdownContent,
          ),
        );
        break;
      case _MessageMenuAction.favorite:
        try {
          await widget.onToggleFavoriteMessage(
            widget.message.timestamp,
            !widget.message.isFavorite,
          );
          await widget.onRefresh?.call();
        } catch (error, stackTrace) {
          ClientLogger.e(
            'Failed to update message favorite',
            tag: 'MessageContextMenu',
            error: error,
            stackTrace: stackTrace,
          );
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  AppLocalizations.of(context)?.messageLocatorFavoriteFailed ??
                      '收藏更新失败，请重试',
                ),
              ),
            );
          }
        }
        break;
      case _MessageMenuAction.editAndResend:
      case _MessageMenuAction.modifyMemory:
        widget.onSelectMessageToEdit?.call(widget.message);
        break;
      case _MessageMenuAction.rollback:
        widget.onRollbackToMessage?.call(widget.message.timestamp);
        break;
      case _MessageMenuAction.regenerate:
        if (widget.isChatBusy) return;
        try {
          await widget.onRegenerateMessage?.call(widget.message.timestamp);
          await widget.onRefresh?.call();
        } catch (error, stackTrace) {
          ClientLogger.e(
            'Failed to regenerate message',
            tag: 'MessageContextMenu',
            error: error,
            stackTrace: stackTrace,
          );
          if (mounted) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(error.toString())));
          }
        }
        break;
      case _MessageMenuAction.deleteVariant:
        await widget.onDeleteMessageVariant?.call(
          widget.message.timestamp,
          widget.message.selectedVariantIndex,
        );
        await widget.onRefresh?.call();
        break;
      case _MessageMenuAction.delete:
        await _confirmDelete();
        break;
      case _MessageMenuAction.reply:
        widget.onReplyToMessage?.call(widget.message);
        break;
      case _MessageMenuAction.playVoice:
        await widget.onPlayVoice?.call(widget.message);
        break;
      case _MessageMenuAction.insertSummary:
        widget.onInsertSummary?.call(widget.message);
        break;
      case _MessageMenuAction.createBranch:
        await widget.onCreateBranch?.call(widget.message.timestamp);
        await widget.onRefresh?.call();
        break;
      case _MessageMenuAction.info:
        await _showInfoDialog();
        break;
      case _MessageMenuAction.multiSelect:
        widget.onToggleMultiSelectMode?.call(widget.message.timestamp);
        break;
    }
  }

  /// Builds the ToolPkg snapshot with text from the selected message parts.
  Map<String, Object?> _toolPkgMessageSnapshot() {
    return <String, Object?>{
      ...widget.message.toJson(),
      'content': widget.message.displayText,
    };
  }

  /// Invokes a ToolPkg context-menu callback with the selected message snapshot.
  Future<void> _runToolPkgMenuItem(
    core_proxy.ToolPkgChatMessageMenuItem item,
  ) async {
    final result = await widget.packageManager.invokeToolPkgChatMessageMenuItem(
      containerPackageName: item.containerPackageName,
      itemId: item.itemId,
      chatId: widget.chatId,
      messageIndex: widget.messageIndex,
      message: _toolPkgMessageSnapshot(),
    );
    final dialog = item.dialog;
    if (dialog != null) {
      await _showToolPkgMenuDialog(item: item, result: result);
    }
  }

  /// Opens the registered Compose DSL dialog with callback-provided state.
  Future<void> _showToolPkgMenuDialog({
    required core_proxy.ToolPkgChatMessageMenuItem item,
    required String? result,
  }) async {
    final dialog = item.dialog!;
    final response = result == null
        ? const <String, Object?>{}
        : _toolPkgJsonObject(jsonDecode(result), 'menu item result');
    final rawDialog = response['dialog'];
    final dialogResult = rawDialog == null
        ? const <String, Object?>{}
        : _toolPkgJsonObject(rawDialog, 'menu item dialog result');
    final state = <String, Object?>{
      'chatId': widget.chatId,
      'messageIndex': widget.messageIndex,
      'message': _toolPkgMessageSnapshot(),
      'menuItemId': item.itemId,
    };
    final rawState = dialogResult['state'];
    if (rawState != null) {
      state.addAll(_toolPkgJsonObject(rawState, 'menu item dialog state'));
    }
    final moduleSpec = <String, Object?>{
      'id': item.itemId,
      'runtime': 'compose_dsl',
      'screen': dialog.screen,
      if (dialog.screenExport != null) 'screenExport': dialog.screenExport,
      'title': dialog.title,
      'toolPkgId': item.containerPackageName,
      'menuItemId': item.itemId,
    };
    final rawModuleSpec = dialogResult['moduleSpec'];
    if (rawModuleSpec != null) {
      moduleSpec.addAll(
        _toolPkgJsonObject(rawModuleSpec, 'menu item dialog moduleSpec'),
      );
    }
    final rawTitle = dialogResult['title'];
    final dialogTitle = switch (rawTitle) {
      null => dialog.title,
      String title => title,
      _ => throw StateError('ToolPkg menu item dialog title must be a string'),
    };
    final plugin = await widget.packageManager.getToolPkgContainerRuntime(
      containerPackageName: item.containerPackageName,
    );
    if (!mounted) {
      return;
    }
    if (plugin == null) {
      throw StateError(
        'ToolPkg container not found: ${item.containerPackageName}',
      );
    }
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => ToolPkgUiLauncherScreen(
        clients: widget.clients,
        plugin: plugin,
        initialRouteId: dialog.screen,
        embeddedScreenPath: dialog.screen,
        showLauncherChrome: false,
        dialogTitle: dialogTitle,
        initialState: state,
        initialModuleSpec: moduleSpec,
      ),
    );
  }

  Future<void> _confirmDelete() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await _confirm(
      l10n?.chatMessageDeleteConfirmTitle ?? '确认删除',
      l10n?.chatMessageDeleteConfirmMessage ?? '确定删除这条消息？',
    );
    if (!confirmed) {
      return;
    }
    await widget.onDeleteMessage?.call(widget.message.timestamp);
    await widget.onRefresh?.call();
  }

  /// Confirms a destructive message action with the app's centered dialog.
  ///
  /// The confirmation used to be anchored to the long-press point, so a message
  /// near the bottom edge opened it partly past the screen. A destructive
  /// confirmation is a decision, not a cursor command, and matches the dialog
  /// multi-select deletion already uses.
  Future<bool> _confirm(String title, String message) async {
    final l10n = AppLocalizations.of(context);
    final result = await showOperitDialog<bool>(
      context: context,
      builder: (context) => OperitConfirmDialog(
        title: title,
        message: message,
        confirmLabel: l10n?.delete ?? '删除',
        cancelLabel: l10n?.cancel ?? '取消',
        destructive: true,
        confirmValue: true,
        cancelValue: false,
      ),
    );
    return result == true;
  }

  Future<void> _showInfoDialog() {
    return showMessageMetricsSheet(context, widget.message);
  }
}

/// Opens the v2 visual message metrics bottom sheet (replaces legacy 12-line text dialog).
Future<void> showMessageMetricsSheet(
  BuildContext context,
  ChatUiMessage message,
) {
  return showOperitSheet<void>(
    context: context,
    builder: (sheetContext) => _MessageMetricsSheet(message: message),
  );
}

class _MessageMetricsSheet extends StatelessWidget {
  const _MessageMetricsSheet({required this.message});

  final ChatUiMessage message;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final isEn = Localizations.localeOf(context).languageCode == 'en';
    final rawTs = message.completedAt > 0
        ? message.completedAt
        : message.timestamp;
    final dateStr = rawTs > 0
        ? _formatFullDateTime(DateTime.fromMillisecondsSinceEpoch(rawTs))
        : '';
    final cachePercent = message.inputTokens > 0
        ? ((message.cachedInputTokens * 100.0) / message.inputTokens)
              .round()
              .clamp(0, 100)
        : 0;
    final speedText = formatTokenSpeed(message);
    final waitText = message.waitDurationMs > 0
        ? formatDurationSeconds(message.waitDurationMs)
        : '--';
    final outputText = message.outputDurationMs > 0
        ? formatDurationSeconds(message.outputDurationMs)
        : '--';
    final identitySub = <String>[
      if (message.provider.isNotEmpty) message.provider,
      if (message.roleName.isNotEmpty) message.roleName,
    ].join(' · ');

    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 560,
          maxHeight: MediaQuery.sizeOf(context).height * 0.82,
        ),
        child: Material(
          color: palette.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          clipBehavior: Clip.antiAlias,
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Center(
                    child: Container(
                      width: 34,
                      height: 3.5,
                      decoration: BoxDecoration(
                        color: palette.line,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              isEn ? 'Response Metrics' : '回复指标',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: palette.ink,
                              ),
                            ),
                            if (dateStr.isNotEmpty) ...<Widget>[
                              const SizedBox(height: 2),
                              Text(
                                dateStr,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: palette.ink3,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: Icon(
                          OperitIcons.close_rounded,
                          size: 18,
                          color: palette.ink3,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  if (message.modelName.isNotEmpty || identitySub.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: palette.line.withValues(alpha: 0.65),
                            width: 0.8,
                          ),
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              message.modelName.isNotEmpty
                                  ? message.modelName
                                  : message.sender,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: palette.ink,
                              ),
                            ),
                          ),
                          if (identitySub.isNotEmpty)
                            Text(
                              identitySub,
                              style: TextStyle(
                                fontSize: 12,
                                color: palette.ink3,
                              ),
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 14),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _MetricCell(
                          label: isEn ? 'Input Tokens' : '输入 Token',
                          value: formatCompactTokenCount(message.inputTokens),
                          hint: message.cachedInputTokens > 0
                              ? (isEn
                                    ? 'Cached ${formatCompactTokenCount(message.cachedInputTokens)}'
                                    : '命中缓存 ${formatCompactTokenCount(message.cachedInputTokens)}')
                              : null,
                          hintColor: palette.ok,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: _MetricCell(
                          label: isEn ? 'Output Tokens' : '输出 Token',
                          value: formatCompactTokenCount(message.outputTokens),
                          hint: speedText.isNotEmpty ? speedText : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _MetricCell(
                          label: isEn ? 'First Token Wait' : '首字延迟',
                          value: waitText,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: _MetricCell(
                          label: isEn ? 'Output Duration' : '输出耗时',
                          value: outputText,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      border: Border(
                        top: BorderSide(
                          color: palette.line.withValues(alpha: 0.65),
                          width: 0.8,
                        ),
                        bottom: BorderSide(
                          color: palette.line.withValues(alpha: 0.65),
                          width: 0.8,
                        ),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Text(
                              isEn
                                  ? 'Prompt Cache Hit Rate'
                                  : 'Prompt 缓存命中率',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: palette.ink2,
                              ),
                            ),
                            Text(
                              '$cachePercent%',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                fontFamily: 'monospace',
                                color: cachePercent > 0
                                    ? palette.ok
                                    : palette.ink3,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 7),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: cachePercent / 100.0,
                            minHeight: 5,
                            backgroundColor: palette.line,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              palette.ok,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        isEn ? 'Message ID' : '消息标识',
                        style: TextStyle(fontSize: 12.5, color: palette.ink3),
                      ),
                      Text(
                        '${message.timestamp}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontFamily: 'monospace',
                          color: palette.ink2,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MetricCell extends StatelessWidget {
  const _MetricCell({
    required this.label,
    required this.value,
    this.hint,
    this.hintColor,
  });

  final String label;
  final String value;
  final String? hint;
  final Color? hintColor;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: TextStyle(fontSize: 11.5, color: palette.ink3)),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w600,
            color: palette.ink,
            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
          ),
        ),
        if (hint != null) ...<Widget>[
          const SizedBox(height: 2),
          Text(
            hint!,
            style: TextStyle(
              fontSize: 11.5,
              color: hintColor ?? palette.ink3,
            ),
          ),
        ],
      ],
    );
  }
}

String _formatFullDateTime(DateTime dt) {
  String d2(int v) => v.toString().padLeft(2, '0');
  return '${dt.year}-${d2(dt.month)}-${d2(dt.day)} ${d2(dt.hour)}:${d2(dt.minute)}:${d2(dt.second)}';
}

enum _MessageMenuAction {
  copy,
  favorite,
  editAndResend,
  modifyMemory,
  rollback,
  regenerate,
  deleteVariant,
  delete,
  reply,
  playVoice,
  insertSummary,
  createBranch,
  info,
  multiSelect,
}

/// Identifies one built-in or ToolPkg message context-menu selection.
class _MessageMenuSelection {
  const _MessageMenuSelection.builtIn(this.builtInAction) : toolPkgItem = null;

  const _MessageMenuSelection.toolPkg(this.toolPkgItem) : builtInAction = null;

  final _MessageMenuAction? builtInAction;
  final core_proxy.ToolPkgChatMessageMenuItem? toolPkgItem;
}

/// One row or quick card inside the message action sheet.
class _MessageMenuSheetEntry {
  const _MessageMenuSheetEntry({
    required this.selection,
    required this.icon,
    required this.label,
    this.enabled = true,
    this.destructive = false,
  });

  final _MessageMenuSelection selection;
  final IconData? icon;
  final String label;
  final bool enabled;
  final bool destructive;

  _MessageMenuAction? get builtInAction => selection.builtInAction;
}

/// Grouped bottom sheet replacing the old anchored popup menu.
class _MessageActionSheet extends StatelessWidget {
  const _MessageActionSheet({
    required this.senderLabel,
    required this.previewText,
    required this.isAi,
    required this.quickActions,
    required this.listEntries,
    required this.deleteEntry,
    required this.onSelected,
  });

  final String senderLabel;
  final String previewText;
  final bool isAi;
  final List<_MessageMenuSheetEntry> quickActions;
  final List<_MessageMenuSheetEntry> listEntries;
  final _MessageMenuSheetEntry? deleteEntry;
  final ValueChanged<_MessageMenuSelection> onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final overWallpaper = OperitSurfaceScrim.isActive(context);
    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 560,
          maxHeight: MediaQuery.sizeOf(context).height * 0.84,
        ),
        child: OperitGlassSurface(
          color: overWallpaper
              ? colorScheme.surface.withValues(alpha: 0.96)
              : palette.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          border: Border.all(color: OperitSurfaceScrim.panelBorder(context)),
          layer: OperitGlassSurfaceLayer.card,
          clip: true,
          child: Material(
            type: MaterialType.transparency,
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const SizedBox(height: 10),
                  Container(
                    width: 34,
                    height: 3.5,
                    decoration: BoxDecoration(
                      color: palette.line,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(2, 0, 2, 14),
                            child: Text(
                              previewText.isEmpty ? senderLabel : previewText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: palette.ink3,
                              ),
                            ),
                          ),
                          if (quickActions.isNotEmpty) ...<Widget>[
                            Row(
                              children: <Widget>[
                                for (
                                  var i = 0;
                                  i < quickActions.length;
                                  i++
                                ) ...<Widget>[
                                  if (i > 0) const SizedBox(width: 8),
                                  Expanded(
                                    child: _SheetQuickActionCard(
                                      entry: quickActions[i],
                                      onTap: quickActions[i].enabled
                                          ? () => onSelected(
                                              quickActions[i].selection,
                                            )
                                          : null,
                                      highlighted: false,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 14),
                          ],
                          if (listEntries.isNotEmpty)
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                for (
                                  var i = 0;
                                  i < listEntries.length;
                                  i++
                                ) ...<Widget>[
                                  if (i > 0 &&
                                      (listEntries[i].builtInAction ==
                                              _MessageMenuAction.info ||
                                          listEntries[i].builtInAction ==
                                              _MessageMenuAction.rollback))
                                    Divider(
                                      height: 12,
                                      thickness: 0.7,
                                      color: palette.line.withValues(
                                        alpha: 0.7,
                                      ),
                                    ),
                                  _SheetActionRow(
                                    entry: listEntries[i],
                                    onTap: listEntries[i].enabled
                                        ? () => onSelected(
                                            listEntries[i].selection,
                                          )
                                        : null,
                                  ),
                                ],
                              ],
                            ),
                          if (deleteEntry != null) ...<Widget>[
                            Divider(
                              height: 12,
                              thickness: 0.7,
                              color: palette.line.withValues(alpha: 0.7),
                            ),
                            _SheetActionRow(
                              entry: deleteEntry!,
                              onTap: deleteEntry!.enabled
                                  ? () => onSelected(deleteEntry!.selection)
                                  : null,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetQuickActionCard extends StatelessWidget {
  const _SheetQuickActionCard({
    required this.entry,
    required this.onTap,
    required this.highlighted,
  });

  final _MessageMenuSheetEntry entry;
  final VoidCallback? onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final enabled = onTap != null;
    final foreground = enabled
        ? palette.ink
        : palette.ink3.withValues(alpha: 0.45);
    return Material(
      color: palette.surfaceAlt.withValues(alpha: enabled ? 0.7 : 0.35),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          height: 62,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              if (entry.icon case final icon?)
                Icon(icon, size: 18, color: enabled ? palette.ink2 : foreground),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  entry.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.2,
                    fontWeight: FontWeight.w500,
                    color: foreground,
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

class _SheetActionRow extends StatelessWidget {
  const _SheetActionRow({required this.entry, required this.onTap});

  final _MessageMenuSheetEntry entry;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final enabled = onTap != null;
    final Color foreground;
    if (!enabled) {
      foreground = palette.ink3.withValues(alpha: 0.45);
    } else if (entry.destructive) {
      foreground = palette.bad;
    } else {
      foreground = palette.ink;
    }
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: SizedBox(
        height: 44,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: <Widget>[
              if (entry.icon case final icon?)
                Icon(
                  icon,
                  size: 18,
                  color: entry.destructive && enabled
                      ? palette.bad
                      : enabled
                      ? palette.ink2
                      : palette.ink3.withValues(alpha: 0.45),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  entry.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.3,
                    fontWeight: FontWeight.w400,
                    color: foreground,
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

/// Converts a JSON object while rejecting values with non-string keys.
Map<String, Object?> _toolPkgJsonObject(Object? value, String fieldName) {
  if (value is! Map) {
    throw StateError('ToolPkg $fieldName must be an object');
  }
  final object = <String, Object?>{};
  for (final entry in value.entries) {
    final key = entry.key;
    if (key is! String) {
      throw StateError('ToolPkg $fieldName has a non-string key');
    }
    object[key] = entry.value;
  }
  return object;
}

/// Joins selected transcript text while excluding hidden automatic user turns.
String buildMessagesCopyText(Iterable<ChatUiMessage> messages) {
  return messages
      .where((message) => !message.isHiddenUserPlaceholder)
      .map((message) => cleanMessageContent(message.copySourceText))
      .join('\n\n');
}

/// Removes internal chat markup from a message copied by the user.
String cleanMessageContent(String content) {
  return content
      .replaceAll(ChatMarkupRegex.workspaceAttachmentTag, '')
      .replaceAll(ChatMarkupRegex.attachmentTag, '')
      .replaceAll(ChatMarkupRegex.attachmentSelfClosingTag, '')
      .replaceAll(
        RegExp(
          r'<meta(?=[\s/>])[^>]*(?:/>|>[\s\S]*?(?:</meta\s*>|$))',
          caseSensitive: false,
        ),
        '',
      )
      .replaceAll(
        RegExp(r'<status\b[\s\S]*?</status>', caseSensitive: false),
        '',
      )
      .replaceAll(RegExp(r'<status\b[\s\S]*?/>', caseSensitive: false), '')
      .replaceAll(RegExp(r'<think\b[\s\S]*?</think>', caseSensitive: false), '')
      .replaceAll(
        RegExp(r'<thinking\b[\s\S]*?</thinking>', caseSensitive: false),
        '',
      )
      .replaceAll(
        RegExp(r'<search\b[\s\S]*?</search>', caseSensitive: false),
        '',
      )
      .replaceAll(
        RegExp(
          r'<tool(?:_(?!result(?:_|$))[A-Za-z0-9_]+)?\b[\s\S]*?</tool(?:_(?!result(?:_|$))[A-Za-z0-9_]+)?>',
          caseSensitive: false,
        ),
        '',
      )
      .replaceAll(
        RegExp(
          r'<tool(?:_(?!result(?:_|$))[A-Za-z0-9_]+)?\b[\s\S]*?/>',
          caseSensitive: false,
        ),
        '',
      )
      .replaceAll(
        RegExp(
          r'<tool_result(?:_[A-Za-z0-9_]+)?\b[\s\S]*?</tool_result(?:_[A-Za-z0-9_]+)?>',
          caseSensitive: false,
        ),
        '',
      )
      .replaceAll(
        RegExp(
          r'<tool_result(?:_[A-Za-z0-9_]+)?\b[\s\S]*?/>',
          caseSensitive: false,
        ),
        '',
      )
      .replaceAll(
        RegExp(r'<emotion\b[\s\S]*?</emotion>', caseSensitive: false),
        '',
      )
      .trim();
}
