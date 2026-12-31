// ignore_for_file: file_names

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:operit2/core/proxy/generated/CoreProxyModels.g.dart'
    show MessagePartKind;
import 'package:operit2/l10n/generated/app_localizations.dart';
import 'package:operit2/ui/common/icons/operit_icons.dart';
import 'package:operit_ui/operit_ui.dart'
    show
        OperitPalette,
        resolveThemeBubbleMaxWidth,
        themeBubbleAvatarGap,
        themeBubbleAvatarSize;

import '../../../../../common/ChatAvatarImage.dart';
import '../../../../../common/interactions/MessagePressShield.dart';
import '../../../../../common/markdown/MarkdownImageRenderer.dart';
import '../../../../../common/markdown/MarkdownNodeGrouper.dart';
import '../../../../../common/markdown/StreamMarkdownRenderer.dart';
import '../../../../../common/markdown/StreamMarkdownRendererState.dart';
import '../../../../../../data/preferences/UserPreferencesManager.dart';
import '../../../../../theme/OperitTheme.dart';
import '../../MessageContextMenu.dart'
    show cleanMessageContent, showMessageMetricsSheet;
import '../../part/StructuredMessagePartRenderer.dart';
import '../../part/ThinkToolsXmlNodeGrouper.dart';
import '../../part/ToolCallResultMergeRender.dart';
import '../../../viewmodel/ChatViewModel.dart';
import '../MessageHeaderMetadata.dart';
import 'BubbleSurface.dart';
import 'AiTypingIndicator.dart';

class BubbleAiMessageComposable extends StatefulWidget {
  const BubbleAiMessageComposable({
    super.key,
    required this.message,
    required this.backgroundColor,
    required this.textColor,
    this.transparentSurface = false,
    this.bubbleImageStyle,
    this.bubbleRoundedCornersEnabled = true,
    this.bubbleContentPaddingLeft = 14,
    this.bubbleContentPaddingRight = 14,
    this.avatarImagePath,
    this.initialThinkingExpanded = false,
    this.allowExpandedThinkingFullHeight = false,
    this.expandThinkToolsGroups = false,
    this.forceShowThinkingProcess = false,
    this.onLinkClick,
    this.isHidden = false,
    this.enableDialogs = true,
    this.onAvatarLongPressMention,
    this.onIdentityTap,
    this.splitMarkdownContent,
    this.isStreaming = false,
  });

  final ChatUiMessage message;
  final Color backgroundColor;
  final Color textColor;
  final bool transparentSurface;
  final BubbleImageStyle? bubbleImageStyle;
  final bool bubbleRoundedCornersEnabled;
  final double bubbleContentPaddingLeft;
  final double bubbleContentPaddingRight;
  final String? avatarImagePath;
  final bool initialThinkingExpanded;
  final bool allowExpandedThinkingFullHeight;
  final bool expandThinkToolsGroups;
  final bool forceShowThinkingProcess;
  final void Function(String url)? onLinkClick;
  final bool isHidden;
  final bool enableDialogs;
  final void Function(String roleName)? onAvatarLongPressMention;
  final VoidCallback? onIdentityTap;
  final MarkdownContentSplitter? splitMarkdownContent;
  final bool isStreaming;

  @override
  State<BubbleAiMessageComposable> createState() =>
      _BubbleAiMessageComposableState();
}

class _BubbleAiMessageComposableState extends State<BubbleAiMessageComposable> {
  static const Duration _touchHoldDuration = Duration(milliseconds: 1500);

  /// A live reply that produces nothing for this long reports a stall.
  static const Duration _streamIdleAfter = Duration(milliseconds: 1500);
  static const Duration _placeholderFadeOut = Duration(milliseconds: 140);

  late StreamMarkdownRendererState _rendererState;
  late String _renderIdentity;
  bool _isMessageHovered = false;
  bool _isMessageTouched = false;
  bool _liveContentStarted = false;
  bool _placeholderDismissed = false;
  bool _streamAppearsIdle = false;
  Timer? _touchHoldTimer;
  Timer? _placeholderDismissTimer;
  Timer? _streamIdleTimer;

