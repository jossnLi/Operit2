import 'package:flutter/material.dart';

import '../assets/theme_asset_resolver.dart';
import 'operit_design.dart';

import '../icons/operit_icons.dart';

class ThemeComposerHorizontalVisibility extends StatelessWidget {
  const ThemeComposerHorizontalVisibility({
    super.key,
    required this.width,
    required this.height,
    required this.visible,
    required this.alignment,
    required this.child,
  });
  final double width;
  final double height;
  final bool visible;
  final AlignmentGeometry alignment;
  final Widget child;
  @override
  Widget build(BuildContext context) => ClipRect(
    child: AnimatedContainer(
      width: visible ? width : 0,
      height: height,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      alignment: alignment,
      child: OverflowBox(
        alignment: alignment,
        minWidth: width,
        maxWidth: width,
        minHeight: height,
        maxHeight: height,
        child: child,
      ),
    ),
  );
}

/// Shared Classic editor, including outline, inline settings and expansion.
class ThemeClassicComposerTextEditor extends StatelessWidget {
  /// Creates the classic editor with the configured surface transparency.
  const ThemeClassicComposerTextEditor({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.hintText,
    required this.inputExpanded,
    required this.readOnly,
    required this.hasDraftText,
    required this.transparentSurface,
    this.settings,
    this.onSubmitted,
    required this.onToggleExpansion,
    required this.expandTooltip,
    required this.collapseTooltip,
    this.contentInsertionConfiguration,
  });
  final TextEditingController controller;
  final FocusNode focusNode;
  final String hintText;
  final bool inputExpanded;
  final bool readOnly;
  final bool hasDraftText;
  final bool transparentSurface;
  final Widget? settings;
  // IME submission can mean candidate confirmation; chat composers send
  // through hardware shortcuts or the send button instead of this callback.
  final ValueChanged<String>? onSubmitted;
  final VoidCallback onToggleExpansion;
  final String expandTooltip;
  final String collapseTooltip;
  final ContentInsertionConfiguration? contentInsertionConfiguration;

  /// Builds the editor without covering the transparent composer surface.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // The composer frame owns the outline and the fill, so the field itself
    // stays borderless: one container, two layers, no nested boxy outline.
    return Stack(
      children: <Widget>[
        TextField(
          key: const ValueKey<String>('chat.input'),
          controller: controller,
          focusNode: focusNode,
          minLines: inputExpanded ? 10 : 1,
          maxLines: inputExpanded ? 16 : 5,
          readOnly: readOnly,
          textInputAction: TextInputAction.newline,
          contentInsertionConfiguration: contentInsertionConfiguration,
          cursorColor: scheme.primary,
          style: theme.textTheme.bodyMedium?.copyWith(
            height: 1.42,
            color: scheme.onSurface,
          ),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: theme.textTheme.bodyMedium?.copyWith(
              height: 1.42,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.72),
            ),
            filled: false,
            isDense: true,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            contentPadding: const EdgeInsets.fromLTRB(0, 4, 34, 6),
          ),
          onSubmitted: onSubmitted,
        ),
        PositionedDirectional(
          top: 2,
          end: 0,
          child: ThemeComposerIconTarget(
            icon: inputExpanded
                ? OperitIcons.fullscreen_exit_rounded
                : OperitIcons.fullscreen_rounded,
            color: scheme.onSurfaceVariant.withValues(alpha: 0.8),
            onTap: onToggleExpansion,
            size: 16,
            targetSize: 32,
            tooltip: inputExpanded ? collapseTooltip : expandTooltip,
          ),
        ),
      ],
    );
  }
}

/// Shared Classic editor/action-row geometry. Runtime wrappers stay in slots.
class ThemeClassicComposerBody extends StatelessWidget {
  const ThemeClassicComposerBody({
    super.key,
    required this.inputExpanded,
    required this.editor,
    required this.attachment,
    required this.action,
    this.modelSelector,
    this.actionWidth = 36,
  });
  final bool inputExpanded;
  final Widget editor;
  final Widget attachment;
  final Widget action;
  final Widget? modelSelector;
  final double actionWidth;

