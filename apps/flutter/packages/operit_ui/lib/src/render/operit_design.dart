// ignore_for_file: file_names

import 'package:flutter/material.dart';

import '../icons/operit_icons.dart';

/// Shared radii for the refined application surfaces.
///
/// Every component reads from here so the transcript, the composer and the
/// settings pages cannot drift apart as they are tuned independently.
abstract final class OperitRadii {
  /// Card and inline-surface radius used by chat cards and settings groups.
  static const double surface = 18;

  /// Shell radius used by the composer and other large containers.
  static const double shell = 22;

  /// Message bubble radius.
  static const double bubble = 16;

  /// Control radius used by buttons and segmented controls.
  static const double control = 11;

  /// Pill radius that always resolves to a full capsule.
  static const double pill = 999;

  static const BorderRadius surfaceBorder = BorderRadius.all(
    Radius.circular(surface),
  );
  static const BorderRadius shellBorder = BorderRadius.all(
    Radius.circular(shell),
  );
  static const BorderRadius bubbleBorder = BorderRadius.all(
    Radius.circular(bubble),
  );
  static const BorderRadius controlBorder = BorderRadius.all(
    Radius.circular(control),
  );
}

/// Shared spacing rhythm; four pixels is the base unit.
abstract final class OperitSpacing {
  static const double hair = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 26;
}

/// Tone used by status pills, badges and inline notices.
enum OperitTone { neutral, accent, ok, warn, bad }

/// Concrete colors for one brightness, derived from the active [ColorScheme].
///
/// Nothing here is hard-coded white or black: a user palette or custom seed
/// color therefore keeps working, and light/dark switch automatically.
@immutable
class OperitPalette {
  const OperitPalette({
    required this.brightness,
    required this.page,
    required this.surface,
    required this.surfaceAlt,
    required this.line,
    required this.lineSoft,
    required this.ink,
    required this.ink2,
    required this.ink3,
    required this.accent,
    required this.accentSoft,
    required this.accentInk,
    required this.ok,
    required this.okSoft,
    required this.warn,
    required this.warnSoft,
    required this.bad,
    required this.badSoft,
    required this.shadow,
  });

  /// Resolves the palette for the current theme.
  factory OperitPalette.of(BuildContext context) {
    return OperitPalette.fromScheme(Theme.of(context).colorScheme);
  }

  /// Builds a palette from a color scheme without touching the tree.
  factory OperitPalette.fromScheme(ColorScheme scheme) {
    final isDark = scheme.brightness == Brightness.dark;
    final accent = scheme.primary;
    final ok = isDark ? const Color(0xFF6FD3A6) : const Color(0xFF16875A);
    final warn = isDark ? const Color(0xFFE8B464) : const Color(0xFFA06A12);
    return OperitPalette(
      brightness: scheme.brightness,
      page: scheme.surface,
      surface: isDark
          ? scheme.surfaceContainerLow
          : scheme.surfaceContainerLowest,
      surfaceAlt: isDark
          ? scheme.surfaceContainer
          : scheme.surfaceContainerLow,
      line: scheme.outlineVariant,
      lineSoft: scheme.outlineVariant.withValues(alpha: isDark ? 0.34 : 0.52),
      ink: scheme.onSurface,
      ink2: scheme.onSurfaceVariant,
      ink3: scheme.onSurfaceVariant.withValues(
        alpha: isDark ? 0.62 : 0.72,
      ),
      accent: accent,
      accentSoft: accent.withValues(alpha: isDark ? 0.16 : 0.09),
      accentInk: isDark ? accent : Color.alphaBlend(
        Colors.black.withValues(alpha: 0.16),
        accent,
      ),
      ok: ok,
      okSoft: ok.withValues(alpha: isDark ? 0.18 : 0.10),
      warn: warn,
      warnSoft: warn.withValues(alpha: isDark ? 0.18 : 0.10),
      bad: scheme.error,
      badSoft: scheme.error.withValues(alpha: isDark ? 0.18 : 0.09),
      shadow: isDark
          ? Colors.black.withValues(alpha: 0.4)
          : const Color(0xFF14161C).withValues(alpha: 0.06),
    );
  }