  /// Creates persistent Markdown renderer state for this message widget.
  @override
  void initState() {
    super.initState();
    _renderIdentity = _messageRenderIdentity(widget.message);
    _rendererState = StreamMarkdownRendererState();
  }

  @override
  void dispose() {
    _touchHoldTimer?.cancel();
    _placeholderDismissTimer?.cancel();
    _streamIdleTimer?.cancel();
    super.dispose();
  }

  /// Fades the first-token placeholder out the moment real content paints.
  void _handleLiveContentStarted() {
    if (!mounted || _liveContentStarted) {
      return;
    }
    setState(() {
      _liveContentStarted = true;
    });
    _placeholderDismissTimer?.cancel();
    _placeholderDismissTimer = Timer(_placeholderFadeOut, () {
      if (!mounted) {
        return;
      }
      setState(() {
        _placeholderDismissed = true;
      });
    });
    _armStreamIdleTimer();
  }

  /// Keeps the stall hint away while the stream is still producing content.
  void _handleLiveContentProgress() {
    if (!mounted) {
      return;
    }
    if (_streamAppearsIdle) {
      setState(() {
        _streamAppearsIdle = false;
      });
    }
    _armStreamIdleTimer();
  }

  /// Reports "still working" only after a reply that already showed text stalls.
  void _armStreamIdleTimer() {
    _streamIdleTimer?.cancel();
    if (!_liveContentStarted || !widget.isStreaming) {
      return;
    }
    _streamIdleTimer = Timer(_streamIdleAfter, () {
      if (!mounted || !widget.isStreaming || _streamAppearsIdle) {
        return;
      }
      setState(() {
        _streamAppearsIdle = true;
      });
    });
  }

  void _handlePointerEnd() {
    _touchHoldTimer?.cancel();
    _touchHoldTimer = Timer(_touchHoldDuration, () {
      if (!mounted) {
        return;
      }
      setState(() {
        _isMessageTouched = false;
      });
    });
  }

  /// Resets renderer state when the visible message variant changes.
  @override
  void didUpdateWidget(covariant BubbleAiMessageComposable oldWidget) {
    super.didUpdateWidget(oldWidget);
    final renderIdentity = _messageRenderIdentity(widget.message);
    if (renderIdentity != _renderIdentity) {
      _renderIdentity = renderIdentity;
      _rendererState = StreamMarkdownRendererState();
      _liveContentStarted = false;
      _placeholderDismissed = false;
      _streamAppearsIdle = false;
      _placeholderDismissTimer?.cancel();
      _streamIdleTimer?.cancel();
    }
    if (oldWidget.isStreaming && !widget.isStreaming) {
      // The reply settled; no stall hint may survive it.
      _streamIdleTimer?.cancel();
      _streamAppearsIdle = false;
    }
  }

  /// Builds the AI bubble with the active variant renderer identity.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final snapshot = OperitTheme.of(context).themePreferenceSnapshot;
    final backgroundColor = widget.backgroundColor;
    final textColor = widget.textColor;
    final showThinkingProcess =
        widget.forceShowThinkingProcess || snapshot.showThinkingProcess;
    final roleNameText = bubbleAiPrimaryTitle(widget.message, snapshot);
    final metadataText = _metadataText(widget.message, snapshot, l10n: l10n);
    final tooltipText = formatMessageMetadataTooltip(
      widget.message,
      snapshot,
      l10n: l10n,
    );
    final avatarImagePath = widget.avatarImagePath;
    final messageFontFamily = operitMessageFontFamily(snapshot, isUser: false);
    final messageFontFamilyFallback = operitMessageFontFamilyFallback(
      snapshot,
      isUser: false,
    );
    final messageTheme = theme.copyWith(
      textTheme: theme.textTheme.apply(
        fontFamily: messageFontFamily,
        fontFamilyFallback: messageFontFamilyFallback,
      ),
      primaryTextTheme: theme.primaryTextTheme.apply(
        fontFamily: messageFontFamily,
        fontFamilyFallback: messageFontFamilyFallback,
      ),
    );
    final nodeGrouper = ThinkToolsXmlNodeGrouper(
      showThinkingProcess: showThinkingProcess,
      forceExpandGroups: widget.expandThinkToolsGroups,
    );
    final effectiveBubbleImageStyle = widget.bubbleImageStyle;
    final bubbleShape = widget.bubbleRoundedCornersEnabled
        ? const BorderRadius.all(Radius.circular(18))
        : BorderRadius.zero;
    final contentPadding = EdgeInsets.fromLTRB(
      widget.bubbleContentPaddingLeft,
      12,
      widget.bubbleContentPaddingRight,
      12,
    );
    final imageMarkdown = _singleMarkdownImage(widget.message);
    final renderIdentity = _messageRenderIdentity(widget.message);

