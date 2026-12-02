// ignore_for_file: file_names

import 'dart:async';
import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:operit2/l10n/generated/app_localizations.dart';
import 'package:operit_ui/operit_ui.dart' show OperitPalette;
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

  /// Positions the route menu in its owning Navigator overlay coordinates.
  Future<void> _showContextMenu() async {
    _cancelLongPress();
    final position = _menuPosition;
    if (position == null) {
      return;
    }
    final overlay =
        Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
    final localPosition = overlay.globalToLocal(position);
    final rect = RelativeRect.fromRect(
      localPosition & const Size(1, 1),
      Offset.zero & overlay.size,
    );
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
    final palette = OperitPalette.of(context);
    final action = await showMenu<_MessageMenuSelection>(
      context: context,
      position: rect,
      constraints: const BoxConstraints(minWidth: 190, maxWidth: 224),
      color: palette.surface,
      elevation: 10,
      shadowColor: palette.shadow.withValues(alpha: 0.5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: palette.line.withValues(alpha: 0.7),
          width: 0.8,
        ),
      ),
      popUpAnimationStyle: AnimationStyle.noAnimation,
      items: _menuItems(context, toolPkgItems),
    );
    if (!mounted || action == null) {
      return;
    }
    await _handleAction(action);
  }

  @override
  void dispose() {
    _cancelLongPress();
    super.dispose();
  }

  /// Builds built-in and ToolPkg context-menu entries for the selected message.
  List<PopupMenuEntry<_MessageMenuSelection>> _menuItems(
    BuildContext context,
    List<core_proxy.ToolPkgChatMessageMenuItem> toolPkgItems,
  ) {
    final message = widget.message;
    final isHidden = message.isHiddenUserPlaceholder;
    final items = <PopupMenuEntry<_MessageMenuSelection>>[
      if (!isHidden)
        _menuItem(
          value: _MessageMenuAction.copy,
          icon: OperitIcons.content_copy_outlined,
          label: '复制消息',
        ),
    ];
    final l10n = AppLocalizations.of(context);
    items.add(
      _menuItem(
        value: _MessageMenuAction.favorite,
        icon: message.isFavorite
            ? OperitIcons.star_rounded
            : OperitIcons.star_outline_rounded,
        label: message.isFavorite
            ? (l10n?.messageLocatorRemoveFavorite ?? '取消收藏')
            : (l10n?.messageLocatorAddFavorite ?? '收藏消息'),
      ),
    );
    if (message.sender == 'user') {
      items.addAll(<PopupMenuEntry<_MessageMenuSelection>>[
        if (!isHidden)
          _menuItem(
            value: _MessageMenuAction.editAndResend,
            icon: OperitIcons.edit_outlined,
            label: '编辑并重发',
          ),
        _menuItem(
          value: _MessageMenuAction.rollback,
          icon: OperitIcons.delete_sweep_outlined,
          label: '回滚到此处',
        ),
      ]);
    }
    if (message.sender == 'ai') {
      items.addAll(<PopupMenuEntry<_MessageMenuSelection>>[
        _menuItem(
          value: _MessageMenuAction.regenerate,
          icon: OperitIcons.refresh_rounded,
          label: '重新生成',
          enabled: !widget.isChatBusy && widget.onRegenerateMessage != null,
        ),
        _menuItem(
          value: _MessageMenuAction.modifyMemory,
          icon: OperitIcons.psychology_outlined,
          label: '修改记忆',
        ),
        _menuItem(
          value: _MessageMenuAction.playVoice,
          icon: OperitIcons.volume_up_outlined,
          label: '生成/播放语音',
        ),
      ]);
      if (message.variantCount > 1) {
        items.add(
          _menuItem(
            value: _MessageMenuAction.deleteVariant,
            icon: OperitIcons.delete_outline_rounded,
            label: '删除当前变体',
          ),
        );
      }
    }
    items.addAll(<PopupMenuEntry<_MessageMenuSelection>>[
      _menuItem(
        value: _MessageMenuAction.delete,
        icon: OperitIcons.delete_outline_rounded,
        label: '删除',
      ),
    ]);
    if (message.sender == 'ai') {
      items.add(
        _menuItem(
          value: _MessageMenuAction.reply,
          icon: OperitIcons.reply_rounded,
          label: '回复',
        ),
      );
    }
    items.addAll(<PopupMenuEntry<_MessageMenuSelection>>[
      _menuItem(
        value: _MessageMenuAction.insertSummary,
        icon: OperitIcons.summarize_outlined,
        label: '插入总结',
      ),
      _menuItem(
        value: _MessageMenuAction.createBranch,
        icon: OperitIcons.alt_route_rounded,
        label: '创建分支',
      ),
      _menuItem(
        value: _MessageMenuAction.info,
        icon: OperitIcons.info_outline_rounded,
        label: '信息',
      ),
      _menuItem(
        value: _MessageMenuAction.multiSelect,
        icon: OperitIcons.checklist_rounded,
        label: '多选',
      ),
    ]);
    if (!isHidden && toolPkgItems.isNotEmpty) {
      items.add(const PopupMenuDivider());
      items.addAll(
        toolPkgItems.map(
          (item) => PopupMenuItem<_MessageMenuSelection>(
            value: _MessageMenuSelection.toolPkg(item),
            height: 34,
            child: Row(
              children: <Widget>[
                if (item.icon != null)
                  Icon(
                    MaterialIconNameResolver.resolve(item.icon!),
                    size: 16,
                    color: OperitPalette.of(context).ink3,
                  ),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    item.title,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.3,
                      color: OperitPalette.of(context).ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return items;
  }

  /// Builds one built-in context-menu entry.
  PopupMenuItem<_MessageMenuSelection> _menuItem({
    required _MessageMenuAction value,
    required IconData icon,
    required String label,
    bool enabled = true,
  }) {
    final palette = OperitPalette.of(context);
    return PopupMenuItem<_MessageMenuSelection>(
      value: _MessageMenuSelection.builtIn(value),
      enabled: enabled,
      height: 34,
      child: Row(
        children: <Widget>[
          Icon(
            icon,
            size: 16,
            color: enabled ? palette.ink3 : palette.ink3.withValues(alpha: 0.5),
          ),
          const SizedBox(width: 11),
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.3,
              color: enabled ? palette.ink : palette.ink.withValues(alpha: 0.4),
            ),
          ),
        ],
      ),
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

  Future<bool> _confirm(String title, String message) async {
    final l10n = AppLocalizations.of(context);
    final anchor = _menuPosition;
    final result = await showOperitDialog<bool>(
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
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 12, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      message,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontSize: 12.5,
                        height: 1.5,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: <Widget>[
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(false),
                          child: Text(l10n?.cancel ?? '取消'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(true),
                          style: TextButton.styleFrom(
                            foregroundColor: Theme.of(
                              context,
                            ).colorScheme.error,
                          ),
                          child: Text(l10n?.delete ?? '删除'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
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
