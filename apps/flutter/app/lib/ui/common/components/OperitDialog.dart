// ignore_for_file: file_names

import 'package:flutter/material.dart';

import 'package:operit2/ui/common/icons/operit_icons.dart';
import 'package:operit2/ui/theme/OperitGlassSurface.dart';
import 'package:operit2/ui/theme/OperitSurfaceScrim.dart';
import 'package:operit_ui/operit_ui.dart' show OperitPalette;

/// The one surface every dialog and sheet stands on.
///
/// It is drawn as a frosted card instead of a Material dialog so a wallpaper
/// stays visible through the barrier and the chrome matches the page behind
/// it, in light, dark and custom-accent themes alike.
class OperitDialogSurface extends StatelessWidget {
  const OperitDialogSurface({
    super.key,
    required this.child,
    this.maxWidth = 420,
    this.maxHeight,
    this.radius = 20,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final double maxWidth;
  final double? maxHeight;
  final double radius;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final overWallpaper = OperitSurfaceScrim.isActive(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: maxWidth,
            maxHeight: maxHeight ?? MediaQuery.sizeOf(context).height * 0.82,
          ),
          child: OperitGlassSurface(
            color: overWallpaper
                ? colorScheme.surface.withValues(alpha: 0.92)
                : colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: OperitSurfaceScrim.panelBorder(context)),
            layer: OperitGlassSurfaceLayer.card,
            clip: true,
            // Material widgets (dropdowns, text fields, ink) need an ancestor
            // even when the surface itself is a frosted card.
            child: Material(
              type: MaterialType.transparency,
              child: Padding(padding: padding, child: child),
            ),
          ),
        ),
      ),
    );
  }
}

/// Pushes one custom dialog route with a soft lift instead of the platform
/// dialog, so every confirmation in the app shares the same motion and surface.
Future<T?> showOperitDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  bool useRootNavigator = true,
  bool useSafeArea = true,
  RouteSettings? routeSettings,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black.withValues(alpha: 0.28),
    useRootNavigator: useRootNavigator,
    routeSettings: routeSettings,
    transitionDuration: const Duration(milliseconds: 160),
    pageBuilder: (context, _, _) {
      final content = builder(context);
      // Full-bleed editors own their own Scaffold and manage their own insets.
      return useSafeArea ? SafeArea(child: content) : content;
    },
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.97, end: 1).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// Pushes one custom sheet route from the bottom edge.
Future<T?> showOperitSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  bool useRootNavigator = true,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black.withValues(alpha: 0.28),
    useRootNavigator: useRootNavigator,
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (context, _, _) =>
        Align(alignment: Alignment.bottomCenter, child: builder(context)),
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.06),
          end: Offset.zero,
        ).animate(curved),
        child: FadeTransition(opacity: curved, child: child),
      );
    },
  );
}