    // An AI reply that has not produced visible tokens yet keeps the empty
    // bubble alive; the indicator configured in the appearance page explains
    // why the bubble is blank.
    final typingStyle = AiTypingStyle.fromStorageName(snapshot.aiTypingStyle);
    final typingActive =
        typingStyle != AiTypingStyle.none && widget.isStreaming;
    final awaitingFirstToken =
        typingActive &&
        !_liveContentStarted &&
        _awaitingFirstToken(widget.message, widget.isStreaming);

    final Widget transcript = Theme(
      data: messageTheme,
      child: DefaultTextStyle.merge(
        style: TextStyle(
          fontFamily: messageFontFamily,
          fontFamilyFallback: messageFontFamilyFallback,
        ),
        child: KeyedSubtree(
          key: ValueKey<String>(renderIdentity),
          child: StreamingStructuredMessageRenderer(
            parts: widget.message.parts,
            contentStream: widget.message.contentStream,
            textColor: textColor,
            backgroundColor: backgroundColor,
            nodeGrouper: nodeGrouper,
            mergeRender: const ToolCallResultMergeRender(),
            streamState: _rendererState,
            onLinkClick: widget.enableDialogs ? widget.onLinkClick : null,
            onLiveContentStarted: _handleLiveContentStarted,
            onLiveContentProgress: _handleLiveContentProgress,
            rendererId: 'bubble-ai-$renderIdentity',
            showThinkingProcess: showThinkingProcess,
            initialThinkingExpanded: widget.initialThinkingExpanded,
            allowExpandedThinkingFullHeight:
                widget.allowExpandedThinkingFullHeight,
            splitMarkdownContent: widget.splitMarkdownContent,
          ),
        ),
      ),
    );

    final Widget typingIndicator = AiTypingIndicator(
      style: typingStyle,
      color: textColor,
      label: l10n == null ? null : aiTypingLabelForStyle(typingStyle, l10n),
      showLabel: snapshot.aiTypingShowText,
      respectReduceMotion: snapshot.aiTypingRespectReduceMotion,
    );

