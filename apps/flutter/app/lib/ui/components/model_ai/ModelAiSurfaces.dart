// ignore_for_file: file_names

import 'package:flutter/material.dart';

import '../../theme/OperitGlassSurface.dart';
import '../../theme/OperitSurfaceScrim.dart';
import '../../theme/OperitTheme.dart';
import 'ModelAiIcons.dart';

/// Shared rhythm for every model and AI surface.
///
/// Keeping these numbers here makes the module read as one product instead of
/// six pages that each picked their own card inset.
abstract final class ModelAiMetrics {
  static const double pagePadding = 20;
  static const double maxContentWidth = 880;
  static const double sectionGap = 24;
  static const double cardRadius = 20;
  static const double cardPadding = 16;
  static const double rowHorizontal = 14;
  static const double rowVertical = 14;
  static const double iconSize = 36;
  static const double iconRadius = 11;
}

/// Resolved colors for the model and AI surfaces.
///
/// Surfaces intentionally come from the live [ColorScheme] so the module
/// follows custom palettes, transparent-surface settings and both brightnesses.
class ModelAiPalette {
  const ModelAiPalette({
    required this.background,
    required this.group,
    required this.inset,
    required this.border,
    required this.text,
    required this.textSecondary,
    required this.textTertiary,
    required this.accent,
    required this.accentTint,
    required this.success,
    required this.warning,
    required this.danger,
  });

  factory ModelAiPalette.of(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ModelAiPalette(
      background: scheme.surface,
      // One step above the page, so grouped cards have a readable edge in both
      // themes without falling back to a hard-coded grey.
      group: scheme.surfaceContainerHigh,
      inset: scheme.surfaceContainerHighest,
      border: scheme.outlineVariant,
      text: scheme.onSurface,
      textSecondary: scheme.onSurfaceVariant,
      textTertiary: scheme.onSurfaceVariant.withValues(alpha: 0.68),
      accent: scheme.primary,
      accentTint: scheme.primaryContainer,
      // Material has no semantic success/warning role; these stay functional
      // colors while everything structural follows the configured scheme.
      success: dark ? const Color(0xFF6ED79A) : const Color(0xFF11845B),
      warning: dark ? const Color(0xFFE6B45B) : const Color(0xFF9A6700),
      danger: scheme.error,
    );
  }

  final Color background;
  final Color group;
  final Color inset;
  final Color border;
  final Color text;
  final Color textSecondary;
  final Color textTertiary;
  final Color accent;
  final Color accentTint;
  final Color success;
  final Color warning;
  final Color danger;

  double get cardRadius => ModelAiMetrics.cardRadius;
}

/// Removes ink feedback inside model and AI surfaces.
///
/// Tabs, header actions and rows sit on already-quiet surfaces, so the default
/// splash/hover block reads as a stray grey shape (a circle behind an icon, a
/// rounded block behind a tab). Every page and embedded panel wraps its subtree
/// in this so tapping never repaints the background.
class ModelAiInkSurface extends StatelessWidget {
  const ModelAiInkSurface({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(
        splashFactory: NoSplash.splashFactory,
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        hoverColor: Colors.transparent,
        focusColor: Colors.transparent,
      ),
      child: child,
    );
  }
}

/// Shared page frame for every full-screen model and AI surface.
///
/// The app bar is transparent and elevation-free so the wallpaper and the
/// configured surface treatment run edge to edge instead of ending at a flat
/// grey band under the title.
class ModelAiPageScaffold extends StatelessWidget {
  const ModelAiPageScaffold({
    super.key,
    required this.title,
    required this.body,
    this.actions = const <Widget>[],
    this.leading,
    this.bottomNavigationBar,
  });

