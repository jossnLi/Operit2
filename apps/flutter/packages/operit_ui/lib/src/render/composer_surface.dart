import 'package:flutter/material.dart';

import '../model/theme_preference_defaults.dart';
import '../model/theme_preference_snapshot.dart';
import 'bubble_surface.dart';
import 'chat_input_surface.dart';
import 'operit_design.dart';

const double themeChatContentMaxWidth = 700;
const double themeChatWideContentMaxWidth = 1040;

/// Extracts the nine-slice image style for the chat input box when configured.
BubbleImageStyle? buildThemeInputImageStyle(ThemePreferenceSnapshot snapshot) {
  final imagePath = snapshot.inputImageUri;
  if (!snapshot.inputUseImage || imagePath == null || imagePath.isEmpty) {
    return null;
  }
  return BubbleImageStyle(
    imagePath: imagePath,
    cropLeftRatio: snapshot.inputImageCropLeft,
    cropTopRatio: snapshot.inputImageCropTop,
    cropRightRatio: snapshot.inputImageCropRight,
    cropBottomRatio: snapshot.inputImageCropBottom,
    repeatXStartRatio: snapshot.inputImageRepeatStart,
    repeatXEndRatio: snapshot.inputImageRepeatEnd,
    repeatYStartRatio: snapshot.inputImageRepeatYStart,
    repeatYEndRatio: snapshot.inputImageRepeatYEnd,
    imageScale: snapshot.inputImageScale,
    renderMode: snapshot.inputImageRenderMode,
  );
}

/// Paints the single composer container and reacts to editor focus.
///
/// One container holds both layers of the composer, so the outline, the
/// fill and the halo always describe the same rectangle. Focus only brightens
/// the border and adds a 20px accent halo; geometry never changes, which
/// keeps the keyboard-adjacent layout from re-flowing while typing.
class _ComposerFrame extends StatefulWidget {
  const _ComposerFrame({
    required this.focusNode,
    required this.borderRadius,
    required this.floating,
    required this.color,
    required this.transparentSurface,
    required this.shape,
    required this.child,
    this.flat = false,
    this.quiet = false,
  });

  final FocusNode? focusNode;
  final BorderRadius borderRadius;
  final bool floating;
  final Color? color;
  final bool transparentSurface;
  final ShapeBorder shape;
  final Widget child;

  /// Skips the outline and the halo: one quiet block, focus only deepens the
  /// fill instead of drawing a second rectangle around the text.
  final bool flat;

  /// One hairline and one soft shadow, always on — the ChatGPT composer reads
  /// as a white sheet lifted off the page rather than a tinted well.
  final bool quiet;

  @override
  State<_ComposerFrame> createState() => _ComposerFrameState();
}

class _ComposerFrameState extends State<_ComposerFrame> {
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _bind(widget.focusNode);
  }

  @override
  void didUpdateWidget(covariant _ComposerFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      _unbind(oldWidget.focusNode);
      _bind(widget.focusNode);
    }
  }

  @override
  void dispose() {
    _unbind(widget.focusNode);
    super.dispose();
  }

  void _bind(FocusNode? node) {
    if (node == null) {
      return;
    }
    _focused = node.hasFocus;
    node.addListener(_handleFocusChange);
  }

  void _unbind(FocusNode? node) {
    node?.removeListener(_handleFocusChange);
  }

  void _handleFocusChange() {
    final next = widget.focusNode?.hasFocus ?? false;
    if (next == _focused || !mounted) {
      return;
    }
    setState(() => _focused = next);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.transparentSurface) {
      return widget.child;
    }
    final palette = OperitPalette.of(context);
    final fill = widget.color ?? palette.surface;
    if (widget.flat) {
      return AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: _focused && !palette.isDark
              ? Color.alphaBlend(
                  palette.accent.withValues(alpha: 0.03),
                  fill,
                )
              : fill,
          borderRadius: widget.borderRadius,
        ),
        child: widget.child,
      );
    }
    if (widget.quiet) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: fill,
          borderRadius: widget.borderRadius,
          border: Border.all(color: palette.line.withValues(alpha: 0.85)),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: palette.shadow.withValues(alpha: palette.isDark ? 0.3 : 0.5),
              blurRadius: 6,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: ClipPath(
          clipper: ShapeBorderClipper(shape: widget.shape),
          child: widget.child,
        ),
      );
    }
    final borderColor = _focused
        ? palette.accent.withValues(alpha: 0.55)
        : palette.line.withValues(alpha: widget.floating ? 0.52 : 0.34);
    final borderSide = BorderSide(
      color: borderColor,
      width: _focused ? 1.2 : 1,
    );
    final surface = AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: widget.borderRadius,
        border: widget.floating
            ? Border.fromBorderSide(borderSide)
            : Border(top: borderSide),
      ),
      child: widget.child,
    );
    final framed = ClipPath(
      clipper: ShapeBorderClipper(shape: widget.shape),
      child: surface,
    );
    if (!widget.floating) {
      return framed;
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: widget.borderRadius,
        boxShadow: <BoxShadow>[
          if (_focused)
            BoxShadow(
              color: palette.accent.withValues(alpha: 0.15),
              blurRadius: 18,
              spreadRadius: 1,
            ),
          ...palette.cardShadow,
        ],
      ),
      child: framed,
    );
  }
}

