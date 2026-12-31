// ignore_for_file: file_names

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'MarkdownCodeTypeface.dart';
import 'MarkdownFileScope.dart';
import 'MarkdownFootnotes.dart';
import 'MarkdownLatexBlock.dart';
import 'MarkdownLink.dart';
import 'MarkdownNodeGrouper.dart';

const double markdownLineHeight = 1.7;
const double markdownLetterSpacing = 0.15;

/// Threshold for rendering inline code as an atomic rounded editorial chip.
bool isInlineCodeChipNode(MarkdownNodeStable node) {
  if (node.type != MarkdownNodeType.inlineCode || node.children.isNotEmpty) {
    return false;
  }
  final text = node.content;
  return text.isNotEmpty && text.length <= 56 && !text.contains('\n');
}

/// Paints Core's semantic inline tree. This layer never reads Markdown syntax.
TextSpan buildMarkdownInlineSpannableFromMarkdownNodes({
  required BuildContext context,
  required List<MarkdownNodeStable> children,
  required Color textColor,
  required MarkdownLinkGestureOwner gestures,
  TextStyle? baseStyle,
  void Function(String url)? onLinkClick,
  PlaceholderAlignment inlineMathAlignment = PlaceholderAlignment.baseline,
}) {
  final style = (Theme.of(context).textTheme.bodyMedium ?? const TextStyle())
      .copyWith(
        color: textColor,
        height: markdownLineHeight,
        letterSpacing: markdownLetterSpacing,
      )
      .merge(baseStyle);
  return TextSpan(
    style: style,
    children: [
      for (final node in children)
        _inlineSpan(
          context,
          node,
          style,
          gestures,
          onLinkClick,
          inlineMathAlignment,
        ),
    ],
  );
}

