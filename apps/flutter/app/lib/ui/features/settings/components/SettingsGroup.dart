// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:operit_ui/operit_ui.dart' show OperitPalette;

import '../../../theme/OperitGlassSurface.dart';

/// Section caption used above a [SettingsGroup].
///
/// The caption sits outside the block: an 11pt grey label and, optionally, one
/// plain text action on the right. Keeping it out of the block is what makes
/// the groups read as one table instead of nested cards.
class SettingsGroupHeader extends StatelessWidget {
  const SettingsGroupHeader({
    super.key,
    required this.label,
    this.actionLabel,
    this.onAction,
  });

  final String label;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.25,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.1,
                color: palette.ink2,
              ),
            ),
          ),
          if (actionLabel != null)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onAction,
              child: Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Text(
                  actionLabel!,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.25,
                    fontWeight: FontWeight.w500,
                    color: palette.accentInk,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// One grouped settings block: recessed surface fill, hairline border, 16 radius.
///
/// It uses the exact fill of the settings index tiles ([OperitPalette.surface],
/// i.e. surfaceContainerLow), so a detail page reads as the same paper as the
/// index instead of a stack of lighter slabs. The block is still an
/// [OperitGlassSurface], so a wallpaper shows blurred through it. Rows are
/// separated by a 1px hairline that starts at the row text inset, so the block
/// stays a single surface instead of a stack of cards.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final radius = BorderRadius.circular(16);
    final rows = <Widget>[];
    for (var index = 0; index < children.length; index++) {
      if (index > 0) {
        rows.add(
          Padding(
            padding: const EdgeInsets.only(left: 15),
            child: Container(height: 1, color: palette.lineSoft),
          ),
        );
      }
      rows.add(children[index]);
    }
    return OperitGlassSurface(
      color: palette.surface,
      borderRadius: radius,
      border: Border.all(color: palette.line),
      material: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: rows,
      ),
    );
  }
}

/// One 48pt row inside a [SettingsGroup].
///
/// The title is 13/500, the optional subtitle is 10.5 in ink3 and the trailing
/// slot is meant for a plain value (12) or a text action — never a filled
/// button, so the block keeps a single visual weight.
class SettingsGroupRow extends StatelessWidget {
  const SettingsGroupRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final content = Container(
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
      child: Row(
        children: <Widget>[
          if (leading != null) ...<Widget>[leading!, const SizedBox(width: 12)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.35,
                    fontWeight: FontWeight.w500,
                    color: palette.ink,
                  ),
                ),
                if (subtitle != null) ...<Widget>[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.4,
                      color: palette.ink3,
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
        ],
      ),
    );
    if (onTap == null) {
      return content;
    }
    return InkWell(onTap: onTap, child: content);
  }
}

/// A 5pt status dot used as the row leading in capability lists.
class SettingsGroupDot extends StatelessWidget {
  const SettingsGroupDot({super.key, this.on = true});

  final bool on;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Container(
      width: 5,
      height: 5,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: palette.ink.withValues(alpha: on ? 0.36 : 0.13),
      ),
    );
  }
}

/// The trailing value of a [SettingsGroupRow]: 12pt, tabular, ink3 by default.
class SettingsGroupValue extends StatelessWidget {
  const SettingsGroupValue(this.value, {super.key, this.emphasized = false});

  final String value;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Text(
      value,
      style: TextStyle(
        fontSize: 12,
        height: 1.2,
        color: emphasized ? palette.ink2 : palette.ink3,
        fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
      ),
    );
  }
}

/// A trailing text action inside a [SettingsGroupRow]; no fill, no border.
class SettingsGroupAction extends StatelessWidget {
  const SettingsGroupAction(this.label, {super.key, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
        child: Text(
          label,
          style: TextStyle(fontSize: 11.5, height: 1.2, color: palette.ink2),
        ),
      ),
    );
  }
}

/// The inset hairline between two sibling groups of rows.
///
/// Rows rendered by different builders (a switch and its dependent value row)
/// cannot rely on [SettingsGroup] to separate them, so they insert this line
/// explicitly with the same 15pt left inset.
class SettingsGroupHairline extends StatelessWidget {
  const SettingsGroupHairline({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 15),
      child: Container(height: 1, color: palette.lineSoft),
    );
  }
}

/// One selectable value in [showOperitThresholdPicker].
class OperitThresholdOption<T> {
  const OperitThresholdOption({required this.value, required this.label});

  final T value;
  final String label;
}

/// Presents a flat list of discrete values; the current one is marked by text
/// rather than a check or a filled pill.
Future<T?> showOperitThresholdPicker<T>({
  required BuildContext context,
  required String title,
  required T current,
  required List<OperitThresholdOption<T>> options,
}) {
  final palette = OperitPalette.of(context);
  return showDialog<T>(
    context: context,
    builder: (dialogContext) => Dialog(
      backgroundColor: palette.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: palette.ink,
                ),
              ),
              const SizedBox(height: 14),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.ink.withValues(alpha: 0.035),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: palette.lineSoft),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      for (var index = 0; index < options.length; index++)
                        InkWell(
                          onTap: () => Navigator.of(
                            dialogContext,
                          ).pop(options[index].value),
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 46),
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            decoration: BoxDecoration(
                              border: index == 0
                                  ? null
                                  : Border(
                                      top: BorderSide(color: palette.lineSoft),
                                    ),
                            ),
                            child: Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    options[index].label,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: palette.ink2,
                                    ),
                                  ),
                                ),
                                if (options[index].value == current)
                                  Text(
                                    '当前',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: palette.ink3,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The monochrome switch used at the end of a [SettingsGroupRow].
///
/// Material's default switch is too tall for a 48pt row and brings its own
/// accent colour, so the thumb and track are painted from the palette instead:
/// a 30x17 track with an 11px thumb, never a coloured fill.
class SettingsGroupSwitch extends StatelessWidget {
  const SettingsGroupSwitch({super.key, required this.value, this.onChanged});

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final trackColor = palette.ink.withValues(alpha: value ? 0.20 : 0.10);
    final thumbColor = value ? palette.ink : palette.ink3;
    return Semantics(
      toggled: value,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Container(
            width: 30,
            height: 17,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: trackColor,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: palette.line),
            ),
            child: Align(
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: 11,
                height: 11,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: thumbColor,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
