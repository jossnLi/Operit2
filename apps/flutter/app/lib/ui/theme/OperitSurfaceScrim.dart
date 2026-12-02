// ignore_for_file: file_names

import 'package:flutter/material.dart';

import 'OperitTheme.dart';

/// The single sheet every page lays over a custom background image.
///
/// With a wallpaper on, the shell paints the page colour as transparent so the
/// photo can show through. Pages that do not cover it themselves end up with an
/// unbounded photo behind a column of opaque cards, which reads as "the theme
/// was not applied here". Every surface that wants the wallpaper to stay in the
/// background drops this scrim underneath its content, and the shared top bar
/// reuses the very same colour so chrome and body never split into two fills.
abstract final class OperitSurfaceScrim {
  /// Opacity of the sheet over the wallpaper. Shared by page bodies, the top
  /// bar and the wide-layout side rail so all three line up pixel for pixel.
  static const double alpha = 0.72;

  /// Reports whether a custom background image is currently visible.
  ///
  /// Returns false outside an [OperitTheme] scope instead of throwing: shared
  /// dialog surfaces are also mounted in tests and rescue routes that never
  /// install the theme controller, and they simply have no wallpaper there.
  static bool isActive(BuildContext context) {
    final controller = OperitTheme.maybeOf(context);
    if (controller == null) {
      return false;
    }
    final snapshot = controller.themePreferenceSnapshot;
    return snapshot.useBackgroundImage &&
        (snapshot.backgroundImageUri?.isNotEmpty ?? false);
  }

  /// Returns the sheet colour, or null when no background is being covered.
  static Color? colorOf(BuildContext context) {
    if (!isActive(context)) {
      return null;
    }
    return Theme.of(context).colorScheme.surface.withValues(alpha: alpha);
  }

  /// Wraps [child] in the sheet, or returns it untouched without a wallpaper.
  static Widget wrap(
    BuildContext context, {
    required Widget child,
    Color? color,
  }) {
    final sheet = color ?? colorOf(context);
    if (sheet == null) {
      return child;
    }
    return ColoredBox(color: sheet, child: child);
  }

  /// Fill of a panel that sits on the sheet — the same frosted tint the
  /// settings index gives its tiles, so detail pages carried the identical
  /// card texture instead of an opaque slab punched into the wallpaper.
  static Color panelTint(BuildContext context) {
    return Theme.of(
      context,
    ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.28);
  }

  /// Hairline that matches [panelTint].
  static Color panelBorder(BuildContext context) {
    return Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.35);
  }
}
