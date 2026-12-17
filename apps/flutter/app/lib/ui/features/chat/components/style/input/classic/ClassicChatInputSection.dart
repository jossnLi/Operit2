// ignore_for_file: file_names

import 'dart:async';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:operit_ui/operit_ui.dart';

import '../../../../../../../core/proxy/generated/CoreProxyModels.g.dart'
    as core_proxy;
import '../../../../../../../l10n/generated/app_localizations.dart';
import '../../../../../../common/ThinkingLevelText.dart';
import '../../../../../../common/components/OperitDialog.dart';
import '../../../../../../common/contributions/ToolPkgChatUiCatalog.dart';
import '../../../../../../theme/OperitTheme.dart';
import '../../../../../packages/utils/PackageDisplayUtils.dart';
import '../../../../../settings/model/ProviderLogo.dart';
import '../../../../viewmodel/ChatViewModel.dart';
import '../../../ChatLayoutMetrics.dart';
import '../agent/AgentInputMenuPopup.dart';
import '../agent/AgentModelSelectorPopup.dart';
import '../common/ChatAttachmentImagePreview.dart';
import '../common/ChatAttachmentMenuPopup.dart' show ChatAttachmentCompletion;
import '../common/ChatAttachmentSheet.dart';
import '../common/ChatComposerSendActionMenu.dart';
import '../common/ChatComposerSlotHost.dart';
import '../common/ChatInputEnterShortcuts.dart';
import '../common/ChatMentionSuggestionPopup.dart';
import '../common/ChatPendingMessageQueuePanel.dart';
import '../common/ChatPastedImageHandler.dart';
import '../common/InputProcessingStatusLane.dart';
import '../common/PendingQueueMessageItem.dart';

class ClassicChatInputSection extends StatefulWidget {
  const ClassicChatInputSection({
    super.key,
    this.hintSuffix = '',
    this.hostMissing = false,
    required this.controller,
    required this.focusNode,
    required this.isLoading,
    required this.inputState,
    this.mentionSuggestionPanel,
    required this.viewModel,
    required this.currentChatId,
    required this.onSendMessage,
    required this.onQueueMessage,
    this.onGuideMessage,
    this.onInterruptAndSendMessage,
    required this.onCancelMessage,
    required this.isSpeechRecording,
    required this.isSpeechTranscribing,
    required this.onSpeechInput,
    this.pendingQueueMessages = const <PendingQueueMessageItem>[],
    this.isPendingQueueExpanded = true,
    this.onPendingQueueExpandedChange,
    this.onDeletePendingQueueMessage,
    this.onEditPendingQueueMessage,
    this.onSendPendingQueueMessage,
    this.onGuidePendingQueueMessage,
    this.attachments = const <AttachmentInfo>[],
    this.onRemoveAttachment,
    this.onPreviewAttachment,
    this.onAttachImage,
    this.onTakePhoto,
    this.onPluginAttachment,
    this.onAttachFile,
    this.onAttachFiles,
    this.onPasteImages,
    this.onAttachScreenContent,
    this.onAttachNotifications,
    this.onAttachLocation,
    this.onAttachPackage,
  });

  final String hintSuffix;
  final bool hostMissing;
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isLoading;
  final core_proxy.InputProcessingState inputState;
  final Widget? mentionSuggestionPanel;
  final ChatViewModel viewModel;
  final String? currentChatId;
  final VoidCallback onSendMessage;
  final VoidCallback onQueueMessage;
  final VoidCallback? onGuideMessage;
  final VoidCallback? onInterruptAndSendMessage;
  final VoidCallback onCancelMessage;
  final bool isSpeechRecording;
  final bool isSpeechTranscribing;
  final VoidCallback onSpeechInput;
  final List<PendingQueueMessageItem> pendingQueueMessages;
  final bool isPendingQueueExpanded;
  final ValueChanged<bool>? onPendingQueueExpandedChange;
  final ValueChanged<int>? onDeletePendingQueueMessage;
  final ValueChanged<int>? onEditPendingQueueMessage;
  final ValueChanged<int>? onSendPendingQueueMessage;
  final ValueChanged<int>? onGuidePendingQueueMessage;
  final List<AttachmentInfo> attachments;
  final ValueChanged<String>? onRemoveAttachment;
  final ValueChanged<AttachmentInfo>? onPreviewAttachment;
  final VoidCallback? onAttachImage;
  final VoidCallback? onTakePhoto;
  final ChatAttachmentCompletion? onPluginAttachment;
  final VoidCallback? onAttachFile;
  final ValueChanged<List<String>>? onAttachFiles;
  final ValueChanged<List<PastedImageAttachmentPayload>>? onPasteImages;
  final VoidCallback? onAttachScreenContent;
  final VoidCallback? onAttachNotifications;
  final VoidCallback? onAttachLocation;
  final ValueChanged<String>? onAttachPackage;

  /// Creates the mutable state for the classic input section.
  @override
  State<ClassicChatInputSection> createState() =>
      _ClassicChatInputSectionState();
}

