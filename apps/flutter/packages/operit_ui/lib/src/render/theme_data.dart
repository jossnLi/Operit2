import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../model/theme_preference_snapshot.dart';

/// Builds Material theme data for the effective user theme state.
ThemeData buildOperitThemeData(
  ColorScheme colorScheme,
  ThemePreferenceSnapshot themePreferenceSnapshot, {
  required String fontFamily,
  required List<String> fontFamilyFallback,
}) {
  final typography = Typography.material2021();
  final backgroundVisible =
      themePreferenceSnapshot.useBackgroundImage &&
      themePreferenceSnapshot.backgroundImageUri != null &&
      themePreferenceSnapshot.backgroundImageUri!.isNotEmpty;
  final appBarBackgroundColor =
      backgroundVisible || themePreferenceSnapshot.transparentSurfaceEnabled
      ? Colors.transparent
      : colorScheme.surface;
  // Overlays follow the same rule as pages: translucent over wallpaper and
  // transparent-skin themes, opaque only for solid themes.
  final overlayBackground =
      backgroundVisible || themePreferenceSnapshot.transparentSurfaceEnabled
      ? colorScheme.surfaceContainerHigh.withValues(alpha: 0.86)
      : colorScheme.surfaceContainerHigh;
  final sheetBackground =
      backgroundVisible || themePreferenceSnapshot.transparentSurfaceEnabled
      ? colorScheme.surface.withValues(alpha: 0.90)
      : colorScheme.surface;
  final baseTextTheme = typography.englishLike.merge(
    colorScheme.brightness == Brightness.dark
        ? typography.white
        : typography.black,
  );
  final textTheme = baseTextTheme.apply(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFamilyFallback,
    // Scaling happens once, through the shell's MediaQuery text scaler, so the
    // configured size also reaches the many widgets that set their own
    // font size instead of reading it from the text theme.
    fontSizeFactor: 1,
  );
  return ThemeData(
    colorScheme: colorScheme,
    scaffoldBackgroundColor: Colors.transparent,
    // Pages are transparent so the configured wallpaper and surface treatment
    // run edge to edge. The default zoom/slide builders scale the outgoing page
    // underneath, which reads as a ghost of the previous page on a transparent
    // scaffold, so every platform shares one short fade that never scales and
    // never paints a fill over the wallpaper.
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: <TargetPlatform, PageTransitionsBuilder>{
        TargetPlatform.android: OperitFadePageTransitionsBuilder(),
        TargetPlatform.iOS: OperitFadePageTransitionsBuilder(),
        TargetPlatform.macOS: OperitFadePageTransitionsBuilder(),
        TargetPlatform.windows: OperitFadePageTransitionsBuilder(),
        TargetPlatform.linux: OperitFadePageTransitionsBuilder(),
        TargetPlatform.fuchsia: OperitFadePageTransitionsBuilder(),
      },
    ),
    canvasColor: colorScheme.surface,
    textTheme: textTheme,
    inputDecorationTheme: _inputDecorationTheme(colorScheme, textTheme),
    dropdownMenuTheme: _dropdownMenuTheme(colorScheme, textTheme),
    menuTheme: _menuTheme(colorScheme, textTheme),
    menuButtonTheme: _menuButtonTheme(colorScheme, textTheme),
    popupMenuTheme: _popupMenuTheme(colorScheme, textTheme),
    buttonTheme: _buttonTheme(colorScheme),
    dialogTheme: _dialogTheme(
      colorScheme,
      textTheme,
      overlayBackground: overlayBackground,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: sheetBackground,
      modalBackgroundColor: sheetBackground,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: colorScheme.onSurfaceVariant.withValues(alpha: 0.45),
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
    ),
    chipTheme: const ChipThemeData(showCheckmark: false),
    segmentedButtonTheme: const SegmentedButtonThemeData(
      selectedIcon: SizedBox.shrink(),
    ),
    // ignore: deprecated_member_use
    progressIndicatorTheme: const ProgressIndicatorThemeData(year2023: false),
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (context) =>
          const Icon(Icons.chevron_left_rounded),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: appBarBackgroundColor,
      foregroundColor: colorScheme.onSurface,
      surfaceTintColor: Colors.transparent,
      systemOverlayStyle: operitSystemUiOverlayStyle(colorScheme),
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      leadingWidth: 44,
      titleSpacing: 0,
      toolbarHeight: 52,
      iconTheme: IconThemeData(color: colorScheme.onSurface, size: 22),
      actionsIconTheme: IconThemeData(color: colorScheme.onSurface, size: 22),
      shape: Border(
        bottom: BorderSide(
          color: colorScheme.outlineVariant.withValues(
            alpha:
                backgroundVisible ||
                    themePreferenceSnapshot.transparentSurfaceEnabled
                ? 0.18
                : 0.35,
          ),
          width: 0.5,
        ),
      ),
      titleTextStyle: textTheme.titleMedium?.copyWith(
        color: colorScheme.onSurface,
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback,
        fontWeight: FontWeight.w600,
        fontSize: 16,
        letterSpacing: -0.2,
      ),
    ),
    fontFamily: fontFamily,
    fontFamilyFallback: fontFamilyFallback,
    useMaterial3: true,
  );
}