  final Brightness brightness;
  final Color page;
  final Color surface;
  final Color surfaceAlt;
  final Color line;
  final Color lineSoft;
  final Color ink;
  final Color ink2;
  final Color ink3;
  final Color accent;
  final Color accentSoft;
  final Color accentInk;
  final Color ok;
  final Color okSoft;
  final Color warn;
  final Color warnSoft;
  final Color bad;
  final Color badSoft;
  final Color shadow;

  bool get isDark => brightness == Brightness.dark;

  /// Foreground for one tone.
  Color tone(OperitTone tone) {
    return switch (tone) {
      OperitTone.neutral => ink2,
      OperitTone.accent => accent,
      OperitTone.ok => ok,
      OperitTone.warn => warn,
      OperitTone.bad => bad,
    };
  }

  /// Soft background paired with one tone.
  Color toneSurface(OperitTone tone) {
    return switch (tone) {
      OperitTone.neutral => surfaceAlt,
      OperitTone.accent => accentSoft,
      OperitTone.ok => okSoft,
      OperitTone.warn => warnSoft,
      OperitTone.bad => badSoft,
    };
  }

  /// The two-layer card shadow used by cards and the composer.
  List<BoxShadow> get cardShadow => <BoxShadow>[
    BoxShadow(
      color: shadow.withValues(alpha: isDark ? 0.34 : 0.04),
      blurRadius: 2,
      offset: const Offset(0, 1),
    ),
    BoxShadow(
      color: shadow.withValues(alpha: isDark ? 0.45 : 0.05),
      blurRadius: 18,
      offset: const Offset(0, 6),
    ),
  ];
}

/// Section card shared by the transcript surfaces and the settings pages.
///
/// Header follows one rule everywhere: a 28px icon block, a 13.5/600 title and
/// an optional 10px meta line. Collapsing keeps the scroll position stable.
class OperitSectionCard extends StatefulWidget {
  const OperitSectionCard({
    super.key,
    required this.title,
    required this.children,
    this.icon,
    this.meta,
    this.trailing,
    this.tone = OperitTone.accent,
    this.initiallyExpanded = true,
    this.expandable = false,
    this.contentPadding = const EdgeInsets.fromLTRB(14, 0, 14, 14),
  });

  final String title;
  final List<Widget> children;
  final IconData? icon;
  final String? meta;
  final Widget? trailing;
  final OperitTone tone;
  final bool initiallyExpanded;
  final bool expandable;
  final EdgeInsetsGeometry contentPadding;

  @override
  State<OperitSectionCard> createState() => _OperitSectionCardState();
}

class _OperitSectionCardState extends State<OperitSectionCard> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final radius = OperitRadii.surfaceBorder;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: radius,
        border: Border.all(color: palette.lineSoft, width: 1),
        boxShadow: palette.cardShadow,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _OperitSectionHeader(
              title: widget.title,
              icon: widget.icon,
              meta: widget.meta,
              trailing: widget.trailing,
              tone: widget.tone,
              expandable: widget.expandable,
              expanded: _expanded,
              onTap: widget.expandable
                  ? () => setState(() => _expanded = !_expanded)
                  : null,
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: _expanded
                  ? Padding(
                      padding: widget.contentPadding,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: widget.children,
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }
}

class _OperitSectionHeader extends StatelessWidget {
  const _OperitSectionHeader({
    required this.title,
    required this.icon,
    required this.meta,
    required this.trailing,
    required this.tone,
    required this.expandable,
    required this.expanded,
    required this.onTap,
  });