    // The live stream is single-shot, so the transcript stays mounted from the
    // first frame: the indicator is layered on top and faded out as soon as the
    // renderer paints its first visible content. Swapping the transcript out
    // for a placeholder would drop the tokens that arrive while it is gone,
    // which is why the bubble used to keep the placeholder until the stream
    // completed and rebuilt the row.
    //
    // Below the transcript sits a thin "still working" strip. It only appears
    // when the reply already showed text and then went quiet for a while
    // (thinking or running a tool), so a stall never looks like a finished
    // reply without bringing the full placeholder back.
    final Widget streamingBody = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Stack(
          fit: StackFit.passthrough,
          alignment: AlignmentDirectional.topStart,
          children: <Widget>[
            transcript,
            if (!_placeholderDismissed)
              AnimatedOpacity(
                opacity: awaitingFirstToken ? 1.0 : 0.0,
                duration: _placeholderFadeOut,
                curve: Curves.easeOut,
                child: typingIndicator,
              ),
          ],
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          alignment: AlignmentDirectional.topStart,
          child: _streamAppearsIdle
              ? Padding(
                  padding: const EdgeInsetsDirectional.only(top: 8),
                  child: AiTypingIndicator(
                    style: typingStyle,
                    color: textColor,
                    label: l10n?.settingsAppearanceTypingLabelGenerating,
                    showLabel: snapshot.aiTypingShowText,
                    respectReduceMotion: snapshot.aiTypingRespectReduceMotion,
                    scale: 0.85,
                  ),
                )
              : const SizedBox(height: 0, width: 0),
        ),
      ],
    );

    final Widget messageBody = typingActive ? streamingBody : transcript;

    final isInteracting = _isMessageHovered || _isMessageTouched;
    final layoutChild = snapshot.bubbleWideLayoutEnabled
        ? _WideAiBubbleLayout(
            message: widget.message,
            isStreaming: widget.isStreaming,
            enableDialogs: widget.enableDialogs,
            bubbleShowAvatar: snapshot.bubbleShowAvatar,
            avatarImagePath: avatarImagePath,
            avatarShape: snapshot.avatarShape,
            avatarCornerRadius: snapshot.avatarCornerRadius,
            onAvatarLongPress: _avatarLongPressCallback(),
            onIdentityTap: widget.enableDialogs ? widget.onIdentityTap : null,
            roleNameText: roleNameText,
            metadataText: metadataText,
            tooltipText: tooltipText,
            isInteracting: isInteracting,
            imageMarkdown: imageMarkdown,
            enableImagePreview: widget.enableDialogs,
            bubbleShape: bubbleShape,
            backgroundColor: backgroundColor,
            textColor: textColor,
            imageStyle: effectiveBubbleImageStyle,
            transparentSurface: widget.transparentSurface,
            contentPadding: contentPadding,
            forceExpandedWidth: _shouldUseExpandedBubbleLayout(_rendererState),
            messageBody: messageBody,
          )
        : _NormalAiBubbleLayout(
            bubbleShowAvatar: snapshot.bubbleShowAvatar,
            avatarImagePath: avatarImagePath,
            avatarShape: snapshot.avatarShape,
            avatarCornerRadius: snapshot.avatarCornerRadius,
            onAvatarLongPress: _avatarLongPressCallback(),
            onIdentityTap: widget.enableDialogs ? widget.onIdentityTap : null,
            displayText: _normalDisplayText(
              widget.message,
              snapshot,
              l10n: l10n,
            ),
            tooltipText: tooltipText,
            isInteracting: isInteracting,
            imageMarkdown: imageMarkdown,
            enableImagePreview: widget.enableDialogs,
            bubbleShape: bubbleShape,
            backgroundColor: backgroundColor,
            textColor: textColor,
            imageStyle: effectiveBubbleImageStyle,
            transparentSurface: widget.transparentSurface,
            contentPadding: contentPadding,
            forceExpandedWidth: _shouldUseExpandedBubbleLayout(_rendererState),
            messageBody: messageBody,
          );

    return MouseRegion(
      onEnter: (_) {
        if (!_isMessageHovered) {
          setState(() {
            _isMessageHovered = true;
          });
        }
      },
      onExit: (_) {
        if (_isMessageHovered) {
          setState(() {
            _isMessageHovered = false;
          });
        }
      },
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) {
          _touchHoldTimer?.cancel();
          if (!_isMessageTouched) {
            setState(() {
              _isMessageTouched = true;
            });
          }
        },
        onPointerUp: (_) => _handlePointerEnd(),
        onPointerCancel: (_) => _handlePointerEnd(),
        child: _AnimatedAiBubbleVisibility(
          isHidden: widget.isHidden,
          child: layoutChild,
        ),
      ),
    );
  }

  VoidCallback? _avatarLongPressCallback() {
    final roleName = widget.message.roleName.trim();
    if (roleName.isEmpty || widget.onAvatarLongPressMention == null) {
      return null;
    }
    return () => widget.onAvatarLongPressMention!(roleName);
  }
}