/// Shared input-card configuration, including the distinct Classic geometry.
class ThemeComposerCard extends StatelessWidget {
  const ThemeComposerCard({
    super.key,
    required this.inputStyle,
    required this.floating,
    required this.transparentSurface,
    required this.child,
    this.focusNode,
    this.backgroundColor,
    this.roundedCorners = true,
    this.imageStyle,
  });

  final String inputStyle;
  final bool floating;
  final bool transparentSurface;
  final Widget child;
  final FocusNode? focusNode;
  final Color? backgroundColor;
  final bool roundedCorners;
  final BubbleImageStyle? imageStyle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = OperitPalette.fromScheme(scheme);
    switch (inputStyle) {
      case ThemePreferenceDefaults.INPUT_STYLE_AGENT:
        final radius = !roundedCorners
            ? BorderRadius.zero
            : const BorderRadius.all(Radius.circular(26));
        final shape = RoundedRectangleBorder(borderRadius: radius);
        final flatFill =
            backgroundColor ??
            (imageStyle != null ? Colors.transparent : palette.surface);
        return AgentInputSurface(
          floating: floating,
          color: Colors.transparent,
          shape: shape,
          borderRadius: radius,
          paintShadows: false,
          transparentSurface: transparentSurface,
          imageStyle: imageStyle,
          width: double.infinity,
          margin: floating
              ? const EdgeInsets.fromLTRB(12, 4, 12, 10)
              : const EdgeInsets.only(top: 4),
          child: _ComposerFrame(
            focusNode: focusNode,
            borderRadius: radius,
            floating: floating,
            color: flatFill,
            transparentSurface: transparentSurface,
            shape: shape,
            flat: false,
            quiet: true,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
              child: child,
            ),
          ),
        );
      case ThemePreferenceDefaults.INPUT_STYLE_CLASSIC:
        final radius = !roundedCorners
            ? BorderRadius.zero
            : floating
            ? const BorderRadius.all(Radius.circular(24))
            : BorderRadius.zero;
        final shape = RoundedRectangleBorder(borderRadius: radius);
        return ClassicInputSurface(
          floating: floating,
          color: Colors.transparent,
          shape: shape,
          borderRadius: radius,
          paintShadows: false,
          transparentSurface: transparentSurface,
          imageStyle: imageStyle,
          width: double.infinity,
          margin: floating
              ? const EdgeInsets.fromLTRB(10, 0, 10, 8)
              : EdgeInsets.zero,
          child: _ComposerFrame(
            focusNode: focusNode,
            borderRadius: radius,
            floating: floating,
            color: imageStyle != null
                ? Colors.transparent
                : backgroundColor ?? palette.surface,
            transparentSurface: transparentSurface,
            shape: shape,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                floating ? 12 : 16,
                floating ? 8 : 8,
                floating ? 8 : 10,
                floating ? 6 : 8,
              ),
              child: child,
            ),
          ),
        );
      default:
        throw FormatException('Unsupported theme input style: $inputStyle');
    }
  }
}

/// Resolves the custom action button asset for the current composer state.
String? resolveThemeInputActionAsset(
  ThemePreferenceSnapshot snapshot, {
  required bool isStop,
  required bool isSend,
}) {
  if (isStop) return snapshot.inputStopAsset;
  if (isSend) return snapshot.inputSendAsset;
  return snapshot.inputMicAsset;
}

/// Resolves the custom action button asset size for the current composer state.
double resolveThemeInputActionAssetSize(
  ThemePreferenceSnapshot snapshot, {
  required bool isStop,
  required bool isSend,
}) {
  if (isStop) return snapshot.inputStopAssetSize;
  if (isSend) return snapshot.inputSendAssetSize;
  return snapshot.inputMicAssetSize;
}

