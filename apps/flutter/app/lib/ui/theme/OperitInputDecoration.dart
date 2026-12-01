import 'package:flutter/material.dart';

/// Strips every border state from [decoration] so the field paints no frame.
///
/// `border: InputBorder.none` alone does **not** make a field borderless.
/// `InputDecorator` resolves the border per state and falls back to the
/// `InputDecorationTheme` whenever the matching state border is null, so the
/// theme's `focusedBorder` (accent colour) and `errorBorder` keep drawing on
/// top of the "borderless" field.
///
/// Fields that sit inside a shell which already paints its own outline — the
/// provider editor rows, the model search bars, the browser address bar — then
/// end up with two concentric accent rings while focused: the shell frame and
/// the leaked theme border, a few pixels apart. Every state has to be cleared
/// here for the surface to retain sole ownership of the frame.
InputDecoration operitBorderlessInput(InputDecoration decoration) {
  return decoration.copyWith(
    border: InputBorder.none,
    enabledBorder: InputBorder.none,
    disabledBorder: InputBorder.none,
    focusedBorder: InputBorder.none,
    errorBorder: InputBorder.none,
    focusedErrorBorder: InputBorder.none,
    // The app theme fills every field with `surfaceContainerHighest` at 34%.
    // Inside a shell that already paints its own frame that fill turns into a
    // second, slightly lighter box a few pixels inside the real one, so the
    // value reads as a separate rectangle. The shell owns the surface here.
    filled: false,
    fillColor: Colors.transparent,
  );
}

/// The only decoration settings fields should use when a shell owns the frame.
///
/// Floating labels, fills and the theme's accent focus ring are what made old
/// pages look nothing like the rebuilt ones; this keeps the inner field purely
/// textual so [OperitFieldRow] (or an equivalent shell) is the single source of
/// every border state.
InputDecoration operitSettingsFieldDecoration({
  String? hint,
  Widget? suffixIcon,
}) {
  return operitBorderlessInput(
    InputDecoration(
      hintText: hint,
      isDense: true,
      contentPadding: EdgeInsets.zero,
      suffixIcon: suffixIcon,
      suffixIconConstraints: const BoxConstraints(minWidth: 32, minHeight: 32),
    ),
  );
}