/// Builds the renderer identity for one visible AI response variant.
String _messageRenderIdentity(ChatUiMessage message) {
  return '${message.timestamp}-v${message.selectedVariantIndex}';
}

/// Reports an AI reply that is streaming but still has nothing visible to show.
bool _awaitingFirstToken(ChatUiMessage message, bool isStreaming) {
  if (!isStreaming) {
    return false;
  }
  if (message.displayText.trim().isNotEmpty) {
    return false;
  }
  // Thinking/tool parts own the bubble as soon as they arrive; only a plain
  // empty markdown reply is still waiting for its first token.
  return message.parts.every(
    (part) =>
        part.kind == MessagePartKind.markdown && part.content.trim().isEmpty,
  );
}

class _AnimatedAiBubbleVisibility extends StatelessWidget {
  const _AnimatedAiBubbleVisibility({
    required this.isHidden,
    required this.child,
  });

  final bool isHidden;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: isHidden ? 1 : 0),
      duration: const Duration(milliseconds: 300),
      builder: (context, hiddenValue, child) {
        return Opacity(
          opacity: 1 - hiddenValue,
          child: Transform.translate(
            offset: Offset(0, 100 * hiddenValue),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

class _WideAiBubbleLayout extends StatelessWidget {
  const _WideAiBubbleLayout({
    required this.message,
    required this.isStreaming,
    required this.enableDialogs,
    required this.bubbleShowAvatar,
    required this.avatarImagePath,
    required this.avatarShape,
    required this.avatarCornerRadius,
    required this.onAvatarLongPress,
    required this.onIdentityTap,
    required this.roleNameText,
    required this.metadataText,
    required this.tooltipText,
    required this.isInteracting,
    required this.imageMarkdown,
    required this.enableImagePreview,
    required this.bubbleShape,
    required this.backgroundColor,
    required this.textColor,
    required this.imageStyle,
    required this.transparentSurface,
    required this.contentPadding,
    required this.forceExpandedWidth,
    required this.messageBody,
  });

  final ChatUiMessage message;
  final bool isStreaming;
  final bool enableDialogs;
  final bool bubbleShowAvatar;
  final String? avatarImagePath;
  final String avatarShape;
  final double avatarCornerRadius;
  final VoidCallback? onAvatarLongPress;
  final VoidCallback? onIdentityTap;
  final String roleNameText;
  final String metadataText;
  final String tooltipText;
  final bool isInteracting;
  final String? imageMarkdown;
  final bool enableImagePreview;
  final BorderRadius bubbleShape;
  final Color backgroundColor;
  final Color textColor;
  final BubbleImageStyle? imageStyle;
  final bool transparentSurface;
  final EdgeInsets contentPadding;
  final bool forceExpandedWidth;
  final Widget messageBody;

  @override
  Widget build(BuildContext context) {
    final headerVisible = bubbleShowAvatar || roleNameText.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (headerVisible) ...<Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                if (bubbleShowAvatar) ...<Widget>[
                  _MessageAvatar(
                    imagePath: avatarImagePath,
                    avatarShape: avatarShape,
                    cornerRadius: avatarCornerRadius,
                    onLongPress: onAvatarLongPress,
                    onTap: onIdentityTap,
                  ),
                  const SizedBox(width: themeBubbleAvatarGap),
                ],
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      if (roleNameText.isNotEmpty)
                        InkWell(
                          onTap: onIdentityTap,
                          child: Text(
                            roleNameText,
                            softWrap: true,
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurface,
                                ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
          ],
          LayoutBuilder(
            builder: (context, constraints) {
              final maxBubbleWidth = resolveThemeBubbleMaxWidth(
                constraints.maxWidth,
                wideLayout: true,
              );
              if (imageMarkdown != null) {
                return _AiImageOnlyBubble(
                  imageMarkdown: imageMarkdown!,
                  textColor: textColor,
                  enablePreview: enableImagePreview,
                  maxWidth: maxBubbleWidth,
                );
              }
              return ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: maxBubbleWidth,
                  minHeight: 44,
                ),
                child: _AiBubbleBody(
                  backgroundColor: backgroundColor,
                  bubbleShape: bubbleShape,
                  imageStyle: imageStyle,
                  transparentSurface: transparentSurface,
                  contentPadding: contentPadding,
                  forceExpandedWidth: forceExpandedWidth,
                  messageBody: messageBody,
                ),
              );
            },
          ),
          if (!isStreaming)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 2, right: 2),
              child: _AiEditorialFooterBar(
                message: message,
                metadataText: metadataText,
                tooltipText: tooltipText,
                enableDialogs: enableDialogs,
                isInteracting: isInteracting,
              ),
            )
          else if (metadataText.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4, left: 4),
              child: _BubbleMetadataLabel(
                text: metadataText,
                tooltip: tooltipText,
                externalActive: isInteracting,
              ),
            ),
        ],
      ),
    );
  }
}