/// Preserves Android's predictive back gesture and keeps ordinary navigation
/// transparent to the background shared by all routes.
/// Fast, position-neutral page transition for transparent scaffolds.
///
/// A scaling or sliding transition keeps the previous page painted behind the
/// incoming one; because every page is transparent over the wallpaper that
/// overlap shows up as a ghost of the old page. A plain cross fade has the same
/// flaw in the middle of the motion: two sets of text sit on top of each other
/// and read as a double exposure. So the fade is sequenced instead of crossed —
/// the old page is gone before the new one arrives — and it paints no background
/// colour, so the wallpaper keeps running underneath.
class OperitFadePageTransitionsBuilder extends PageTransitionsBuilder {
  const OperitFadePageTransitionsBuilder();

  /// The old page leaves over this slice, the new one arrives after it.
  static const double _handover = 0.45;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 220);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 180);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final incoming = CurvedAnimation(
      parent: animation,
      curve: const Interval(_handover, 1, curve: Curves.easeOutCubic),
      reverseCurve: const Interval(_handover, 1, curve: Curves.easeInCubic),
    );
    // Drives the page underneath while a new one is pushed on top of it.
    final outgoing = Tween<double>(begin: 1, end: 0).animate(
      CurvedAnimation(
        parent: secondaryAnimation,
        curve: const Interval(0, _handover + 0.1, curve: Curves.easeIn),
        reverseCurve: const Interval(0, _handover + 0.1, curve: Curves.easeOut),
      ),
    );
    return FadeTransition(
      opacity: outgoing,
      // Repaint the incoming page only; the outgoing one is left untouched so
      // it cannot leave a cached frame behind.
      alwaysIncludeSemantics: false,
      child: FadeTransition(
        opacity: incoming,
        alwaysIncludeSemantics: false,
        child: child,
      ),
    );
  }
}

/// Builds the shared theme for Material 3 DropdownMenu widgets.
DropdownMenuThemeData _dropdownMenuTheme(
  ColorScheme colorScheme,
  TextTheme textTheme,
) {
  final menuShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(8),
  );
  return DropdownMenuThemeData(
    textStyle: textTheme.bodyMedium?.copyWith(color: colorScheme.onSurface),
    menuStyle: MenuStyle(
      backgroundColor: WidgetStatePropertyAll(colorScheme.surfaceContainerHigh),
      shadowColor: WidgetStatePropertyAll(
        colorScheme.shadow.withValues(alpha: 0.18),
      ),
      surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
      elevation: const WidgetStatePropertyAll(3),
      padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(vertical: 4)),
      shape: WidgetStatePropertyAll(menuShape),
    ),
  );
}

/// Builds the shared menu theme used by MenuAnchor and MenuItemButton.
MenuThemeData _menuTheme(ColorScheme colorScheme, TextTheme textTheme) {
  final menuShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(8),
  );
  return MenuThemeData(
    style: MenuStyle(
      backgroundColor: WidgetStatePropertyAll(colorScheme.surfaceContainerHigh),
      shadowColor: WidgetStatePropertyAll(
        colorScheme.shadow.withValues(alpha: 0.18),
      ),
      surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
      elevation: const WidgetStatePropertyAll(3),
      padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(vertical: 4)),
      shape: WidgetStatePropertyAll(menuShape),
    ),
  );
}

/// Builds the shared item style used inside MenuAnchor menus.
MenuButtonThemeData _menuButtonTheme(
  ColorScheme colorScheme,
  TextTheme textTheme,
) {
  return MenuButtonThemeData(
    style: ButtonStyle(
      foregroundColor: WidgetStatePropertyAll(colorScheme.onSurface),
      textStyle: WidgetStatePropertyAll(textTheme.bodyMedium),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      minimumSize: const WidgetStatePropertyAll(Size(0, 40)),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
    ),
  );
}