  final String title;
  final IconData? icon;
  final String? meta;
  final Widget? trailing;
  final OperitTone tone;
  final bool expandable;
  final bool expanded;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    final metaText = meta;
    final row = Padding(
      padding: const EdgeInsets.fromLTRB(14, 13, 12, 12),
      child: Row(
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: palette.toneSurface(tone),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 15, color: palette.tone(tone)),
            ),
            const SizedBox(width: OperitSpacing.sm + 2),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall?.copyWith(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: palette.ink,
                    height: 1.2,
                  ),
                ),
                if (metaText != null && metaText.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 3),
                  Text(
                    metaText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      height: 1.2,
                      color: palette.ink3,
                    ),
                  ),
                ],
              ],
            ),
          ),
          ?trailing,
          if (expandable)
            AnimatedRotation(
              turns: expanded ? 0.5 : 0,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              child: Icon(
                OperitIcons.expand_more_rounded,
                size: 18,
                color: palette.ink3,
              ),
            ),
        ],
      ),
    );
    if (onTap == null) {
      return row;
    }
    return InkWell(
      onTap: onTap,
      splashFactory: NoSplash.splashFactory,
      overlayColor: WidgetStatePropertyAll<Color>(
        palette.ink.withValues(alpha: 0.04),
      ),
      child: row,
    );
  }
}

/// Small capsule used for risk level, grant state and capability badges.
class OperitStatusChip extends StatelessWidget {
  const OperitStatusChip({
    super.key,
    required this.label,
    this.tone = OperitTone.neutral,
    this.icon,
    this.dot = false,
  });

  final String label;
  final OperitTone tone;
  final IconData? icon;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final color = palette.tone(tone);
    final iconData = icon;
    return Container(
      height: 21,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: palette.toneSurface(tone),
        borderRadius: BorderRadius.circular(OperitRadii.pill),
        border: Border.all(color: tone == OperitTone.neutral
            ? palette.lineSoft
            : color.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (dot)
            Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(3),
              ),
            )
          else if (iconData != null)
            Icon(iconData, size: 10.5, color: color),
          if (dot || iconData != null) const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              height: 1.1,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Selectable option row: a left accent bar plus a very light wash when chosen.
///
/// Used by the permission mode picker and by conversation-inline choice cards,
/// so an answer picked in chat and a mode picked in settings feel identical.
class OperitOptionRow extends StatelessWidget {
  const OperitOptionRow({
    super.key,
    required this.title,
    required this.description,
    required this.selected,
    required this.onTap,
    this.icon,
    this.trailing,
    this.dense = false,
  });