  final String title;
  final Widget body;
  final List<Widget> actions;
  final Widget? leading;
  final Widget? bottomNavigationBar;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    final snapshot = OperitTheme.of(context).themePreferenceSnapshot;
    // A wallpaper is painted by the shell behind the settings panes, but a
    // pushed page is a leaf of the navigator: nothing is behind it. Paint the
    // same backdrop here so the page keeps the glass treatment it inherits
    // instead of falling back to an opaque sheet.
    final wallpaper =
        snapshot.useBackgroundImage &&
        (snapshot.backgroundImageUri?.trim().isNotEmpty ?? false);
    final transparentSurface = snapshot.transparentSurfaceEnabled;
    final Color pageFill;
    if (wallpaper) {
      pageFill = palette.background.withValues(alpha: OperitSurfaceScrim.alpha);
    } else if (transparentSurface) {
      pageFill = palette.background.withValues(alpha: 0.04);
    } else {
      pageFill = palette.background;
    }
    final scaffold = Scaffold(
      backgroundColor: wallpaper ? Colors.transparent : pageFill,
      bottomNavigationBar: bottomNavigationBar,
      appBar: AppBar(
        backgroundColor: wallpaper ? Colors.transparent : pageFill,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 52,
        titleSpacing: 0,
        leading:
            leading ??
            IconButton(
              tooltip: '返回',
              icon: const Icon(ModelAiIcons.back, size: 22),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: palette.text,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.2,
          ),
        ),
        actions: <Widget>[...actions, const SizedBox(width: 8)],
      ),
      body: ModelAiInkSurface(child: body),
    );
    if (!wallpaper) {
      return scaffold;
    }
    return OperitThemeBackground(
      themePreferenceSnapshot: snapshot,
      child: scaffold,
    );
  }
}

/// Floating action footer shared by full-screen editors.
///
/// It deliberately uses the same glass surface as the page cards instead of an
/// opaque scaffold colour, so light and transparent-surface themes keep the
/// wallpaper visible and the footer readable.
class ModelAiBottomBar extends StatelessWidget {
  const ModelAiBottomBar({super.key, required this.child, this.hint});

  final Widget child;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
        child: OperitGlassSurface(
          color: OperitSurfaceScrim.panelTint(context),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: OperitSurfaceScrim.panelBorder(context)),
          layer: OperitGlassSurfaceLayer.card,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (hint != null) ...<Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(6, 0, 6, 9),
                    child: Text(
                      hint!,
                      // Notes sit under a full-width bar, so they read as a
                      // caption for the whole row instead of one side of it.
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: palette.textTertiary,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
                child,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A grouped settings card with an optional title and trailing action.
///
/// The card is rendered through [OperitGlassSurface] so the wallpaper and the
/// "transparent surface" preference keep working instead of being covered by
/// an opaque panel.
class ModelAiSection extends StatelessWidget {
  const ModelAiSection({
    super.key,
    this.title,
    this.subtitle,
    this.action,
    required this.child,
    this.padding = const EdgeInsets.all(ModelAiMetrics.cardPadding),
  });

  final String? title;
  final String? subtitle;
  final Widget? action;
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (title != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 0, 2, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        title!,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: palette.textSecondary,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.1,
                        ),
                      ),
                      if (subtitle != null) ...<Widget>[
                        const SizedBox(height: 3),
                        Text(
                          subtitle!,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: palette.textTertiary,
                                height: 1.4,
                              ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (action != null) ...<Widget>[
                  const SizedBox(width: 8),
                  action!,
                ],
              ],
            ),
          ),
        OperitGlassSurface(
          color: OperitSurfaceScrim.panelTint(context),
          borderRadius: BorderRadius.circular(ModelAiMetrics.cardRadius),
          border: Border.all(color: OperitSurfaceScrim.panelBorder(context)),
          layer: OperitGlassSurfaceLayer.card,
          child: Padding(padding: padding, child: child),
        ),
      ],
    );
  }
}

/// A single settings row with an optional semantic icon tile or custom leading.
/// The small caps label that opens an un-carded group.
///
/// Every model page shares this rhythm so a group of rows opens the same way
/// whether the page is the home, a generation form or a diagnostics report.
class ModelAiSectionLabel extends StatelessWidget {
  const ModelAiSectionLabel({
    super.key,
    required this.title,
    this.action,
    this.subtitle,
  });

  final String title;
  final Widget? action;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 20, 6, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 12.2,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.3,
                    color: palette.textTertiary,
                  ),
                ),
              ),
              ?action,
            ],
          ),
          if (subtitle != null) ...<Widget>[
            const SizedBox(height: 5),
            Text(
              subtitle!,
              style: TextStyle(
                fontSize: 10.4,
                height: 1.45,
                color: palette.textTertiary.withValues(alpha: 0.85),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class ModelAiRow extends StatelessWidget {
  const ModelAiRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.showChevron = true,
    this.tone = ModelAiIconTone.neutral,
    this.enabled = true,
    this.dense = false,
    this.leading,
    this.titleTrailing,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool showChevron;
  final ModelAiIconTone tone;
  final bool enabled;
  final bool dense;

  /// Replaces the icon tile with an official provider logo or another leading.
  final Widget? leading;

  /// Small widget kept on the title line, such as a "默认" badge.
  final Widget? titleTrailing;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    final content = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: ModelAiMetrics.rowHorizontal,
        vertical: dense ? 10 : ModelAiMetrics.rowVertical,
      ),
      child: Row(
        children: <Widget>[
          leading ?? ModelAiIconTile(icon: icon, tone: tone),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: enabled ? palette.text : palette.textTertiary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (titleTrailing != null) ...<Widget>[
                      const SizedBox(width: 6),
                      titleTrailing!,
                    ],
                  ],
                ),
                if (subtitle != null) ...<Widget>[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: palette.textTertiary,
                      height: 1.38,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...<Widget>[
            const SizedBox(width: 10),
            trailing!,
          ],
          if (showChevron && onTap != null) ...<Widget>[
            const SizedBox(width: 4),
            Icon(ModelAiIcons.chevron, size: 18, color: palette.textTertiary),
          ],
        ],
      ),
    );
    if (onTap == null || !enabled) {
      return content;
    }
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: content,
    );
  }
}