/// Builds one semantic span with the caller's math alignment policy.
InlineSpan _inlineSpan(
  BuildContext context,
  MarkdownNodeStable node,
  TextStyle inherited,
  MarkdownLinkGestureOwner gestures,
  void Function(String url)? onLinkClick,
  PlaceholderAlignment inlineMathAlignment, [
  String? linkUrl,
]) {
  if (node.type == MarkdownNodeType.footnoteReference) {
    return WidgetSpan(
      alignment: PlaceholderAlignment.baseline,
      baseline: TextBaseline.alphabetic,
      child: MarkdownFootnoteReference(label: node.content, style: inherited),
    );
  }
  if (node.type == MarkdownNodeType.inlineLatex) {
    return WidgetSpan(
      alignment: inlineMathAlignment,
      baseline: TextBaseline.alphabetic,
      child: MarkdownInlineLatex(
        content: node.content,
        textColor: inherited.color ?? Colors.black,
      ),
    );
  }
  final isDark = Theme.of(context).brightness == Brightness.dark;
  if (isInlineCodeChipNode(node)) {
    final baseFontSize = inherited.fontSize ?? 14.5;
    final codeColor = isDark
        ? const Color(0xFFEF908B)
        : const Color(0xFFB23B38);
    final chipBg = isDark ? const Color(0xFF23252C) : const Color(0xFFF3F3F5);
    final textStyle = inherited.copyWith(
      fontSize: baseFontSize * 0.85,
      height: 1.35,
      letterSpacing: 0,
      fontWeight: FontWeight.w500,
      color: linkUrl != null
          ? (isDark ? const Color(0xFF7DAEFF) : const Color(0xFF2F6FEB))
          : codeColor,
      fontFamily: markdownCodeFontFamily,
      fontFamilyFallback: markdownCodeFontFamilyFallback,
      backgroundColor: Colors.transparent,
    );
    final chip = Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1.5),
      decoration: BoxDecoration(
        color: chipBg,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(node.content, style: textStyle),
    );
    final resolvedLinkUrl = linkUrl;
    final interactiveChip = resolvedLinkUrl == null
        ? chip
        : GestureDetector(
            onTap: () => activateMarkdownLink(
              resolvedLinkUrl,
              onLinkClick ??
                  (url) => openMarkdownFileLink(
                    url,
                    MarkdownFileScope.maybeOf(context)?.clients,
                    onOpenFile: MarkdownLinkScope.maybeOf(context)?.onOpenFile,
                    basePath: MarkdownFileScope.maybeOf(context)?.basePath,
                  ),
            ),
            child: chip,
          );
    return WidgetSpan(
      alignment: PlaceholderAlignment.baseline,
      baseline: TextBaseline.alphabetic,
      child: interactiveChip,
    );
  }

  var style = inherited;
  switch (node.type) {
    case MarkdownNodeType.bold:
      style = style.copyWith(fontWeight: FontWeight.w600);
      break;
    case MarkdownNodeType.italic:
      style = style.copyWith(fontStyle: FontStyle.italic);
      break;
    case MarkdownNodeType.strikethrough:
      style = _decorate(style, TextDecoration.lineThrough);
      break;
    case MarkdownNodeType.underline:
      style = _decorate(style, TextDecoration.underline);
      break;
    case MarkdownNodeType.link:
      linkUrl = node.linkUrl;
      if (linkUrl != null && onLinkClick != null) {
        linkUrl =
            MarkdownFileScope.maybeOf(context)?.resolve(linkUrl) ?? linkUrl;
      }
      final linkColor = isDark
          ? const Color(0xFF7DAEFF)
          : const Color(0xFF2F6FEB);
      style = style.copyWith(
        color: linkColor,
        fontWeight: FontWeight.w500,
        decoration: TextDecoration.none,
      );
      break;
    case MarkdownNodeType.inlineCode:
      const fontSizeFactor = 0.86;
      final codeColor = isDark
          ? const Color(0xFFEF908B)
          : const Color(0xFFB23B38);
      final chipBg = isDark ? const Color(0xFF23252C) : const Color(0xFFF3F3F5);
      style = style
          .apply(fontSizeFactor: fontSizeFactor)
          .copyWith(
            height: (style.height ?? markdownLineHeight) / fontSizeFactor,
            color: codeColor,
            letterSpacing: 0,
            fontFamily: markdownCodeFontFamily,
            fontFamilyFallback: markdownCodeFontFamilyFallback,
            backgroundColor: chipBg,
          );
      break;
    default:
      break;
  }
  if (node.children.isNotEmpty) {
    return TextSpan(
      style: style,
      children: [
        for (final child in node.children)
          _inlineSpan(
            context,
            child,
            style,
            gestures,
            onLinkClick,
            inlineMathAlignment,
            linkUrl,
          ),
      ],
    );
  }
  return TextSpan(
    text: node.type == MarkdownNodeType.htmlBreak ? '\n' : node.content,
    style: style,
    recognizer: linkUrl == null
        ? null
        : gestures.recognizerFor(
            linkUrl,
            onLinkClick ??
                (url) => openMarkdownFileLink(
                  url,
                  MarkdownFileScope.maybeOf(context)?.clients,
                  onOpenFile: MarkdownLinkScope.maybeOf(context)?.onOpenFile,
                  basePath: MarkdownFileScope.maybeOf(context)?.basePath,
                ),
          ),
  );
}

TextStyle _decorate(TextStyle style, TextDecoration decoration) =>
    style.copyWith(
      decoration: TextDecoration.combine([
        if (style.decoration != null) style.decoration!,
        decoration,
      ]),
    );

/// Owns the gesture recognizers for one Markdown text build.
///
/// Recognizers are reused across frames in encounter order and released when
/// that text is no longer built.
class MarkdownLinkGestureOwner {
  final List<TapGestureRecognizer> _recognizers = <TapGestureRecognizer>[];
  var _count = 0;

  /// Starts a new build pass.
  void beginFrame() {
    _count = 0;
  }

  /// Returns the recognizer for the next link in this build pass.
  TapGestureRecognizer? recognizerFor(
    String url,
    void Function(String url)? onLinkClick,
  ) {
    final destination = url.trim();
    if (destination.isEmpty) {
      return null;
    }
    void openLink() {
      activateMarkdownLink(destination, onLinkClick);
    }

    if (_count < _recognizers.length) {
      final recognizer = _recognizers[_count];
      recognizer.onTap = openLink;
      _count++;
      return recognizer;
    }
    final recognizer = TapGestureRecognizer()..onTap = openLink;
    _recognizers.add(recognizer);
    _count++;
    return recognizer;
  }

  /// Disposes recognizers that this build pass did not use.
  void endFrame() {
    while (_recognizers.length > _count) {
      _recognizers.removeLast().dispose();
    }
  }

  /// Disposes every recognizer owned by this text.
  void dispose() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
    _count = 0;
  }
}