  /// Horizontal shift so the glyph inside the leading 32dp hit target aligns
  /// with the editor text start instead of leaving icon-box whitespace.
  static const double leadingVisualOffset = 8;

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 340),
      reverseDuration: const Duration(milliseconds: 300),
      curve: Curves.easeInOutCubicEmphasized,
      alignment: Alignment.bottomCenter,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          // Layer one: the writing surface, exactly as wide as the card.
          editor,
          if (!inputExpanded) ...<Widget>[
            const SizedBox(height: 6),
            // Layer two: compact capability bar aligned symmetrically.
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                Expanded(
                  child: Transform.translate(
                    offset: const Offset(-leadingVisualOffset, 0),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: <Widget>[
                        attachment,
                        if (modelSelector != null) ...<Widget>[
                          const SizedBox(width: 6),
                          Flexible(fit: FlexFit.loose, child: modelSelector!),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                action,
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Shared model identity using the active font's actual x-height and cap height.
class ThemeComposerModelIdentity extends StatelessWidget {
  const ThemeComposerModelIdentity({
    super.key,
    required this.label,
    required this.style,
    required this.chevronColor,
    required this.expanded,
    this.logoBuilder,
    this.logoSize,
    this.secondary,
    this.secondaryStyle,
    this.chevronSize,
    this.badge,
    this.badgeColor,
    this.avatarBuilder,
    this.showChevron = true,
  }) : assert(badge == null || badgeColor != null, 'a badge needs a color');
  final String label;
  final TextStyle style;
  final Color chevronColor;
  final bool expanded;
  final Widget Function(double size)? logoBuilder;

  /// Overrides the logo's box size; defaults to the font's cap height so the
  /// mark optically matches the label in dense lists.
  final double? logoSize;

  /// Provider name rendered after a separator dot, e.g. `gpt-5.6-luna · OpenAI`.
  final String? secondary;
  final TextStyle? secondaryStyle;

  /// Chevron size; defaults to the cap height.
  final double? chevronSize;

  /// Renders the model as a standalone mark instead of a word plus chevron.
  ///
  /// The composer follows the reference client here: the active model is a
  /// small circular avatar at the leading edge of the action row, so the bar
  /// carries one quiet glyph instead of a label competing with the draft.
  final Widget Function(double size)? avatarBuilder;

  /// Shows the disclosure chevron after the label. The composer's model line
  /// hides it: there the whole pill is the hit target and the provider mark
  /// already reads as the entry point.
  final bool showChevron;

  /// A short note after the label, such as the model's thinking level; `null`
  /// shows none.
  final String? badge;
  final Color? badgeColor;

  @override
  Widget build(BuildContext context) {
    final avatar = avatarBuilder;
    if (avatar != null) {
      return Semantics(
        button: true,
        label: label,
        child: Center(widthFactor: 1, heightFactor: 1, child: avatar(28)),
      );
    }
    TextPainter probe(String glyph) => TextPainter(
      text: TextSpan(text: glyph, style: style),
      textDirection: Directionality.of(context),
      maxLines: 1,
      strutStyle: StrutStyle.fromTextStyle(
        style,
        forceStrutHeight: true,
        height: 1,
      ),
    )..layout();
    final line = probe('Hg');
    final xProbe = probe('x');
    final capProbe = probe('H');
    late final double lineHeight;
    late final double markSize;
    try {
      final xBoxes = xProbe.getBoxesForSelection(
        const TextSelection(baseOffset: 0, extentOffset: 1),
      );
      final capBoxes = capProbe.getBoxesForSelection(
        const TextSelection(baseOffset: 0, extentOffset: 1),
      );
      lineHeight = line.height;
      if (!lineHeight.isFinite ||
          lineHeight < 1 ||
          xBoxes.isEmpty ||
          capBoxes.isEmpty) {
        throw StateError('Composer font has no measurable H/x glyph metrics');
      }
      markSize = (capBoxes.first.bottom - capBoxes.first.top)
          .clamp(1.0, lineHeight)
          .toDouble();
      if (!markSize.isFinite) {
        throw StateError('Composer font metrics are not finite');
      }
    } finally {
      line.dispose();
      xProbe.dispose();
      capProbe.dispose();
    }
    final badgeText = badge;
    final badgeStyle = style.copyWith(
      color: badgeColor,
      fontWeight: FontWeight.w600,
    );
    var badgeWidth = 0.0;
    if (badgeText != null) {
      final badgeProbe = TextPainter(
        text: TextSpan(text: badgeText, style: badgeStyle),
        textDirection: Directionality.of(context),
        maxLines: 1,
      )..layout();
      badgeWidth = badgeProbe.width + 5;
      badgeProbe.dispose();
    }
    final logo = logoBuilder;
    final logoDim = logoSize ?? markSize;
    final chevronDim = chevronSize ?? markSize;
    final secondaryText = secondary;
    final secondaryStyleResolved =
        secondaryStyle ??
        style.copyWith(color: style.color?.withValues(alpha: 0.55));
    return LayoutBuilder(
      builder: (context, constraints) {
        if (!constraints.maxWidth.isFinite) {
          throw StateError('Composer model selector requires bounded width');
        }
        final logoWidth = logo != null ? logoDim + 6 : 0.0;
        final chevronWidth = showChevron ? chevronDim + 4 : 0.0;
        final textMax =
            (constraints.maxWidth - logoWidth - chevronWidth - 4 - badgeWidth)
                .clamp(24.0, 240.0)
                .toDouble();
        final labelText = Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style,
          strutStyle: StrutStyle.fromTextStyle(
            style,
            forceStrutHeight: true,
            height: 1,
          ),
        );
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            if (logo != null) ...<Widget>[
              ExcludeSemantics(
                child: SizedBox(
                  width: logoDim,
                  height: logoDim,
                  child: logo(logoDim),
                ),
              ),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: textMax),
                child: secondaryText == null
                    ? labelText
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          // The model is the primary fact: it gives up width
                          // before the provider does.
                          Flexible(flex: 3, child: labelText),
                          const SizedBox(width: 5),
                          Container(
                            width: 3,
                            height: 3,
                            decoration: BoxDecoration(
                              color: chevronColor.withValues(alpha: 0.45),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            flex: 2,
                            child: Text(
                              secondaryText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: secondaryStyleResolved,
                              strutStyle: StrutStyle.fromTextStyle(
                                secondaryStyleResolved,
                                forceStrutHeight: true,
                                height: 1,
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
            if (badgeText != null) ...<Widget>[
              const SizedBox(width: 5),
              Text(
                badgeText,
                maxLines: 1,
                style: badgeStyle,
                strutStyle: StrutStyle.fromTextStyle(
                  badgeStyle,
                  forceStrutHeight: true,
                  height: 1,
                ),
              ),
            ],
            if (showChevron) ...<Widget>[
              const SizedBox(width: 4),
              SizedBox(
                width: chevronDim,
                height: chevronDim,
                child: AnimatedRotation(
                  turns: expanded ? 0.5 : 0,
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOutCubic,
                  child: Icon(
                    OperitIcons.keyboard_arrow_down_rounded,
                    size: chevronDim,
                    color: chevronColor,
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Shared paint for a provider's explicit initial.
class ThemeComposerProviderInitial extends StatelessWidget {
  const ThemeComposerProviderInitial({
    super.key,
    required this.initial,
    required this.size,
  });
  final String initial;
  final double size;
  @override
  Widget build(BuildContext context) => Text(
    initial,
    textAlign: TextAlign.center,
    style: Theme.of(context).textTheme.titleSmall?.copyWith(
      fontWeight: FontWeight.w700,
      fontSize: size * 0.78,
      height: 1,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    ),
  );
}

/// Shared tappable model selector shell. The caller supplies provider data.
class ThemeComposerModelSelector extends StatelessWidget {
  const ThemeComposerModelSelector({
    super.key,
    required this.identity,
    required this.expanded,
    required this.onTap,
    this.height,
    this.padding = const EdgeInsets.all(2),
  });
  final Widget identity;
  final bool expanded;
  final VoidCallback? onTap;

  /// Fixed chip height; `null` keeps the legacy bare-mark shell.
  final double? height;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final chipHeight = height;
    final radius = BorderRadius.circular(
      chipHeight == null ? OperitRadii.pill : chipHeight / 2,
    );
    // A bare 28px mark with a 32px hit target: no chip, no outline, no
    // chevron. Pressed state only dims the plate.
    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: radius,
        splashFactory: NoSplash.splashFactory,
        overlayColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.pressed)) {
            return palette.ink.withValues(alpha: 0.08);
          }
          if (states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.focused)) {
            return palette.ink.withValues(alpha: 0.04);
          }
          return Colors.transparent;
        }),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: 32,
            minHeight: chipHeight ?? 32,
          ),
          child: Padding(
            padding: chipHeight == null ? const EdgeInsets.all(2) : padding,
            child: Center(widthFactor: 1, heightFactor: 1, child: identity),
          ),
        ),
      ),
    );
  }
}

/// Shared Agent composer layout with runtime behavior supplied through slots.
class ThemeAgentComposerBody extends StatelessWidget {
  const ThemeAgentComposerBody({
    super.key,
    required this.editor,
    required this.attachment,
    required this.action,
    this.modelSelector,
    this.modelLine,
    this.settings,
    this.attachments = const <Widget>[],
  });
  final Widget editor;

  /// Model entry parked in the action row, right after `+`; unused when
  /// [modelLine] is set.
  final Widget? modelSelector;

  /// Legacy quiet line above the draft. The composer now reads the model on
  /// the action row, so callers pass [modelSelector] and leave this null.
  final Widget? modelLine;

  /// Kept for callers that still build the legacy settings entry; the two-tier
  /// composer no longer paints it.
  final Widget? settings;
  final Widget attachment;
  final Widget action;
  final List<Widget> attachments;

  /// Right-edge inset aligns symmetrically with the leading `+` icon padding.
  static const double actionOvershoot = 0;

  /// Horizontal shift so the glyph inside the leading 32dp hit target aligns
  /// with the text cursor above it instead of leaving icon-box whitespace.
  static const double leadingVisualOffset = 8;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      if (modelLine != null) ...<Widget>[modelLine!, const SizedBox(height: 2)],
      ...attachments,
      editor,
      const SizedBox(height: 2),
      Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          // Attachment leads, then the model read-out, then the single action
          // that trails the bar: one slot for dictation, send, queue and stop,
          // so the right edge never moves as the draft comes and goes.
          Expanded(
            child: Transform.translate(
              offset: const Offset(-leadingVisualOffset, 0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  attachment,
                  if (modelSelector != null) ...<Widget>[
                    const SizedBox(width: 6),
                    // Loose fit: the hit target stays as wide as the chip, so the
                    // empty stretch of the bar never opens the model menu.
                    Flexible(fit: FlexFit.loose, child: modelSelector!),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(width: 4),
          action,
        ],
      ),
    ],
  );
}

/// Shared text editor geometry for the Agent composer and the Studio fixture.
class ThemeComposerTextEditor extends StatelessWidget {
  const ThemeComposerTextEditor({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.hintText,
    required this.inputExpanded,
    required this.readOnly,
    this.onSubmitted,
    required this.onToggleExpansion,
    required this.expandTooltip,
    required this.collapseTooltip,
    this.contentInsertionConfiguration,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String hintText;
  final bool inputExpanded;
  final bool readOnly;
  // IME submission can mean candidate confirmation; chat composers send
  // through hardware shortcuts or the send button instead of this callback.
  final ValueChanged<String>? onSubmitted;
  final VoidCallback onToggleExpansion;
  final String expandTooltip;
  final String collapseTooltip;
  final ContentInsertionConfiguration? contentInsertionConfiguration;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AnimatedSize(
      duration: const Duration(milliseconds: 340),
      reverseDuration: const Duration(milliseconds: 300),
      curve: Curves.easeInOutCubicEmphasized,
      alignment: Alignment.bottomCenter,
      child: Stack(
        children: <Widget>[
          TextField(
            key: const ValueKey<String>('chat.input'),
            controller: controller,
            focusNode: focusNode,
            minLines: inputExpanded ? 10 : 1,
            maxLines: inputExpanded ? 16 : 6,
            enabled: true,
            readOnly: readOnly,
            textInputAction: TextInputAction.newline,
            contentInsertionConfiguration: contentInsertionConfiguration,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontSize: 15.5,
              height: 1.45,
              color: scheme.onSurface,
            ),
            decoration: InputDecoration(
              hintText: hintText,
              hintStyle: theme.textTheme.bodyMedium?.copyWith(
                fontSize: 15.5,
                height: 1.45,
                color: scheme.onSurfaceVariant,
              ),
              filled: false,
              fillColor: Colors.transparent,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: EdgeInsets.fromLTRB(
                0,
                1,
                inputExpanded ? 44 : 4,
                7,
              ),
            ),
            onSubmitted: onSubmitted,
          ),
          if (inputExpanded)
            PositionedDirectional(
              top: 0,
              end: 4,
              child: ThemeComposerIconTarget(
                icon: OperitIcons.fullscreen_exit_rounded,
                color: scheme.onSurfaceVariant,
                onTap: onToggleExpansion,
                tooltip: collapseTooltip,
              ),
            ),
        ],
      ),
    );
  }
}

/// Shared hit target for small composer controls.
class ThemeComposerIconTarget extends StatelessWidget {
  const ThemeComposerIconTarget({
    super.key,
    required this.icon,
    required this.color,
    required this.onTap,
    required this.tooltip,
    this.imageAsset,
    this.imageSize,
    this.size = 20,
    this.targetSize = 36,
    this.plateColor,
    this.plateSize,
  });

  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  final String tooltip;
  final String? imageAsset;
  final double? imageSize;
  final double size;
  final double targetSize;

  /// Optional round plate behind the glyph, e.g. the dictation button.
  final Color? plateColor;
  final double? plateSize;

  @override
  Widget build(BuildContext context) {
    final hasImage = imageAsset != null && imageAsset!.isNotEmpty;
    final visualSize = hasImage ? (imageSize ?? size) : size;
    final effectiveTargetSize = visualSize > targetSize
        ? visualSize
        : targetSize;
    final palette = OperitPalette.of(context);
    final plate = plateColor;
    final radius = BorderRadius.circular(
      plate == null ? 10 : effectiveTargetSize / 2,
    );
    final glyph = hasImage
        ? SizedBox(
            width: visualSize,
            height: visualSize,
            child: ResolvedThemeImage(
              resolver: ThemeAssetScope.of(context),
              reference: imageAsset!,
              fit: BoxFit.contain,
            ),
          )
        : Icon(icon, size: size, color: color);
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 600),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          splashFactory: NoSplash.splashFactory,
          overlayColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.pressed)) {
              return palette.ink.withValues(alpha: 0.10);
            }
            if (states.contains(WidgetState.hovered) ||
                states.contains(WidgetState.focused)) {
              return palette.ink.withValues(alpha: 0.05);
            }
            return Colors.transparent;
          }),
          child: SizedBox(
            width: effectiveTargetSize,
            height: effectiveTargetSize,
            child: Center(
              child: plate == null
                  ? glyph
                  : Container(
                      width: plateSize ?? effectiveTargetSize - 4,
                      height: plateSize ?? effectiveTargetSize - 4,
                      decoration: BoxDecoration(
                        color: plate,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: glyph,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shared circular action control for the Agent composer.
class ThemeComposerActionButton extends StatelessWidget {
  const ThemeComposerActionButton({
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
    this.buttonSize = 40,
    this.contentSize = 36,
    this.iconSize = 18,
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
  final double buttonSize;
  final double contentSize;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final hasImage = imageAsset != null && imageAsset!.isNotEmpty;
    final visualSize = hasImage ? (imageSize ?? contentSize) : contentSize;
    final outerSize = hasImage
        ? (visualSize > buttonSize ? visualSize : buttonSize)
        : buttonSize;
    final button = SizedBox(
      width: outerSize,
      height: outerSize,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          if (hasImage)
            Material(
              color: Colors.transparent,
              child: InkResponse(
                onTap: onPressed,
                radius: outerSize / 2,
                child: SizedBox(
                  width: outerSize,
                  height: outerSize,
                  child: Center(
                    child: SizedBox(
                      width: visualSize,
                      height: visualSize,
                      child: ResolvedThemeImage(
                        resolver: ThemeAssetScope.of(context),
                        reference: imageAsset!,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ),
              ),
            )
          else
            Material(
              color: background,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onPressed,
                child: SizedBox(
                  width: contentSize,
                  height: contentSize,
                  child: Icon(icon, size: iconSize, color: foreground),
                ),
              ),
            ),
          if (processing)
            Positioned.fill(
              child: IgnorePointer(
                child: CircularProgressIndicator(
                  value: progress,
                  strokeWidth: 2.4,
                  color: foreground.withValues(alpha: 0.9),
                  backgroundColor: foreground.withValues(alpha: 0.24),
                ),
              ),
            ),
        ],
      ),
    );
    return tooltip.isEmpty ? button : Tooltip(message: tooltip, child: button);
  }
}