/// Quiet Claude/ChatGPT-style ghost action bar + clickable model/time signature.
class _AiEditorialFooterBar extends StatefulWidget {
  const _AiEditorialFooterBar({
    required this.message,
    required this.metadataText,
    required this.tooltipText,
    required this.enableDialogs,
    required this.isInteracting,
  });

  final ChatUiMessage message;
  final String metadataText;
  final String tooltipText;
  final bool enableDialogs;
  final bool isInteracting;

  @override
  State<_AiEditorialFooterBar> createState() => _AiEditorialFooterBarState();
}

class _AiEditorialFooterBarState extends State<_AiEditorialFooterBar> {
  bool _copied = false;
  Timer? _copiedReset;

  @override
  void dispose() {
    _copiedReset?.cancel();
    super.dispose();
  }

  Future<void> _copyMessage() async {
    final cleaned = cleanMessageContent(widget.message.copySourceText);
    if (cleaned.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: cleaned));
    if (!mounted) return;
    setState(() => _copied = true);
    _copiedReset?.cancel();
    _copiedReset = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return MessagePressShieldRegion(
      child: Row(
        children: <Widget>[
          if (widget.enableDialogs) ...<Widget>[
            _GhostFooterIcon(
              icon: _copied
                  ? OperitIcons.check_rounded
                  : OperitIcons.content_copy_outlined,
              color: _copied ? palette.ok : palette.ink3,
              tooltip: _copied ? '已复制' : '复制',
              onTap: _copyMessage,
            ),
            const SizedBox(width: 2),
            _GhostFooterIcon(
              icon: OperitIcons.info_outline_rounded,
              color: palette.ink3,
              tooltip: '回复指标',
              onTap: () => showMessageMetricsSheet(context, widget.message),
            ),
          ],
          if (widget.metadataText.isNotEmpty) ...<Widget>[
            const SizedBox(width: 8),
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: widget.enableDialogs
                      ? () => showMessageMetricsSheet(context, widget.message)
                      : null,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 2,
                    ),
                    child: _BubbleMetadataLabel(
                      text: widget.metadataText,
                      tooltip: widget.tooltipText,
                      externalActive: widget.isInteracting,
                    ),
                  ),
                ),
              ),
            ),
          ] else
            const Spacer(),
        ],
      ),
    );
  }
}

class _GhostFooterIcon extends StatelessWidget {
  const _GhostFooterIcon({
    required this.icon,
    required this.color,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: SizedBox(
          width: 28,
          height: 28,
          child: Icon(icon, size: 15, color: color),
        ),
      ),
    );
  }
}