/// Semantic icon background roles shared by every model and AI page.
enum ModelAiIconTone { neutral, blue, green, amber, red }

class ModelAiIconTile extends StatelessWidget {
  const ModelAiIconTile({
    super.key,
    required this.icon,
    this.tone = ModelAiIconTone.neutral,
    this.size = ModelAiMetrics.iconSize,
  });

  final IconData icon;
  final ModelAiIconTone tone;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    final foreground = switch (tone) {
      ModelAiIconTone.blue => palette.accent,
      ModelAiIconTone.green => palette.success,
      ModelAiIconTone.amber => palette.warning,
      ModelAiIconTone.red => palette.danger,
      ModelAiIconTone.neutral => palette.textSecondary,
    };
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: palette.inset.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(ModelAiMetrics.iconRadius),
        border: Border.all(color: palette.border.withValues(alpha: 0.42)),
      ),
      alignment: Alignment.center,
      child: Icon(icon, size: size * 0.5, color: foreground),
    );
  }
}

/// Compact status label used for connection, plan and validation results.
///
/// Tags and badges are text-only: an icon inside a pill adds noise and makes
/// short states read like buttons.
class ModelAiStatusPill extends StatelessWidget {
  const ModelAiStatusPill({
    super.key,
    required this.label,
    this.tone = ModelAiStatusTone.neutral,
    this.compact = false,
  });

  final String label;
  final ModelAiStatusTone tone;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    final (background, foreground) = switch (tone) {
      ModelAiStatusTone.success => (
        palette.success.withValues(alpha: 0.13),
        palette.success,
      ),
      ModelAiStatusTone.warning => (
        palette.warning.withValues(alpha: 0.13),
        palette.warning,
      ),
      ModelAiStatusTone.danger => (
        palette.danger.withValues(alpha: 0.12),
        palette.danger,
      ),
      ModelAiStatusTone.accent => (palette.accentTint, palette.accent),
      ModelAiStatusTone.neutral => (
        palette.inset.withValues(alpha: 0.72),
        palette.textSecondary,
      ),
    };
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 9,
        vertical: compact ? 2 : 4,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

enum ModelAiStatusTone { neutral, success, warning, danger, accent }

/// Inline error surface for load failures without a modal dialog.
class ModelAiInlineError extends StatelessWidget {
  const ModelAiInlineError({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.danger.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.danger.withValues(alpha: 0.22)),
      ),
      child: Row(
        children: <Widget>[
          Icon(ModelAiIcons.error, color: palette.danger, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: palette.danger,
                height: 1.4,
              ),
            ),
          ),
          if (onRetry != null)
            ModelAiTextAction(
              label: '重试',
              color: palette.danger,
              onPressed: onRetry,
            ),
        ],
      ),
    );
  }
}

/// In-page destructive confirmation; keeps destructive actions out of dialogs.
class ModelAiInlineConfirm extends StatelessWidget {
  const ModelAiInlineConfirm({
    super.key,
    required this.title,
    required this.message,
    required this.onCancel,
    required this.onConfirm,
    this.confirmLabel = '确认',
  });