/// Title, one line of consequences, and a paired decision.
class OperitConfirmDialog extends StatelessWidget {
  const OperitConfirmDialog({
    super.key,
    required this.title,
    required this.message,
    required this.confirmLabel,
    this.cancelLabel,
    this.destructive = false,
    this.confirmValue = true,
    this.cancelValue,
    this.confirmEnabled = true,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final String? cancelLabel;
  final bool destructive;
  final Object? confirmValue;
  final Object? cancelValue;

  /// Keeps the destructive side inert until the pending condition clears.
  final bool confirmEnabled;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = OperitPalette.of(context);
    final l10nCancel = MaterialLocalizations.of(context).cancelButtonLabel;
    return OperitDialogSurface(
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            title,
            style: TextStyle(
              fontSize: 15,
              height: 1.3,
              fontWeight: FontWeight.w600,
              letterSpacing: 0,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          Flexible(
            child: SingleChildScrollView(
              child: Text(
                message,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.6,
                  color: palette.ink2,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: <Widget>[
              OperitDialogButton(
                label: cancelLabel ?? l10nCancel,
                onTap: () => Navigator.of(context).pop(cancelValue),
              ),
              const SizedBox(width: 16),
              OperitDialogButton(
                label: confirmLabel,
                primary: true,
                destructive: destructive,
                onTap: confirmEnabled
                    ? () => Navigator.of(context).pop(confirmValue)
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The paired decision every dialog and sheet footer shares.
///
/// The primary side is a short pill, the secondary side a bare text action, so
/// a footer never reads as two equal grey blocks.
class OperitDialogButton extends StatelessWidget {
  const OperitDialogButton({
    super.key,
    required this.label,
    required this.onTap,
    this.primary = false,
    this.destructive = false,
  });

  final String label;
  final VoidCallback? onTap;
  final bool primary;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = OperitPalette.of(context);
    final disabled = onTap == null;
    final Color fill;
    final Color text;
    if (primary && destructive) {
      fill = colorScheme.error;
      text = colorScheme.onError;
    } else if (primary) {
      fill = palette.ink;
      text = palette.page;
    } else {
      fill = Colors.transparent;
      text = palette.ink2;
    }
    final effectiveFill = disabled && primary
        ? fill.withValues(alpha: 0.2)
        : fill;
    final effectiveText = disabled ? text.withValues(alpha: 0.35) : text;
    return Material(
      color: effectiveFill,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        borderRadius: BorderRadius.circular(17),
        onTap: onTap,
        child: SizedBox(
          height: 34,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: primary ? 16 : 10),
            child: Center(
              widthFactor: 1,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.2,
                  fontWeight: FontWeight.w600,
                  color: effectiveText,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class OperitDialogScaffold extends StatelessWidget {
  /// Creates the shared dialog shell with bounded or expanding content.
  const OperitDialogScaffold({
    super.key,
    required this.title,
    required this.child,
    this.actions = const <Widget>[],
    this.icon,
    this.maxWidth = 560,
    this.maxHeight,
    this.expandContent = true,
    this.contentPadding = const EdgeInsets.fromLTRB(24, 16, 24, 20),
    this.actionsPadding = const EdgeInsets.fromLTRB(24, 0, 24, 20),
    this.titleActions = const <Widget>[],
    this.showCloseButton = false,
    this.closeButtonEnabled = true,
    this.onClose,
  });

  final String title;
  final Widget child;
  final List<Widget> actions;
  final Widget? icon;
  final double maxWidth;
  final double? maxHeight;

  /// Whether bounded content fills the available height instead of wrapping.
  final bool expandContent;
  final EdgeInsetsGeometry contentPadding;
  final EdgeInsetsGeometry actionsPadding;
  final List<Widget> titleActions;
  final bool showCloseButton;
  final bool closeButtonEnabled;
  final VoidCallback? onClose;

  /// Builds the common dialog header, flexible content, and action bar.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final palette = OperitPalette.of(context);
    final dialogTheme = DialogTheme.of(context);
    return OperitDialogSurface(
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      radius: dialogTheme.shape is RoundedRectangleBorder
          ? ((dialogTheme.shape as RoundedRectangleBorder).borderRadius
                .resolve(Directionality.of(context))
                .topLeft
                .x)
          : 20,
      child: Column(
        mainAxisSize: maxHeight == null || !expandContent
            ? MainAxisSize.min
            : MainAxisSize.max,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 22, 16, 12),
            child: Row(
              children: <Widget>[
                if (icon != null) ...<Widget>[
                  IconTheme.merge(
                    data: IconThemeData(color: palette.ink3),
                    child: icon!,
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.3,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ),
                for (final action in titleActions) action,
                if (showCloseButton)
                  IconButton(
                    tooltip: MaterialLocalizations.of(
                      context,
                    ).closeButtonTooltip,
                    onPressed: closeButtonEnabled
                        ? onClose ?? () => Navigator.of(context).maybePop()
                        : null,
                    icon: const Icon(OperitIcons.close_rounded),
                  ),
              ],
            ),
          ),
          Flexible(
            fit: maxHeight != null && expandContent
                ? FlexFit.tight
                : FlexFit.loose,
            // Wrap-content dialogs still need a bounded, scrollable body
            // when the window shrinks or the keyboard is visible.
            child: maxHeight == null
                ? SingleChildScrollView(
                    primary: false,
                    padding: contentPadding,
                    child: child,
                  )
                : Padding(padding: contentPadding, child: child),
          ),
          if (actions.isNotEmpty) ...<Widget>[
            OperitDialogActionBar(padding: actionsPadding, children: actions),
          ],
        ],
      ),
    );
  }
}

class OperitDialogActionBar extends StatelessWidget {
  const OperitDialogActionBar({
    super.key,
    required this.children,
    this.padding = const EdgeInsets.fromLTRB(24, 12, 24, 20),
  });

  final List<Widget> children;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: Wrap(
          spacing: 12,
          runSpacing: 8,
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: children,
        ),
      ),
    );
  }
}

/// The one bottom sheet shell: grab handle, title row, body and footer.
///
/// Sheets used to be either an M3 [showModalBottomSheet] with square corners and
/// platform chrome, or a hand-rolled column that re-invented the drag handle.
/// This keeps the rounded top, the handle and the title in one place so the
/// theme and an enabled wallpaper reach every sheet the same way.
class OperitSheetSurface extends StatelessWidget {
  const OperitSheetSurface({
    super.key,
    required this.title,
    required this.child,
    this.footer,
    this.showCloseButton = true,
    this.titleActions = const <Widget>[],
    this.maxHeightFactor = 0.82,
    this.maxWidth = 560,
    this.padding = EdgeInsets.zero,
  });

  final String title;
  final Widget child;

  /// Pinned below the body so a scrolling list never hides the way out.
  final Widget? footer;
  final bool showCloseButton;

  /// Extra title-row actions placed before the close button.
  final List<Widget> titleActions;

  /// Fraction of the screen height a long list may claim before it scrolls.
  final double maxHeightFactor;
  final double maxWidth;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final overWallpaper = OperitSurfaceScrim.isActive(context);
    final footerChild = footer;
    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: maxWidth,
          maxHeight: MediaQuery.sizeOf(context).height * maxHeightFactor,
        ),
        child: OperitGlassSurface(
          color: overWallpaper
              ? colorScheme.surface.withValues(alpha: 0.94)
              : colorScheme.surfaceContainerLow,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          border: Border.all(color: OperitSurfaceScrim.panelBorder(context)),
          layer: OperitGlassSurfaceLayer.card,
          clip: true,
          child: Material(
            type: MaterialType.transparency,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: padding,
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
                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 12, 12, 8),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          for (final action in titleActions) action,
                          if (showCloseButton)
                            IconButton(
                              tooltip: MaterialLocalizations.of(
                                context,
                              ).closeButtonTooltip,
                              onPressed: () => Navigator.of(context).maybePop(),
                              icon: const Icon(OperitIcons.close_rounded),
                            ),
                        ],
                      ),
                    ),
                    Flexible(child: child),
                    if (footerChild != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
                        child: footerChild,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One 52-high row inside [OperitSheetSurface].
class OperitSheetAction extends StatelessWidget {
  const OperitSheetAction({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.trailing,
    this.destructive = false,
    this.showDivider = true,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final Widget? trailing;
  final bool destructive;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final color = destructive ? colorScheme.error : colorScheme.onSurface;
    final glyph = icon;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (showDivider)
          Container(
            height: 0.8,
            color: colorScheme.outlineVariant.withValues(alpha: 0.35),
          ),
        InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 52,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: Row(
                children: <Widget>[
                  if (glyph != null) ...<Widget>[
                    Icon(glyph, size: 18, color: color),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        color: color,
                      ),
                    ),
                  ),
                  if (trailing case final trailingWidget?) ...[
                    const SizedBox(width: 12),
                    trailingWidget,
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