class _NormalAiBubbleLayout extends StatelessWidget {
  const _NormalAiBubbleLayout({
    required this.bubbleShowAvatar,
    required this.avatarImagePath,
    required this.avatarShape,
    required this.avatarCornerRadius,
    required this.onAvatarLongPress,
    required this.onIdentityTap,
    required this.displayText,
    required this.tooltipText,
    required this.isInteracting,
    required this.imageMarkdown,
    required this.enableImagePreview,
    required this.bubbleShape,
    required this.backgroundColor,
    required this.textColor,
    required this.imageStyle,
    required this.transparentSurface,
    required this.contentPadding,
    required this.forceExpandedWidth,
    required this.messageBody,
  });

  final bool bubbleShowAvatar;
  final String? avatarImagePath;
  final String avatarShape;
  final double avatarCornerRadius;
  final VoidCallback? onAvatarLongPress;
  final VoidCallback? onIdentityTap;
  final String displayText;
  final String tooltipText;
  final bool isInteracting;
  final String? imageMarkdown;
  final bool enableImagePreview;
  final BorderRadius bubbleShape;
  final Color backgroundColor;
  final Color textColor;
  final BubbleImageStyle? imageStyle;
  final bool transparentSurface;
  final EdgeInsets contentPadding;
  final bool forceExpandedWidth;
  final Widget messageBody;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (bubbleShowAvatar) ...<Widget>[
            _MessageAvatar(
              imagePath: avatarImagePath,
              avatarShape: avatarShape,
              cornerRadius: avatarCornerRadius,
              onLongPress: onAvatarLongPress,
              onTap: onIdentityTap,
            ),
            const SizedBox(width: themeBubbleAvatarGap),
          ],
          Expanded(
            child: Padding(
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final maxBubbleWidth = resolveThemeBubbleMaxWidth(
                        constraints.maxWidth,
                        wideLayout: false,
                      );
                      if (imageMarkdown != null) {
                        return _AiImageOnlyBubble(
                          imageMarkdown: imageMarkdown!,
                          textColor: textColor,
                          enablePreview: enableImagePreview,
                          maxWidth: maxBubbleWidth,
                        );
                      }
                      return Align(
                        alignment: Alignment.centerLeft,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: maxBubbleWidth,
                            minHeight: 44,
                          ),
                          child: _AiBubbleBody(
                            backgroundColor: backgroundColor,
                            bubbleShape: bubbleShape,
                            imageStyle: imageStyle,
                            transparentSurface: transparentSurface,
                            contentPadding: contentPadding,
                            forceExpandedWidth: forceExpandedWidth,
                            messageBody: messageBody,
                          ),
                        ),
                      );
                    },
                  ),
                  if (displayText.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4, left: 4),
                      child: InkWell(
                        onTap: onIdentityTap,
                        child: _BubbleMetadataLabel(
                          text: displayText,
                          tooltip: tooltipText,
                          externalActive: isInteracting,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AiBubbleBody extends StatelessWidget {
  const _AiBubbleBody({
    required this.backgroundColor,
    required this.bubbleShape,
    required this.imageStyle,
    required this.transparentSurface,
    required this.contentPadding,
    required this.forceExpandedWidth,
    required this.messageBody,
  });

  final Color backgroundColor;
  final BorderRadius bubbleShape;
  final BubbleImageStyle? imageStyle;
  final bool transparentSurface;
  final EdgeInsets contentPadding;
  final bool forceExpandedWidth;
  final Widget messageBody;

  @override
  Widget build(BuildContext context) {
    final body = Padding(
      padding: contentPadding,
      // Kotlin changes the width modifier without replacing the content owner.
      // Keep the same Flutter element path when parsed XML requests full width.
      child: SizedBox(
        width: forceExpandedWidth ? double.infinity : null,
        child: messageBody,
      ),
    );
    return BubbleSurface(
      color: backgroundColor,
      borderRadius: bubbleShape,
      imageStyle: imageStyle,
      transparentSurface: transparentSurface,
      child: body,
    );
  }
}

/// Pure-image messages bypass BubbleSurface, but keep the normal image caption.
class _AiImageOnlyBubble extends StatelessWidget {
  const _AiImageOnlyBubble({
    required this.imageMarkdown,
    required this.maxWidth,
    required this.textColor,
    required this.enablePreview,
  });

  final String imageMarkdown;
  final double maxWidth;
  final Color textColor;
  final bool enablePreview;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: maxWidth,
      child: MarkdownImageRenderer(
        imageMarkdown: imageMarkdown,
        textColor: textColor,
        maxImageHeight: 320,
        enablePreview: enablePreview,
      ),
    );
  }
}