  final String title;
  final String message;
  final VoidCallback onCancel;
  final VoidCallback onConfirm;
  final String confirmLabel;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.danger.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.danger.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(ModelAiIcons.warning, size: 18, color: palette.danger),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: palette.danger,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            message,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: palette.textSecondary,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: <Widget>[
              ModelAiTextAction(label: '取消', onPressed: onCancel),
              const SizedBox(width: 10),
              ModelAiTextAction(
                label: confirmLabel,
                color: palette.danger,
                onPressed: onConfirm,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A compact quick-action tile used by the overview grid.
class ModelAiToolTile extends StatelessWidget {
  const ModelAiToolTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.tone = ModelAiIconTone.neutral,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final ModelAiIconTone tone;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return OperitGlassSurface(
      color: palette.group,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: palette.border.withValues(alpha: 0.48)),
      layer: OperitGlassSurfaceLayer.card,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Row(
                children: <Widget>[
                  ModelAiIconTile(icon: icon, tone: tone, size: 34),
                  const Spacer(),
                  Icon(
                    ModelAiIcons.chevron,
                    size: 16,
                    color: palette.textTertiary,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: palette.text,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: palette.textTertiary,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Small label + value block for metadata inside a page.
class ModelAiMeta extends StatelessWidget {
  const ModelAiMeta({
    super.key,
    required this.label,
    required this.value,
    this.icon,
  });

  final String label;
  final String value;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            if (icon != null) ...<Widget>[
              Icon(icon, size: 13, color: palette.textTertiary),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: palette.textTertiary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          value,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: palette.text, height: 1.4),
        ),
      ],
    );
  }
}

/// Emphasis of an inline action inside a section header.
enum ModelAiActionEmphasis { quiet, primary }

/// A quiet inline action: a glyph and a label, never a filled control.
///
/// The module drops Material's filled and tonal buttons so a section header
/// keeps one optical weight and the action inherits the live palette instead
/// of the global button theme.
class ModelAiTextAction extends StatelessWidget {
  const ModelAiTextAction({
    super.key,
    required this.label,
    this.icon,
    this.busy = false,
    this.onPressed,
    this.emphasis = ModelAiActionEmphasis.quiet,
    this.color,
  });

  final String label;
  final IconData? icon;
  final bool busy;
  final VoidCallback? onPressed;
  final ModelAiActionEmphasis emphasis;

  /// Overrides the label colour, so a destructive action can stay text-only
  /// instead of turning into a filled red button.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    final enabled = onPressed != null && !busy;
    final base =
        color ??
        (emphasis == ModelAiActionEmphasis.primary
            ? palette.accent
            : palette.textSecondary);
    final resolved = enabled
        ? base
        : palette.textTertiary.withValues(alpha: 0.6);
    return Semantics(
      button: true,
      enabled: enabled,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: enabled ? onPressed : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (busy)
                  SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.6,
                      color: resolved,
                    ),
                  )
                else if (icon != null)
                  Icon(icon, size: 14, color: resolved),
                if (busy || icon != null) const SizedBox(width: 5),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.2,
                    fontWeight: FontWeight.w600,
                    color: resolved,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The single primary action of a model page: a 46-high ink capsule.
///
/// Filled with the foreground token so it reads as ink on paper rather than a
/// brand-coloured Material button, and it keeps the bottom bar's flat weight.
class ModelAiPrimaryAction extends StatelessWidget {
  const ModelAiPrimaryAction({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.busy = false,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    final enabled = onPressed != null && !busy;
    final foreground = palette.background;
    return Semantics(
      button: true,
      enabled: enabled,
      child: Material(
        color: enabled ? palette.text : palette.text.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: enabled ? onPressed : null,
          child: SizedBox(
            height: 46,
            child: Center(
              child: busy
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.8,
                        color: foreground,
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        if (icon != null) ...<Widget>[
                          Icon(icon, size: 16, color: foreground),
                          const SizedBox(width: 7),
                        ],
                        Text(
                          label,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.1,
                            color: foreground,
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

/// The secondary counterpart of [ModelAiPrimaryAction]: a hairline capsule.
///
/// Pairing one ink capsule with one hairline capsule keeps a two-action row
/// monochrome instead of mixing a filled and a Material outlined button.
class ModelAiOutlineAction extends StatelessWidget {
  const ModelAiOutlineAction({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.busy = false,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    final enabled = onPressed != null && !busy;
    final foreground = enabled
        ? palette.textSecondary
        : palette.textTertiary.withValues(alpha: 0.6);
    return Semantics(
      button: true,
      enabled: enabled,
      child: Material(
        color: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
          side: BorderSide(color: palette.border.withValues(alpha: 0.6)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: enabled ? onPressed : null,
          child: SizedBox(
            height: 46,
            child: Center(
              child: busy
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.8,
                        color: foreground,
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        if (icon != null) ...<Widget>[
                          Icon(icon, size: 16, color: foreground),
                          const SizedBox(width: 7),
                        ],
                        Text(
                          label,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.1,
                            color: foreground,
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
