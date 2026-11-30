// ignore_for_file: file_names

import 'package:flutter/material.dart';

import '../../../theme/OperitTheme.dart';

/// The scrim the settings index lays over a custom background.
///
/// The index keeps every tile on one readable sheet, so it covers the wallpaper
/// with a translucent surface instead of letting it run at full strength under
/// the labels. The shared top bar has to continue that exact fill: when the bar
/// stayed transparent the wallpaper showed through the chrome at full strength
/// and the page started as a visibly darker sheet one hairline below it.
abstract final class SettingsIndexSurface {
  /// Opacity of the sheet over the wallpaper; the bar reuses the same value so
  /// the two fills line up pixel for pixel.
  static const double alpha = 0.72;

  /// Reports whether the index is currently covering a custom background.
  static bool isActive(BuildContext context) {
    final snapshot = OperitTheme.of(context).themePreferenceSnapshot;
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
}
