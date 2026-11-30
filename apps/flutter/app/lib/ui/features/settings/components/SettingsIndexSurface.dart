// ignore_for_file: file_names

import 'package:flutter/material.dart';

import '../../../theme/OperitSurfaceScrim.dart';

/// The scrim the settings index lays over a custom background.
///
/// The index keeps every tile on one readable sheet, so it covers the wallpaper
/// with a translucent surface instead of letting it run at full strength under
/// the labels. The shared top bar has to continue that exact fill: when the bar
/// stayed transparent the wallpaper showed through the chrome at full strength
/// and the page started as a visibly darker sheet one hairline below it.
///
/// The colour itself lives in [OperitSurfaceScrim] now, because every settings
/// page needs the same sheet, not just the index.
abstract final class SettingsIndexSurface {
  /// Opacity of the sheet over the wallpaper; the bar reuses the same value so
  /// the two fills line up pixel for pixel.
  static const double alpha = OperitSurfaceScrim.alpha;

  /// Reports whether the index is currently covering a custom background.
  static bool isActive(BuildContext context) =>
      OperitSurfaceScrim.isActive(context);

  /// Returns the sheet colour, or null when no background is being covered.
  static Color? colorOf(BuildContext context) =>
      OperitSurfaceScrim.colorOf(context);
}