  final String title;
  final String description;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;
  final Widget? trailing;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    final radius = BorderRadius.circular(OperitRadii.control);
    final iconData = icon;
    return Semantics(
      button: true,
      selected: selected,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Material(
          color: selected ? palette.accentSoft : Colors.transparent,
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            splashFactory: InkSparkle.splashFactory,
            overlayColor: WidgetStatePropertyAll<Color>(
              palette.ink.withValues(alpha: 0.04),
            ),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOut,
              padding: EdgeInsets.fromLTRB(
                selected ? 12 : 14,
                dense ? 8 : 10,
                12,
                dense ? 8 : 10,
              ),
              decoration: BoxDecoration(
                borderRadius: radius,
                border: Border(
                  left: BorderSide(
                    // The selection signal is a 2px bar, not a border on all
                    // four sides, so a chosen row reads instantly at a glance.
                    color: selected ? palette.accent : Colors.transparent,
                    width: 2,
                  ),
                ),
              ),
              child: Row(
                children: <Widget>[
                  if (iconData != null) ...<Widget>[
                    Icon(
                      iconData,
                      size: 16,
                      color: selected ? palette.accent : palette.ink2,
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          title,
                          style: textTheme.bodyMedium?.copyWith(
                            fontSize: 13,
                            fontWeight: selected
                                ? FontWeight.w600
                                : FontWeight.w500,
                            color: palette.ink,
                            height: 1.25,
                          ),
                        ),
                        if (description.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 3),
                          Text(
                            description,
                            style: TextStyle(
                              fontSize: 11,
                              height: 1.4,
                              color: palette.ink3,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  trailing ??
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: selected
                              ? palette.accent
                              : Colors.transparent,
                          border: Border.all(
                            color: selected
                                ? palette.accent
                                : palette.line.withValues(alpha: 0.9),
                            width: 1.4,
                          ),
                        ),
                        child: selected
                            ? const Icon(
                                OperitIcons.check_rounded,
                                size: 9,
                                color: Colors.white,
                              )
                            : null,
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

/// Compact label/value row used by the runtime host summary.
class OperitInfoRow extends StatelessWidget {
  const OperitInfoRow({
    super.key,
    required this.label,
    required this.value,
    this.labelWidth = 92,
    this.valueColor,
  });

  final String label;
  final String value;
  final double labelWidth;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: labelWidth,
            child: Text(
              label,
              style: TextStyle(fontSize: 11.5, height: 1.4, color: palette.ink3),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: textTheme.bodySmall?.copyWith(
                fontSize: 12,
                height: 1.4,
                color: valueColor ?? palette.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One step of the permission chain: index dot, title, resolved value.
class OperitChainStep extends StatelessWidget {
  const OperitChainStep({
    super.key,
    required this.index,
    required this.title,
    required this.value,
    this.tone = OperitTone.accent,
    this.isLast = false,
  });

  final String index;
  final String title;
  final String value;
  final OperitTone tone;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final color = palette.tone(tone);
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 20,
                height: 20,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: palette.toneSurface(tone),
                  borderRadius: BorderRadius.circular(OperitRadii.pill),
                  border: Border.all(color: color.withValues(alpha: 0.22)),
                ),
                child: Text(
                  index,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    height: 1,
                    color: color,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.3,
                        fontWeight: FontWeight.w600,
                        color: palette.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      value,
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.45,
                        color: palette.ink3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (!isLast)
            Padding(
              padding: const EdgeInsets.only(left: 10, top: 3, bottom: 3),
              child: Container(
                width: 1,
                height: 8,
                color: palette.lineSoft,
              ),
            ),
        ],
      ),
    );
  }
}

/// Low-contrast icon action used under assistant replies.
class OperitIconAction extends StatelessWidget {
  const OperitIconAction({
    super.key,
    required this.icon,
    required this.tooltip,
    this.onTap,
    this.size = 15,
    this.targetSize = 30,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final double size;
  final double targetSize;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 600),
      child: InkResponse(
        onTap: onTap,
        radius: targetSize / 2,
        containedInkWell: false,
        highlightColor: palette.accentSoft,
        child: SizedBox(
          width: targetSize,
          height: targetSize,
          child: Icon(icon, size: size, color: palette.ink3),
        ),
      ),
    );
  }
}

/// Resolves the composer container paint, including the focus ring.
///
/// The composer keeps one container with two layers inside: the text layer on
/// top and the capability bar below. Focus only adds a 1.2px accent border and
/// a soft halo, so the box never jumps in size while typing.
BoxDecoration operitComposerDecoration(
  BuildContext context, {
  required bool focused,
  required BorderRadius borderRadius,
  Color? backgroundColor,
  bool floating = true,
}) {
  final palette = OperitPalette.of(context);
  final base = backgroundColor ??
      Color.alphaBlend(
        palette.surfaceAlt.withValues(alpha: 0.55),
        palette.surface,
      );
  return BoxDecoration(
    color: base,
    borderRadius: borderRadius,
    border: Border.all(
      color: focused
          ? palette.accent.withValues(alpha: 0.55)
          : palette.line.withValues(alpha: floating ? 0.5 : 0.34),
      width: focused ? 1.2 : 1,
    ),
    boxShadow: floating
        ? <BoxShadow>[
            if (focused)
              BoxShadow(
                color: palette.accent.withValues(alpha: 0.16),
                blurRadius: 18,
                spreadRadius: 1,
                offset: const Offset(0, 0),
              ),
            ...palette.cardShadow,
          ]
        : null,
  );
}