/// Builds the shared popup menu theme used by PopupMenuButton.
PopupMenuThemeData _popupMenuTheme(
  ColorScheme colorScheme,
  TextTheme textTheme,
) {
  return PopupMenuThemeData(
    color: colorScheme.surfaceContainerHigh,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    menuPadding: const EdgeInsets.symmetric(vertical: 4),
    elevation: 3,
    shadowColor: colorScheme.shadow.withValues(alpha: 0.18),
    surfaceTintColor: Colors.transparent,
    textStyle: textTheme.bodyMedium?.copyWith(color: colorScheme.onSurface),
  );
}

/// Builds the legacy button theme values still used by DropdownButton.
ButtonThemeData _buttonTheme(ColorScheme colorScheme) {
  return ButtonThemeData(alignedDropdown: true, colorScheme: colorScheme);
}

DialogThemeData _dialogTheme(
  ColorScheme colorScheme,
  TextTheme textTheme, {
  Color? overlayBackground,
}) {
  return DialogThemeData(
    backgroundColor: overlayBackground ?? colorScheme.surfaceContainerHigh,
    surfaceTintColor: Colors.transparent,
    elevation: 6,
    shadowColor: colorScheme.shadow.withValues(alpha: 0.18),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    constraints: const BoxConstraints(minWidth: 280, maxWidth: 560),
    clipBehavior: Clip.antiAlias,
    insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
    actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
    titleTextStyle: textTheme.titleLarge?.copyWith(
      color: colorScheme.onSurface,
      fontWeight: FontWeight.w600,
    ),
    contentTextStyle: textTheme.bodyMedium?.copyWith(
      color: colorScheme.onSurfaceVariant,
      height: 1.5,
    ),
    iconColor: colorScheme.primary,
    barrierColor: Colors.black.withValues(alpha: 0.38),
  );
}

InputDecorationTheme _inputDecorationTheme(
  ColorScheme colorScheme,
  TextTheme textTheme,
) {
  final radius = BorderRadius.circular(8);
  final baseBorder = OutlineInputBorder(
    borderRadius: radius,
    borderSide: BorderSide(
      color: colorScheme.outlineVariant.withValues(alpha: 0.72),
      width: 1,
    ),
  );
  final disabledBorder = OutlineInputBorder(
    borderRadius: radius,
    borderSide: BorderSide(
      color: colorScheme.outlineVariant.withValues(alpha: 0.36),
      width: 1,
    ),
  );
  final focusedBorder = OutlineInputBorder(
    borderRadius: radius,
    borderSide: BorderSide(color: colorScheme.primary, width: 1.4),
  );
  final errorBorder = OutlineInputBorder(
    borderRadius: radius,
    borderSide: BorderSide(color: colorScheme.error, width: 1.2),
  );

  return InputDecorationTheme(
    // Fields are framed by their own outline only. A tonal fill inside that
    // outline turned every shell into two nested rectangles and made the field
    // read as a different surface from the page around it.
    filled: false,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    border: baseBorder,
    enabledBorder: baseBorder,
    disabledBorder: disabledBorder,
    focusedBorder: focusedBorder,
    errorBorder: errorBorder,
    focusedErrorBorder: errorBorder.copyWith(
      borderSide: BorderSide(color: colorScheme.error, width: 1.4),
    ),
    labelStyle: textTheme.labelMedium?.copyWith(
      color: colorScheme.onSurfaceVariant,
      fontWeight: FontWeight.w400,
    ),
    floatingLabelStyle: textTheme.labelMedium?.copyWith(
      color: colorScheme.primary,
      fontWeight: FontWeight.w500,
    ),
    hintStyle: textTheme.bodyMedium?.copyWith(
      color: colorScheme.onSurfaceVariant.withValues(alpha: 0.76),
    ),
    helperStyle: textTheme.bodySmall?.copyWith(
      color: colorScheme.onSurfaceVariant,
    ),
    errorStyle: textTheme.bodySmall?.copyWith(color: colorScheme.error),
    prefixIconColor: colorScheme.onSurfaceVariant,
    suffixIconColor: colorScheme.onSurfaceVariant,
  );
}

/// Keeps system bars transparent so application inset surfaces remain visible.
SystemUiOverlayStyle operitSystemUiOverlayStyle(ColorScheme colorScheme) {
  final iconBrightness = colorScheme.brightness == Brightness.dark
      ? Brightness.light
      : Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: iconBrightness,
    statusBarBrightness: colorScheme.brightness,
    systemStatusBarContrastEnforced: false,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarDividerColor: Colors.transparent,
    systemNavigationBarIconBrightness: iconBrightness,
    systemNavigationBarContrastEnforced: false,
  );
}