class _MessageAvatar extends StatelessWidget {
  /// Creates an AI message avatar that can render an imported theme asset.
  const _MessageAvatar({
    required this.imagePath,
    required this.avatarShape,
    required this.cornerRadius,
    this.onLongPress,
    this.onTap,
  });

  final String? imagePath;
  final String avatarShape;
  final double cornerRadius;
  final VoidCallback? onLongPress;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final square = avatarShape == UserPreferencesManager.AVATAR_SHAPE_SQUARE;
    return GestureDetector(
      onLongPress: onLongPress,
      onTap: onTap,
      child: Container(
        width: themeBubbleAvatarSize,
        height: themeBubbleAvatarSize,
        decoration: BoxDecoration(
          shape: square ? BoxShape.rectangle : BoxShape.circle,
          borderRadius: square ? BorderRadius.circular(cornerRadius) : null,
        ),
        clipBehavior: Clip.antiAlias,
        child: ChatAvatarImage(avatarUri: imagePath, fit: BoxFit.cover),
      ),
    );
  }
}

class _BubbleMetadataLabel extends StatelessWidget {
  const _BubbleMetadataLabel({
    required this.text,
    required this.tooltip,
    this.externalActive = false,
  });

  final String text;
  final String tooltip;
  final bool externalActive;

  @override
  Widget build(BuildContext context) {
    final label = Text(
      text,
      softWrap: true,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
      ),
    );
    return MouseFollowingTooltip(
      message: tooltip,
      externalActive: externalActive,
      child: label,
    );
  }
}

String _metadataText(
  ChatUiMessage message,
  ThemePreferenceSnapshot snapshot, {
  AppLocalizations? l10n,
}) {
  final parts = <String>[];
  final modelProvider = formatModelProviderLabel(message, snapshot);
  if (modelProvider.isNotEmpty) {
    parts.add(modelProvider);
  }
  final stats = formatMessageStatsText(message, snapshot, l10n: l10n);
  if (stats.isNotEmpty) {
    parts.add(stats);
  }
  return parts.join(' · ');
}

/// Combines the explicit participant or model name with the enabled secondary metadata.
String _normalDisplayText(
  ChatUiMessage message,
  ThemePreferenceSnapshot snapshot, {
  AppLocalizations? l10n,
}) {
  final parts = <String>[];
  final title = bubbleAiPrimaryTitle(message, snapshot);
  if (title.isNotEmpty) {
    parts.add(title);
  }
  final modelProvider = formatModelProviderLabel(message, snapshot);
  if (modelProvider.isNotEmpty) {
    parts.add(modelProvider);
  }
  final stats = formatMessageStatsText(message, snapshot, l10n: l10n);
  if (stats.isNotEmpty) {
    parts.add(stats);
  }
  return parts.join(' · ');
}

String? _singleMarkdownImage(ChatUiMessage message) {
  // Never drop structured thinking/tool/status parts via the image shortcut.
  if (message.contentStream != null ||
      message.parts.any((part) => part.kind != MessagePartKind.markdown)) {
    return null;
  }
  final text = message.displayText.trim();
  return isStandaloneMarkdownImage(text) ? text : null;
}

bool _shouldUseExpandedBubbleLayout(StreamMarkdownRendererState state) {
  return state.renderNodes.any(
    (node) => const <MarkdownNodeType>{
      MarkdownNodeType.codeBlock,
      MarkdownNodeType.table,
      MarkdownNodeType.xmlBlock,
      MarkdownNodeType.image,
      MarkdownNodeType.blockLatex,
    }.contains(node.type),
  );
}
