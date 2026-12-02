// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:operit_ui/operit_ui.dart' show OperitPalette;

/// One quiet section heading for the publish forms.
///
/// Ten-pixel, letter-spaced, `ink3`: it names the block without competing with
/// the values, and it sits outside the card so the card itself carries no title
/// row.
class PublishSectionLabel extends StatelessWidget {
  const PublishSectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          height: 1.2,
          fontWeight: FontWeight.w600,
          letterSpacing: 1,
          color: palette.ink3,
        ),
      ),
    );
  }
}

/// Groups field rows on one plain surface.
///
/// The rows themselves draw no frame; a single hairline between neighbours does
/// the separating, so a form reads as a list of values instead of a stack of
/// outlined boxes.
class PublishFormCard extends StatelessWidget {
  const PublishFormCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final rows = <Widget>[];
    for (var index = 0; index < children.length; index++) {
      if (index > 0) {
        rows.add(Divider(height: 1, thickness: 1, color: palette.lineSoft));
      }
      rows.add(children[index]);
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        // Action rows paint ink ripples, so the plain card owes them a sheet.
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: rows,
          ),
        ),
      ),
    );
  }
}

/// One exclusive choice inside a form card.
///
/// Selection is carried by the row surface and the label weight only — no dot,
/// no trailing tick — so a two-choice block stays quiet.
class PublishOptionRow extends StatelessWidget {
  const PublishOptionRow({
    super.key,
    required this.title,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Material(
      color: selected ? palette.surfaceAlt : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        splashFactory: NoSplash.splashFactory,
        overlayColor: WidgetStatePropertyAll<Color>(
          palette.ink.withValues(alpha: 0.04),
        ),
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.2,
              color: selected ? palette.ink : palette.ink2,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}

/// Label, one quiet line of context, and the switch itself.
class PublishSwitchRow extends StatelessWidget {
  const PublishSwitchRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.2,
                    color: palette.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.35,
                    color: palette.ink3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Theme(
            data: theme.copyWith(
              switchTheme: SwitchThemeData(
                thumbColor: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.selected)
                      ? palette.page
                      : palette.ink3,
                ),
                trackColor: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.selected)
                      ? palette.ink
                      : palette.surfaceAlt,
                ),
                trackOutlineColor: WidgetStateProperty.all(palette.line),
              ),
            ),
            child: Transform.scale(
              scale: 0.8,
              child: Switch(value: value, onChanged: onChanged),
            ),
          ),
        ],
      ),
    );
  }
}

/// One quiet text action inside a form card, sized like a row.
class PublishActionRow extends StatelessWidget {
  const PublishActionRow({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return InkWell(
      onTap: onTap,
      splashFactory: NoSplash.splashFactory,
      overlayColor: WidgetStatePropertyAll<Color>(
        palette.ink.withValues(alpha: 0.04),
      ),
      child: Container(
        constraints: const BoxConstraints(minHeight: 40),
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            height: 1.2,
            fontWeight: FontWeight.w600,
            color: onTap == null ? palette.ink3 : palette.ink2,
          ),
        ),
      ),
    );
  }
}
