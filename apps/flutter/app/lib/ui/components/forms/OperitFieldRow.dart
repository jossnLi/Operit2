// ignore_for_file: file_names

import 'package:flutter/material.dart';

/// One settings field: an inline label on the left and a single hairline frame
/// that owns every border state.
///
/// The frame deliberately draws no fill. Resting fields read as a rule around
/// the value, focus lifts the line's contrast instead of changing its hue, and
/// an error only swaps the line and label to `error` — so a page of fields looks
/// like one list of values rather than a stack of boxes.
///
/// Fields that sit inside a surface already painting its own frame should not
/// use this widget: pair `operitSettingsFieldDecoration` with their shell
/// instead.
///
/// A field whose purpose is already carried by its placeholder — a repository
/// URL, a revision — can omit [label]; the frame still draws, so it stays in the
/// same visual family as its labelled neighbours.
class OperitFieldRow extends StatefulWidget {
  const OperitFieldRow({
    super.key,
    required this.child,
    this.label,
    this.labelWidth = 78,
    this.errorText,
    this.helperText,
    this.multiLine = false,
    this.accentColor,
    this.borderColor,
    this.labelColor,
    this.errorColor,
    this.minHeight = 44,
    this.flat = false,
  });

  final String? label;
  final Widget child;

  /// Fixed label column so every field on a page lines its values up.
  final double labelWidth;
  final String? errorText;
  final String? helperText;

  /// Puts the label above the field and lets the value wrap onto several lines.
  final bool multiLine;

  /// Drops the hairline frame so the field can live as one row inside a card
  /// that already owns the surface and the separators.
  ///
  /// Only use this inside such a card: without a frame and without a parent
  /// rule the field has no resting edge at all, which is exactly the point —
  /// a stack of flat rows reads as one list of values instead of a stack of
  /// boxes.
  final bool flat;

  /// Focus line colour. Defaults to `onSurface` at 55% so focus reads as the
  /// same ink getting darker, not as a brand-coloured ring.
  final Color? accentColor;

  /// Resting hairline. Defaults to `outlineVariant` at 50%.
  final Color? borderColor;
  final Color? labelColor;
  final Color? errorColor;
  final double minHeight;

  @override
  State<OperitFieldRow> createState() => _OperitFieldRowState();
}

class _OperitFieldRowState extends State<OperitFieldRow> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final error = widget.errorText;
    final errorColor = widget.errorColor ?? scheme.error;
    final accent =
        widget.accentColor ?? scheme.onSurface.withValues(alpha: 0.55);
    final restingBorder =
        widget.borderColor ?? scheme.outlineVariant.withValues(alpha: 0.5);
    final borderColor = error != null
        ? errorColor
        : _focused
        ? accent
        : restingBorder;
    final labelColor = error != null
        ? errorColor
        : _focused
        ? scheme.onSurface
        : widget.labelColor ?? scheme.onSurfaceVariant;

    final labelStyle = TextStyle(
      fontSize: widget.multiLine ? 10.5 : 11.6,
      height: 1.2,
      color: labelColor,
      letterSpacing: 0.2,
    );

    final text = widget.label;
    final noteIndent = widget.flat
        ? 14.0
        : widget.label == null || widget.multiLine
        ? 2.0
        : widget.labelWidth + 12;
    final fieldLabel = text == null
        ? null
        : widget.multiLine
        ? Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: labelStyle,
          )
        : SizedBox(
            width: widget.labelWidth,
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: labelStyle,
            ),
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Focus(
          onFocusChange: (focused) {
            if (_focused != focused) {
              setState(() => _focused = focused);
            }
          },
          child: Container(
            constraints: BoxConstraints(minHeight: widget.minHeight),
            padding: widget.flat
                ? widget.multiLine
                      ? const EdgeInsets.fromLTRB(14, 11, 14, 12)
                      : const EdgeInsets.symmetric(horizontal: 14)
                : widget.multiLine
                ? const EdgeInsets.fromLTRB(12, 11, 12, 11)
                : const EdgeInsets.symmetric(horizontal: 12),
            decoration: widget.flat
                ? null
                : BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: borderColor),
                  ),
            child: widget.multiLine
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      if (fieldLabel != null) ...<Widget>[
                        fieldLabel,
                        const SizedBox(height: 6),
                      ],
                      widget.child,
                    ],
                  )
                : Row(
                    children: <Widget>[
                      ?fieldLabel,
                      Expanded(child: widget.child),
                    ],
                  ),
          ),
        ),
        if (error != null)
          _FieldNote(text: error, color: errorColor, indent: noteIndent)
        else if (widget.helperText != null)
          _FieldNote(
            text: widget.helperText!,
            color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
            indent: noteIndent,
          ),
      ],
    );
  }
}

class _FieldNote extends StatelessWidget {
  const _FieldNote({
    required this.text,
    required this.color,
    required this.indent,
  });

  final String text;
  final Color color;
  final double indent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(indent, 5, 2, 0),
      child: Text(
        text,
        style: TextStyle(fontSize: 11, height: 1.4, color: color),
      ),
    );
  }
}
