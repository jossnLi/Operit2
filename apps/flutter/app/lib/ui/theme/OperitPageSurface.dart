// ignore_for_file: file_names

import 'package:flutter/material.dart';

import 'OperitSurfaceScrim.dart';
import 'OperitTheme.dart';

/// Page-level theme plumbing shared by every pushed full-screen page.
///
/// The shell paints the wallpaper once behind the navigator, but a pushed page
/// is a leaf: nothing of the shell is behind it. Pages used to fall back to an
/// opaque `colorScheme.surface`, which is why a custom background, a transparent
/// surface or a dark theme looked like it "was not applied" on the deeper
/// screens. These two helpers keep every page on the same rule as the settings
/// index: wallpaper stays visible, the shared scrim keeps text readable, and a
/// solid theme keeps its own fill.
abstract final class OperitPageSurface {
  /// Colour a page should paint behind its content.
  ///
  /// Transparent while a wallpaper is active, because [backdrop] paints the
  /// photo and the scrim; otherwise the configured surface, with the same
  /// near-transparent treatment the settings index uses for transparent skins.
  static Color fill(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (OperitSurfaceScrim.isActive(context)) {
      return Colors.transparent;
    }
    final snapshot = OperitTheme.maybeOf(context)?.themePreferenceSnapshot;
    if (snapshot?.transparentSurfaceEnabled ?? false) {
      return scheme.surface.withValues(alpha: 0.04);
    }
    return scheme.surface;
  }

  /// Wraps a page so the configured wallpaper shows behind it.
  ///
  /// Returns the page untouched when no wallpaper is configured, so solid
  /// themes keep exactly the fill they had before.
  static Widget backdrop(BuildContext context, Widget page) {
    final snapshot = OperitTheme.maybeOf(context)?.themePreferenceSnapshot;
    if (snapshot == null || !OperitSurfaceScrim.isActive(context)) {
      return page;
    }
    return OperitThemeBackground(
      themePreferenceSnapshot: snapshot,
      child: page,
    );
  }

  /// Drains ink feedback on page chrome so taps never repaint a grey block over
  /// the wallpaper-backed surfaces.
  static Widget quietInk(BuildContext context, Widget child) {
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