class _ClassicChatInputSectionState extends State<ClassicChatInputSection>
    with WidgetsBindingObserver {
  final GlobalKey _inputMenuPopupTargetKey = GlobalKey();
  final GlobalKey _attachmentPopupTargetKey = GlobalKey();
  int _inputMenuContextGeneration = 0;
  int _modelSummaryGeneration = 0;
  bool _attachmentSheetOpen = false;
  bool _controlSheetOpen = false;
  bool _draggingFiles = false;
  bool _inputExpanded = false;
  String _modelLabel = '';
  String _providerId = '';
  String _providerTypeId = '';
  String _providerName = '';
  core_proxy.ThinkingLevel? _thinkingLevel;

  /// Starts input listeners and observes viewport metric changes.
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller.addListener(_handleInputChanged);
    unawaited(_refreshModelSummary());
  }

  /// Rebinds input listeners and expires menu requests when their chat changes.
  @override
  void didUpdateWidget(covariant ClassicChatInputSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentChatId != widget.currentChatId ||
        oldWidget.viewModel != widget.viewModel) {
      _inputMenuContextGeneration++;
      unawaited(_refreshModelSummary());
    }
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleInputChanged);
      widget.controller.addListener(_handleInputChanged);
    }
  }

  Future<void> _refreshModelSummary() async {
    final generation = ++_modelSummaryGeneration;
    try {
      final clients = widget.viewModel.clients;
      unawaited(
        ProviderCustomIconStore.instance.ensureLoaded(
          runtimeStorage: clients.repositoryRuntimeStorageRepository,
        ),
      );
      final selection = await ToolPkgChatUiCatalog(
        clients: clients,
      ).loadModelSelection(chatId: widget.currentChatId);
      if (!mounted || generation != _modelSummaryGeneration) return;
      final binding = selection.singleBinding;
      core_proxy.ProviderProfile? boundProvider;
      if (binding != null) {
        try {
          final profiles = await clients.preferencesModelConfigManager
              .getProviderProfiles();
          for (final provider in profiles) {
            if (provider.id == binding.providerId) {
              boundProvider = provider;
              break;
            }
          }
        } catch (_) {}
      }
      core_proxy.ThinkingLevel? effort;
      if (binding != null) {
        try {
          final thinking = await clients.preferencesModelConfigManager
              .getThinkingSettingsForModel(
                providerId: binding.providerId,
                modelId: binding.modelId,
              );
          effort = thinking.current ?? thinking.levels.firstOrNull?.level;
          if (effort == null && thinkingAlwaysOn(thinking.spec)) {
            effort = core_proxy.ThinkingLevel.enabled;
          }
        } catch (_) {}
      }
      if (!mounted || generation != _modelSummaryGeneration) return;
      setState(() {
        _modelLabel = selection.label;
        _providerId = binding?.providerId ?? '';
        _providerTypeId = boundProvider?.providerTypeId ?? '';
        _providerName = boundProvider?.name ?? '';
        _thinkingLevel = effort;
      });
    } catch (_) {
      // Keep classic composer functional even when minimal test bridges omit RPCs.
    }
  }

  /// Refreshes action button state after text changes.
  void _handleInputChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  /// Rebuilds open popups after the viewport finishes relayout.
  @override
  void didChangeMetrics() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _markOpenPopupsForBuild();
    });
  }

  /// Invalidates the placement of every open input popup.
  void _markOpenPopupsForBuild() {}

  /// Toggles the input height while preserving the active draft and focus.
  void _toggleInputExpansion() {
    final nextExpanded = !_inputExpanded;
    setState(() {
      _inputExpanded = nextExpanded;
    });
    widget.focusNode.requestFocus();
  }

  /// Opens the bottom sheet for classic model & chat controls.
  Future<void> _toggleInputMenuPopup() async {
    if (_controlSheetOpen) return;
    final viewModel = widget.viewModel;
    final chatId = widget.currentChatId;
    final generation = ++_inputMenuContextGeneration;

    bool isChatContextCurrent() =>
        mounted &&
        generation == _inputMenuContextGeneration &&
        widget.viewModel == viewModel &&
        widget.currentChatId == chatId;

    setState(() => _controlSheetOpen = true);
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (sheetContext) => _ClassicControlSheet(
          onClose: () => Navigator.of(sheetContext).pop(),
          child: AgentInputMenuPopup(
            viewModel: viewModel,
            currentChatId: chatId,
            onDismiss: () => Navigator.of(sheetContext).pop(),
            isChatContextCurrent: isChatContextCurrent,
            showNativeStatistics: false,
            leadingChildren: <Widget>[
              AgentModelMenuSection(
                viewModel: viewModel,
                currentChatId: chatId,
                onDismiss: () => Navigator.of(sheetContext).pop(),
              ),
              const Divider(height: 1),
            ],
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _controlSheetOpen = false);
        unawaited(_refreshModelSummary());
      } else {
        _controlSheetOpen = false;
      }
    }
  }

  /// Opens the bottom attachment sheet above the classic composer.
  Future<void> _toggleAttachmentPopup() async {
    if (_attachmentSheetOpen) return;
    setState(() => _attachmentSheetOpen = true);
    try {
      await ChatAttachmentSheet.show(
        context,
        onAttachImage: _runAttachmentAction(widget.onAttachImage),
        onTakePhoto: _runAttachmentAction(widget.onTakePhoto),
        onAttachFile: _runAttachmentAction(widget.onAttachFile),
        onAttachScreenContent: _runAttachmentAction(
          widget.onAttachScreenContent,
        ),
        onAttachNotifications: _runAttachmentAction(
          widget.onAttachNotifications,
        ),
        onAttachLocation: _runAttachmentAction(widget.onAttachLocation),
        onAttachPackage: _showAttachmentPackageSelector,
      );
    } finally {
      if (mounted) {
        setState(() => _attachmentSheetOpen = false);
      } else {
        _attachmentSheetOpen = false;
      }
    }
  }

  /// Updates the file drag hover state.
  void _setDraggingFiles(bool dragging) {
    if (_draggingFiles == dragging) {
      return;
    }
    setState(() {
      _draggingFiles = dragging;
    });
  }

  /// Wraps an attachment action so the popup closes after selection.
  VoidCallback? _runAttachmentAction(VoidCallback? action) {
    if (action == null) {
      return null;
    }
    return () => action();
  }

  /// Opens the package selector dialog for package attachments.
  Future<void> _showAttachmentPackageSelector() async {
    final packageName = await showOperitDialog<String>(
      context: context,
      builder: (context) {
        return _ClassicAttachmentPackageSelectorDialog(
          viewModel: widget.viewModel,
        );
      },
    );
    if (packageName == null || packageName.trim().isEmpty) {
      return;
    }
    widget.onAttachPackage?.call(packageName);
  }

  /// Releases listeners, viewport observation, and open popup entries.
  @override
  void dispose() {
    _inputMenuContextGeneration++;
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.removeListener(_handleInputChanged);
    super.dispose();
  }

  /// Builds the classic chat input section.
  @override
  Widget build(BuildContext context) {
    final snapshot = OperitTheme.of(context).themePreferenceSnapshot;
    final processing = widget.isLoading || widget.inputState.isProcessing;
    final hasDraftText = widget.controller.text.trim().isNotEmpty;
    final canSendMessage = hasDraftText || widget.attachments.isNotEmpty;
    final showCancelAction = processing && !hasDraftText;
    final showQueueAction = processing && hasDraftText;
    return Material(
      color: Colors.transparent,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: snapshot.bubbleWideLayoutEnabled
                ? chatWideContentMaxWidth
                : chatContentMaxWidth,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (widget.currentChatId != null)
                ChatComposerSlotHost(
                  viewModel: widget.viewModel,
                  chatId: widget.currentChatId!,
                  isProcessing: processing,
                  pendingQueueCount: widget.pendingQueueMessages.length,
                ),
              if (widget.pendingQueueMessages.isNotEmpty)
                ChatPendingMessageQueuePanel(
                  queuedMessages: widget.pendingQueueMessages,
                  expanded: widget.isPendingQueueExpanded,
                  onExpandedChange: widget.onPendingQueueExpandedChange,
                  onDeleteMessage: widget.onDeletePendingQueueMessage,
                  onEditMessage: widget.onEditPendingQueueMessage,
                  onSendMessage: widget.onSendPendingQueueMessage,
                  onGuideMessage: widget.onGuidePendingQueueMessage,
                  canGuide: processing,
                ),
              ChatMentionSuggestionPopup(
                panel: widget.mentionSuggestionPanel,
                child: ThemeComposerCard(
                  inputStyle: ThemePreferenceDefaults.INPUT_STYLE_CLASSIC,
                  floating: snapshot.chatInputFloating,
                  attachTop:
                      widget.pendingQueueMessages.isNotEmpty &&
                      widget.isPendingQueueExpanded,
                  focusNode: widget.focusNode,
                  transparentSurface: snapshot.transparentSurfaceEnabled,
                  backgroundColor: snapshot.inputBackgroundColor != null
                      ? Color(snapshot.inputBackgroundColor!)
                      : null,
                  roundedCorners: snapshot.inputRoundedCornersEnabled,
                  imageStyle: buildThemeInputImageStyle(snapshot),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      if (widget.attachments.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: _ClassicAttachmentStrip(
                            attachments: widget.attachments,
                            onRemoveAttachment: widget.onRemoveAttachment,
                            onPreviewAttachment: widget.onPreviewAttachment,
                          ),
                        ),
                      _ClassicInputBody(
                        hintSuffix: widget.hintSuffix,
                        controller: widget.controller,
                        focusNode: widget.focusNode,
                        inputState: widget.inputState,
                        settingsKey: _inputMenuPopupTargetKey,
                        attachmentKey: _attachmentPopupTargetKey,
                        modelLabel: _modelLabel,
                        providerId: _providerId,
                        providerTypeId: _providerTypeId,
                        providerName: _providerName,
                        thinkingLevel: _thinkingLevel,
                        attachmentOpen: _attachmentSheetOpen,
                        processing: processing,
                        hasDraftText: hasDraftText,
                        canSendMessage: canSendMessage,
                        showCancelAction: showCancelAction,
                        showQueueAction: showQueueAction,
                        hostMissing: widget.hostMissing,
                        onSendMessage: widget.onSendMessage,
                        onQueueMessage: widget.onQueueMessage,
                        onGuideMessage: widget.onGuideMessage,
                        onInterruptAndSendMessage:
                            widget.onInterruptAndSendMessage,
                        onCancelMessage: widget.onCancelMessage,
                        isSpeechRecording: widget.isSpeechRecording,
                        isSpeechTranscribing: widget.isSpeechTranscribing,
                        onSpeechInput: widget.onSpeechInput,
                        inputExpanded: _inputExpanded,
                        onToggleInputExpansion: _toggleInputExpansion,
                        onAttachFiles: widget.onAttachFiles,
                        onPasteImages: widget.onPasteImages,
                        draggingFiles: _draggingFiles,
                        onDraggingFilesChanged: _setDraggingFiles,
                        onSettings: _toggleInputMenuPopup,
                        onAttach: _toggleAttachmentPopup,
                      ),
                    ],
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

class _ClassicInputBody extends StatelessWidget {
  const _ClassicInputBody({
    required this.hintSuffix,
    required this.controller,
    required this.focusNode,
    required this.inputState,
    required this.settingsKey,
    required this.attachmentKey,
    required this.modelLabel,
    required this.providerId,
    required this.providerTypeId,
    required this.providerName,
    required this.thinkingLevel,
    required this.attachmentOpen,
    required this.processing,
    required this.hasDraftText,
    required this.canSendMessage,
    required this.showCancelAction,
    required this.showQueueAction,
    required this.hostMissing,
    required this.onSendMessage,
    required this.onQueueMessage,
    this.onGuideMessage,
    this.onInterruptAndSendMessage,
    required this.onCancelMessage,
    required this.isSpeechRecording,
    required this.isSpeechTranscribing,
    required this.onSpeechInput,
    required this.inputExpanded,
    required this.onToggleInputExpansion,
    required this.onAttachFiles,
    required this.onPasteImages,
    required this.draggingFiles,
    required this.onDraggingFilesChanged,
    required this.onSettings,
    required this.onAttach,
  });

  final String hintSuffix;
  final TextEditingController controller;
  final FocusNode focusNode;
  final core_proxy.InputProcessingState inputState;
  final GlobalKey settingsKey;
  final GlobalKey attachmentKey;
  final String modelLabel;
  final String providerId;
  final String providerTypeId;
  final String providerName;
  final core_proxy.ThinkingLevel? thinkingLevel;
  final bool attachmentOpen;
  final bool processing;
  final bool hasDraftText;
  final bool canSendMessage;
  final bool showCancelAction;
  final bool showQueueAction;
  final bool hostMissing;
  final VoidCallback onSendMessage;
  final VoidCallback onQueueMessage;
  final VoidCallback? onGuideMessage;
  final VoidCallback? onInterruptAndSendMessage;
  final VoidCallback onCancelMessage;
  final bool isSpeechRecording;
  final bool isSpeechTranscribing;
  final VoidCallback onSpeechInput;
  final bool inputExpanded;
  final VoidCallback onToggleInputExpansion;
  final ValueChanged<List<String>>? onAttachFiles;
  final ValueChanged<List<PastedImageAttachmentPayload>>? onPasteImages;
  final bool draggingFiles;
  final ValueChanged<bool> onDraggingFilesChanged;
  final VoidCallback onSettings;
  final VoidCallback? onAttach;

  /// Builds the traditional text field and action buttons.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final showMissingHost =
        hostMissing &&
        !showCancelAction &&
        !showQueueAction &&
        !isSpeechRecording &&
        !isSpeechTranscribing;
    final inputContent = ThemeClassicComposerBody(
      inputExpanded: inputExpanded,
      actionWidth:
          showQueueAction &&
              onGuideMessage != null &&
              onInterruptAndSendMessage != null
          ? 66
          : 36,
      editor: ChatInputEnterShortcuts(
        controller: controller,
        inputExpanded: inputExpanded,
        canSendMessage: canSendMessage,
        onSendMessage: onSendMessage,
        child: ChatPastedImageHandler(
          focusNode: focusNode,
          enabled: !isSpeechRecording && !isSpeechTranscribing,
          onPasteImages: onPasteImages,
          child: ThemeClassicComposerTextEditor(
            controller: controller,
            focusNode: focusNode,
            hintText: '${l10n.askOperitHint}$hintSuffix',
            inputExpanded: inputExpanded,
            readOnly: isSpeechRecording || isSpeechTranscribing,
            hasDraftText: hasDraftText,
            transparentSurface: OperitTheme.of(
              context,
            ).themePreferenceSnapshot.transparentSurfaceEnabled,
            onToggleExpansion: onToggleInputExpansion,
            expandTooltip: l10n.expandInput,
            collapseTooltip: l10n.collapseInput,
          ),
        ),
      ),
      modelSelector: KeyedSubtree(
        key: settingsKey,
        child: _ClassicControlPill(
          modelLabel: modelLabel,
          providerId: providerId,
          providerTypeId: providerTypeId,
          providerName: providerName,
          thinkingLevel: thinkingLevel,
          onTap: onSettings,
        ),
      ),
      attachment: KeyedSubtree(
        key: attachmentKey,
        child: _ClassicIconTapTarget(
          icon: OperitIcons.add_rounded,
          color: attachmentOpen
              ? colorScheme.onSurface
              : colorScheme.onSurfaceVariant.withValues(alpha: 0.9),
          onTap: onAttach,
          imageAsset: OperitTheme.of(
            context,
          ).themePreferenceSnapshot.inputAttachmentAsset,
          imageSize: OperitTheme.of(
            context,
          ).themePreferenceSnapshot.inputAttachmentAssetSize,
          size: 20,
          targetSize: 32,
          tooltip: l10n.addAttachment,
        ),
      ),
      action: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (showQueueAction &&
              onGuideMessage != null &&
              onInterruptAndSendMessage != null)
            ChatComposerSendActionMenu(
              onAction: (action) {
                if (action == ChatComposerSendAction.queue) {
                  onQueueMessage();
                } else if (action == ChatComposerSendAction.guide) {
                  onGuideMessage!();
                } else {
                  onInterruptAndSendMessage!();
                }
              },
            ),
          _ClassicActionButton(
            key: const ValueKey<String>('chat.send'),
            imageAsset: showMissingHost
                ? null
                : resolveThemeInputActionAsset(
                    OperitTheme.of(context).themePreferenceSnapshot,
                    isStop: isSpeechRecording || showCancelAction,
                    isSend: showQueueAction || canSendMessage,
                  ),
            imageSize: showMissingHost
                ? null
                : resolveThemeInputActionAssetSize(
                    OperitTheme.of(context).themePreferenceSnapshot,
                    isStop: isSpeechRecording || showCancelAction,
                    isSend: showQueueAction || canSendMessage,
                  ),
            processing: processing || isSpeechTranscribing,
            progress: isSpeechTranscribing
                ? null
                : _classicProgressFor(inputState),
            background: isSpeechRecording
                ? colorScheme.error
                : _classicActionBackground(
                    colorScheme,
                    showCancelAction: showCancelAction,
                    showQueueAction: showQueueAction,
                    canSend: canSendMessage,
                  ),
            foreground: isSpeechRecording
                ? colorScheme.onError
                : _classicActionForeground(
                    colorScheme,
                    showCancelAction: showCancelAction,
                    showQueueAction: showQueueAction,
                    canSend: canSendMessage,
                  ),
            icon: isSpeechRecording
                ? OperitIcons.stop_rounded
                : isSpeechTranscribing
                ? OperitIcons.graphic_eq_rounded
                : showMissingHost
                ? OperitIcons.device_unknown_rounded
                : _classicActionIcon(
                    showCancelAction: showCancelAction,
                    showQueueAction: showQueueAction,
                    canSend: canSendMessage,
                  ),
            tooltip: isSpeechRecording
                ? '停止录音'
                : isSpeechTranscribing
                ? '正在识别'
                : showCancelAction
                ? l10n.cancel
                : showQueueAction
                ? l10n.chatQueueAddMessage
                : showMissingHost
                ? l10n.chatRouteClaimHostPrompt
                : (canSendMessage ? l10n.send : ''),
            onPressed: isSpeechTranscribing
                ? null
                : () {
                    if (showCancelAction) {
                      onCancelMessage();
                    } else if (showQueueAction) {
                      onQueueMessage();
                    } else if (showMissingHost || canSendMessage) {
                      onSendMessage();
                    } else {
                      onSpeechInput();
                    }
                  },
          ),
        ],
      ),
    );
    return DropTarget(
      enable: onAttachFiles != null,
      onDragEntered: (_) => onDraggingFilesChanged(true),
      onDragExited: (_) => onDraggingFilesChanged(false),
      onDragDone: (details) {
        onDraggingFilesChanged(false);
        final paths = details.files.map((file) => file.path).toList();
        onAttachFiles?.call(paths);
      },
      child: Stack(
        children: <Widget>[
          inputContent,
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: draggingFiles ? 1 : 0,
                duration: const Duration(milliseconds: 120),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colorScheme.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: colorScheme.primary.withValues(alpha: 0.55),
                      width: 1.4,
                    ),
                  ),
                  child: Center(
                    child: Icon(
                      OperitIcons.attach_file_rounded,
                      color: colorScheme.primary.withValues(alpha: 0.9),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ClassicControlPill extends StatelessWidget {
  const _ClassicControlPill({
    required this.modelLabel,
    required this.providerId,
    required this.providerTypeId,
    required this.providerName,
    required this.thinkingLevel,
    required this.onTap,
  });

  final String modelLabel;
  final String providerId;
  final String providerTypeId;
  final String providerName;
  final core_proxy.ThinkingLevel? thinkingLevel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = OperitPalette.of(context);
    final hasModel = modelLabel.trim().isNotEmpty;
    final effort = thinkingLevel;
    return Material(
      color: colorScheme.onSurface.withValues(alpha: 0.055),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          height: 32,
          constraints: const BoxConstraints(maxWidth: 215),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (hasModel)
                ProviderLogo(
                  providerId: providerId.isNotEmpty ? providerId : null,
                  providerTypeId: providerTypeId,
                  fallbackName: providerName.isNotEmpty
                      ? providerName
                      : modelLabel,
                  size: 16,
                  cornerRadius: 4.5,
                  showBackdrop: false,
                  preserveBrandColor: true,
                )
              else
                Icon(
                  OperitIcons.tune_outlined,
                  size: 15,
                  color: palette.ink2,
                ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  hasModel ? modelLabel : '对话控制',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: palette.ink,
                    height: 1.0,
                  ),
                ),
              ),
              if (effort != null) ...<Widget>[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5.5,
                    vertical: 2.5,
                  ),
                  decoration: BoxDecoration(
                    color: effort == core_proxy.ThinkingLevel.off
                        ? colorScheme.onSurfaceVariant.withValues(alpha: 0.09)
                        : const Color(0xFF3B82F6).withValues(alpha: 0.11),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    thinkingLevelName(effort),
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 10.5,
                      height: 1.0,
                      fontWeight: FontWeight.w600,
                      color: effort == core_proxy.ThinkingLevel.off
                          ? colorScheme.onSurfaceVariant
                          : const Color(0xFF3B82F6),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ClassicControlSheet extends StatelessWidget {
  const _ClassicControlSheet({required this.onClose, required this.child});

  final VoidCallback onClose;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.78,
      ),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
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
              padding: const EdgeInsets.fromLTRB(20, 6, 8, 4),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '对话与模型控制',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: palette.ink,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: onClose,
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
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                child: child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ClassicAttachmentPackageSelectorDialog extends StatefulWidget {
  const _ClassicAttachmentPackageSelectorDialog({required this.viewModel});

  final ChatViewModel viewModel;

  /// Creates the mutable state for the package selector dialog.
  @override
  State<_ClassicAttachmentPackageSelectorDialog> createState() =>
      _ClassicAttachmentPackageSelectorDialogState();
}

class _ClassicAttachmentPackageSelectorDialogState
    extends State<_ClassicAttachmentPackageSelectorDialog> {
  late final Future<List<_ClassicAttachmentPackageOption>> _future =
      _loadClassicAttachmentPackageOptions(widget.viewModel);

  /// Builds the package selector dialog.
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    return OperitDialogScaffold(
      title: l10n.attachmentPackageSelectTitle,
      maxWidth: 480,
      showCloseButton: true,
      actions: <Widget>[
        OperitDialogButton(
          label: l10n.cancel,
          onTap: () => Navigator.of(context).pop(),
        ),
      ],
      child: SizedBox(
        width: 420,
        child: FutureBuilder<List<_ClassicAttachmentPackageOption>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              Error.throwWithStackTrace(snapshot.error!, snapshot.stackTrace!);
            }
            if (snapshot.connectionState != ConnectionState.done) {
              return const SizedBox(
                height: 120,
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final options = snapshot.requireData;
            if (options.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  l10n.attachmentPackageEmpty,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              );
            }
            return ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 400),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: options.length,
                itemBuilder: (context, index) {
                  final option = options[index];
                  return _ClassicAttachmentPackageOptionTile(
                    option: option,
                    onTap: () => Navigator.of(context).pop(option.packageName),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

enum _ClassicAttachmentPackageKind { package, skill, mcp }

class _ClassicAttachmentPackageOption {
  const _ClassicAttachmentPackageOption({
    required this.packageName,
    required this.title,
    required this.description,
    required this.kind,
  });

  final String packageName;
  final String title;
  final String description;
  final _ClassicAttachmentPackageKind kind;
}

class _ClassicAttachmentPackageOptionTile extends StatelessWidget {
  const _ClassicAttachmentPackageOptionTile({
    required this.option,
    required this.onTap,
  });

  final _ClassicAttachmentPackageOption option;
  final VoidCallback onTap;

  /// Builds one package option tile.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          child: Row(
            children: <Widget>[
              OperitSemanticIcon(
                OperitIcons.extension_outlined,
                tone: OperitIconTone.accent,
                size: OperitIconSizes.list,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      option.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurface,
                      ),
                    ),
                    Text(
                      _classicAttachmentPackageSubtitle(
                        AppLocalizations.of(context)!,
                        option,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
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

class _ClassicAttachmentStrip extends StatelessWidget {
  const _ClassicAttachmentStrip({
    required this.attachments,
    required this.onRemoveAttachment,
    required this.onPreviewAttachment,
  });

  final List<AttachmentInfo> attachments;
  final ValueChanged<String>? onRemoveAttachment;
  final ValueChanged<AttachmentInfo>? onPreviewAttachment;

  /// Builds the horizontal attachment chip strip.
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final hasImageAttachment = attachments.any(
      (attachment) => _classicIsAttachmentImage(attachment.mimeType),
    );
    return SizedBox(
      height: hasImageAttachment ? 58 : 32,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: attachments.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (context, index) {
          final attachment = attachments[index];
          return _ClassicAttachmentChip(
            attachment: attachment,
            colorScheme: colorScheme,
            onRemoveAttachment: onRemoveAttachment,
            onPreviewAttachment: onPreviewAttachment,
          );
        },
      ),
    );
  }
}

class _ClassicAttachmentChip extends StatelessWidget {
  const _ClassicAttachmentChip({
    required this.attachment,
    required this.colorScheme,
    required this.onRemoveAttachment,
    required this.onPreviewAttachment,
  });

  final AttachmentInfo attachment;
  final ColorScheme colorScheme;
  final ValueChanged<String>? onRemoveAttachment;
  final ValueChanged<AttachmentInfo>? onPreviewAttachment;

  /// Builds one attachment chip.
  @override
  Widget build(BuildContext context) {
    if (_classicIsAttachmentImage(attachment.mimeType)) {
      return Tooltip(
        message: attachment.fileName,
        child: SizedBox(
          width: 52,
          height: 52,
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: Material(
                  color: OperitPalette.of(context).ink.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(12),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: onPreviewAttachment == null
                        ? null
                        : () => onPreviewAttachment!(attachment),
                    child: ChatAttachmentImagePreview(
                      attachmentPath: attachment.filePath,
                      fileName: attachment.fileName,
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 3,
                right: 3,
                child: _ClassicAttachmentImageRemoveButton(
                  tooltip: AppLocalizations.of(context)!.close,
                  onTap: onRemoveAttachment == null
                      ? null
                      : () => onRemoveAttachment!(attachment.filePath),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Tooltip(
      message: attachment.fileName,
      child: Material(
        color: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(13),
          side: BorderSide(color: OperitPalette.of(context).line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPreviewAttachment == null
              ? null
              : () => onPreviewAttachment!(attachment),
          child: SizedBox(
            height: 26,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Icon(
                    _classicAttachmentIcon(attachment.mimeType),
                    size: 14,
                    color: OperitPalette.of(context).ink3,
                  ),
                ),
                const SizedBox(width: 4),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 80),
                  child: Text(
                    attachment.fileName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurface,
                    ),
                  ),
                ),
                _ClassicAttachmentRemoveButton(
                  tooltip: AppLocalizations.of(context)!.close,
                  color: colorScheme.onSurfaceVariant,
                  onTap: onRemoveAttachment == null
                      ? null
                      : () => onRemoveAttachment!(attachment.filePath),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ClassicAttachmentRemoveButton extends StatelessWidget {
  const _ClassicAttachmentRemoveButton({
    required this.tooltip,
    required this.color,
    required this.onTap,
  });

  final String tooltip;
  final Color color;
  final VoidCallback? onTap;

  /// Builds the remove button inside one attachment chip.
  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkResponse(
        onTap: onTap,
        radius: 8,
        containedInkWell: true,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(3, 2, 5, 2),
          child: Icon(OperitIcons.close_rounded, size: 10, color: color),
        ),
      ),
    );
  }
}

class _ClassicAttachmentImageRemoveButton extends StatelessWidget {
  const _ClassicAttachmentImageRemoveButton({
    required this.tooltip,
    required this.onTap,
  });

  final String tooltip;
  final VoidCallback? onTap;

  /// Builds the overlaid remove button for an image attachment preview.
  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.black.withValues(alpha: 0.55),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkResponse(
          onTap: onTap,
          radius: 9,
          containedInkWell: true,
          child: const SizedBox(
            width: 18,
            height: 18,
            child: Icon(
              OperitIcons.close_rounded,
              size: 10,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}

class _ClassicIconTapTarget extends StatelessWidget {
  const _ClassicIconTapTarget({
    required this.icon,
    required this.color,
    required this.onTap,
    required this.tooltip,
    this.imageAsset,
    this.imageSize,
    this.size = 20,
    this.targetSize = 36,
  });

  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  final String tooltip;
  final String? imageAsset;
  final double? imageSize;
  final double size;
  final double targetSize;

  /// Builds a fixed-size icon tap target.
  @override
  Widget build(BuildContext context) {
    return ThemeComposerIconTarget(
      icon: icon,
      color: color,
      onTap: onTap,
      tooltip: tooltip,
      imageAsset: imageAsset,
      imageSize: imageSize,
      size: size,
      targetSize: targetSize,
    );
  }
}

class _ClassicActionButton extends StatelessWidget {
  const _ClassicActionButton({
    super.key,
    required this.processing,
    required this.progress,
    required this.background,
    required this.foreground,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.imageAsset,
    this.imageSize,
  });

  final bool processing;
  final double? progress;
  final Color background;
  final Color foreground;
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final String? imageAsset;
  final double? imageSize;

  /// Builds the classic send, queue, or cancel button.
  @override
  Widget build(BuildContext context) {
    return ThemeComposerActionButton(
      processing: processing,
      progress: progress,
      background: background,
      foreground: foreground,
      icon: icon,
      tooltip: tooltip,
      imageAsset: imageAsset,
      imageSize: imageSize,
      onPressed: onPressed,
      buttonSize: 32,
      contentSize: 32,
      iconSize: 16,
    );
  }
}

/// Chooses an icon for the attachment MIME type.
IconData _classicAttachmentIcon(String mimeType) {
  if (_classicIsAttachmentImage(mimeType)) {
    return OperitIcons.image_outlined;
  }
  return OperitIcons.description_outlined;
}

/// Returns whether one attachment MIME type represents an image.
bool _classicIsAttachmentImage(String mimeType) {
  return mimeType.startsWith('image/');
}

/// Resolves a progress value for the classic action button ring.
double _classicProgressFor(core_proxy.InputProcessingState state) {
  return switch (state.kind) {
    'Processing' => 0.3,
    'Connecting' => 0.6,
    'Summarizing' => summaryStageProgress(state.message),
    'ToolProgress' => state.progress.clamp(0, 1),
    _ => 1,
  };
}

/// Resolves the classic action button background color.
Color _classicActionBackground(
  ColorScheme colorScheme, {
  required bool showCancelAction,
  required bool showQueueAction,
  required bool canSend,
}) {
  if (showCancelAction) {
    return colorScheme.error;
  }
  if (showQueueAction) {
    return colorScheme.tertiary;
  }
  if (canSend) {
    return colorScheme.primary;
  }
  return colorScheme.primary;
}

/// Resolves the classic action button foreground color.
Color _classicActionForeground(
  ColorScheme colorScheme, {
  required bool showCancelAction,
  required bool showQueueAction,
  required bool canSend,
}) {
  if (showCancelAction) {
    return colorScheme.onError;
  }
  if (showQueueAction) {
    return colorScheme.onTertiary;
  }
  return colorScheme.onPrimary;
}

/// Resolves the classic action button icon.
IconData _classicActionIcon({
  required bool showCancelAction,
  required bool showQueueAction,
  required bool canSend,
}) {
  if (showCancelAction) {
    return OperitIcons.close_rounded;
  }
  if (showQueueAction) {
    return OperitIcons.add_rounded;
  }
  if (canSend) {
    return OperitIcons.arrow_upward_rounded;
  }
  return OperitIcons.mic_none_rounded;
}

/// Loads package attachment choices from package, skill, and MCP sources.
Future<List<_ClassicAttachmentPackageOption>>
_loadClassicAttachmentPackageOptions(ChatViewModel viewModel) async {
  final packageManager = viewModel.clients.application.packageManager();
  final skillRepository = viewModel.clients.application.skillRepository();
  final permissionsMcpRuntimeMcpLocalServer =
      viewModel.clients.permissionsMcpRuntimeMcpLocalServer;
  final options = <String, _ClassicAttachmentPackageOption>{};

  final availablePackages = await packageManager.getAvailablePackages();
  final packageEntries = availablePackages.entries.toList()
    ..sort((left, right) => left.key.compareTo(right.key));
  for (final entry in packageEntries) {
    final packageName = entry.key;
    final isContainer = await packageManager.isToolPkgContainer(
      packageName: packageName,
    );
    if (isContainer) {
      continue;
    }
    options.putIfAbsent(
      packageName,
      () => _ClassicAttachmentPackageOption(
        packageName: packageName,
        title: toolPackageDisplayName(entry.value),
        description: localizedText(entry.value.description),
        kind: _ClassicAttachmentPackageKind.package,
      ),
    );
  }

  final skillPackages = await skillRepository.getAiVisibleSkillPackages();
  final skillEntries = skillPackages.entries.toList()
    ..sort((left, right) => left.key.compareTo(right.key));
  for (final entry in skillEntries) {
    options.putIfAbsent(
      entry.key,
      () => _ClassicAttachmentPackageOption(
        packageName: entry.key,
        title: entry.key,
        description: entry.value.description,
        kind: _ClassicAttachmentPackageKind.skill,
      ),
    );
  }

  final mcpServers = await permissionsMcpRuntimeMcpLocalServer
      .getAllMcpServers();
  final mcpMetadata = await permissionsMcpRuntimeMcpLocalServer
      .getAllPluginMetadata();
  final mcpEntries = mcpServers.entries.toList()
    ..sort((left, right) => left.key.compareTo(right.key));
  for (final entry in mcpEntries) {
    final metadata = mcpMetadata[entry.key];
    options.putIfAbsent(
      entry.key,
      () => _ClassicAttachmentPackageOption(
        packageName: entry.key,
        title: _classicMcpPackageTitle(entry.key, metadata),
        description: metadata?.description ?? '',
        kind: _ClassicAttachmentPackageKind.mcp,
      ),
    );
  }

  return options.values.toList(growable: false);
}

/// Resolves the visible MCP package title.
String _classicMcpPackageTitle(
  String serverName,
  core_proxy.PluginMetadata? metadata,
) {
  final title = metadata?.name.trim() ?? '';
  if (title.isEmpty) {
    return serverName;
  }
  return title;
}

/// Builds the subtitle for a package attachment option.
String _classicAttachmentPackageSubtitle(
  AppLocalizations l10n,
  _ClassicAttachmentPackageOption option,
) {
  final typeLabel = switch (option.kind) {
    _ClassicAttachmentPackageKind.package => l10n.attachmentPackageKindPackage,
    _ClassicAttachmentPackageKind.skill => l10n.attachmentPackageKindSkill,
    _ClassicAttachmentPackageKind.mcp => l10n.attachmentPackageKindMcp,
  };
  if (option.description.trim().isEmpty) {
    return typeLabel;
  }
  return '$typeLabel · ${option.description}';
}
