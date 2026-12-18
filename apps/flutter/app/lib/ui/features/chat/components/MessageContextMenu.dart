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

  Offset? _menuPosition;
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
          onSecondaryTapDown: _isActionable
              ? (details) {
                  _menuPosition = details.globalPosition;
                }
              : null,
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
    _menuPosition = event.position;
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
    final l10n = AppLocalizations.of(context);
    final message = widget.message;
    final anchor = _menuPosition;
    return showOperitDialog<void>(
      context: context,
      builder: (context) {
        return CursorAnchoredDialog(
          anchorGlobalPosition: anchor,
          child: Material(
            type: MaterialType.transparency,
            child: OperitGlassSurface(
              color: OperitSurfaceScrim.isActive(context)
                  ? Theme.of(
                      context,
                    ).colorScheme.surface.withValues(alpha: 0.94)
                  : Theme.of(context).colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: OperitSurfaceScrim.panelBorder(context),
              ),
              layer: OperitGlassSurfaceLayer.card,
              clip: true,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        l10n?.chatMessageInfoDialogTitle ?? '消息信息',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        l10n?.chatMessageSender(message.sender) ??
                            '发送者: ${message.sender}',
                      ),
                      Text(
                        l10n?.chatMessageTimestamp(
                              message.timestamp.toString(),
                            ) ??
                            '时间戳: ${message.timestamp}',
                      ),
                      if (message.roleName.isNotEmpty)
                        Text(
                          l10n?.chatMessageRole(message.roleName) ??
                              '回复者: ${message.roleName}',
                        ),
                      if (message.modelName.isNotEmpty)
                        Text(
                          l10n?.chatMessageModel(message.modelName) ??
                              '模型: ${message.modelName}',
                        ),
                      if (message.provider.isNotEmpty)
                        Text(
                          l10n?.chatMessageProvider(message.provider) ??
                              '提供商: ${message.provider}',
                        ),
                      Text(
                        l10n?.chatMessageTokensInput(
                              message.inputTokens.toString(),
                            ) ??
                            '输入 token: ${message.inputTokens}',
                      ),
                      Text(
                        l10n?.chatMessageTokensCached(
                              message.cachedInputTokens.toString(),
                            ) ??
                            '缓存输入 token: ${message.cachedInputTokens}',
                      ),
                      Text(
                        l10n?.chatMessageCacheHitRate(
                              formatCacheHitRate(message),
                            ) ??
                            '缓存命中率: ${formatCacheHitRate(message)}',
                      ),
                      Text(
                        l10n?.chatMessageTokensOutput(
                              message.outputTokens.toString(),
                            ) ??
                            '输出 token: ${message.outputTokens}',
                      ),
                      if (formatTokenSpeed(message).isNotEmpty)
                        Text(
                          l10n?.chatMessageTokenSpeed(
                                formatTokenSpeed(message),
                              ) ??
                              'Token 速率: ${formatTokenSpeed(message)}',
                        ),
                      Text(
                        l10n?.chatMessageWaitDuration(
                              '${message.waitDurationMs}ms',
                            ) ??
                            '等待耗时: ${message.waitDurationMs}ms',
                      ),
                      Text(
                        l10n?.chatMessageOutputDuration(
                              '${message.outputDurationMs}ms',
                            ) ??
                            '输出耗时: ${message.outputDurationMs}ms',
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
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
    final colorScheme = Theme.of(context).colorScheme;
    final overWallpaper = OperitSurfaceScrim.isActive(context);
    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 560,
          maxHeight: MediaQuery.sizeOf(context).height * 0.86,
        ),
        child: OperitGlassSurface(
          color: overWallpaper
              ? colorScheme.surface.withValues(alpha: 0.94)
              : colorScheme.surfaceContainerLow,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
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
                  const SizedBox(height: 9),
                  Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colorScheme.onSurfaceVariant.withValues(
                        alpha: 0.22,
                      ),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(4, 0, 4, 14),
                            child: Row(
                              children: <Widget>[
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: colorScheme.surfaceContainerHighest
                                        .withValues(alpha: 0.7),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    isAi
                                        ? OperitIcons.smart_toy_outlined
                                        : OperitIcons.person_outline_rounded,
                                    size: 19,
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        senderLabel,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: colorScheme.onSurface,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        previewText.isEmpty
                                            ? '（无文本内容）'
                                            : previewText,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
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
                                  if (i > 0) const SizedBox(width: 10),
                                  Expanded(
                                    child: _SheetQuickActionCard(
                                      entry: quickActions[i],
                                      onTap: quickActions[i].enabled
                                          ? () => onSelected(
                                              quickActions[i].selection,
                                            )
                                          : null,
                                      highlighted:
                                          quickActions[i].builtInAction ==
                                          _MessageMenuAction.multiSelect,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (listEntries.isNotEmpty)
                            _SheetGroupContainer(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  for (
                                    var i = 0;
                                    i < listEntries.length;
                                    i++
                                  ) ...<Widget>[
                                    if (i > 0)
                                      Divider(
                                        height: 1,
                                        thickness: 0.7,
                                        indent: 44,
                                        endIndent: 14,
                                        color: colorScheme.outlineVariant
                                            .withValues(alpha: 0.28),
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
                            ),
                          if (deleteEntry != null) ...<Widget>[
                            const SizedBox(height: 10),
                            _SheetGroupContainer(
                              child: _SheetActionRow(
                                entry: deleteEntry!,
                                onTap: deleteEntry!.enabled
                                    ? () => onSelected(deleteEntry!.selection)
                                    : null,
                              ),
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

class _SheetGroupContainer extends StatelessWidget {
  const _SheetGroupContainer({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.28),
          width: 0.8,
        ),
      ),
      child: child,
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
    final colorScheme = Theme.of(context).colorScheme;
    final enabled = onTap != null;
    final Color foreground;
    final Color background;
    if (!enabled) {
      foreground = colorScheme.onSurfaceVariant.withValues(alpha: 0.4);
      background = colorScheme.surfaceContainerHighest.withValues(alpha: 0.3);
    } else if (highlighted) {
      foreground = colorScheme.primary;
      background = colorScheme.primary.withValues(alpha: 0.18);
    } else {
      foreground = colorScheme.onSurface;
      background = colorScheme.surfaceContainerHighest.withValues(alpha: 0.55);
    }
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          height: 76,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              if (entry.icon case final icon?)
                Icon(icon, size: 20, color: foreground),
              const SizedBox(height: 7),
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
                    fontWeight: FontWeight.w600,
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
    final colorScheme = Theme.of(context).colorScheme;
    final enabled = onTap != null;
    final Color foreground;
    if (!enabled) {
      foreground = colorScheme.onSurface.withValues(alpha: 0.38);
    } else if (entry.destructive) {
      foreground = colorScheme.error;
    } else {
      foreground = colorScheme.onSurface;
    }
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 50,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: <Widget>[
              if (entry.icon case final icon?)
                Icon(
                  icon,
                  size: 18,
                  color: entry.destructive && enabled
                      ? colorScheme.error
                      : enabled
                      ? colorScheme.onSurfaceVariant
                      : colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  entry.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.3,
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
