import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:operit2/l10n/generated/app_localizations.dart';

/// Animated placeholders shown inside the AI bubble before the first token.
enum AiTypingStyle {
  dots,
  sparkle,
  skeleton,
  textCursor,
  waveform,
  orbit,
  none;

  /// Decodes one stored preference value, falling back to the default style.
  static AiTypingStyle fromStorageName(String? value) {
    for (final style in AiTypingStyle.values) {
      if (style.name == value) {
        return style;
      }
    }
    return AiTypingStyle.dots;
  }
}

/// Resolves the short caption shown beside one waiting style.
String aiTypingLabelForStyle(AiTypingStyle style, AppLocalizations l10n) {
  switch (style) {
    case AiTypingStyle.dots:
      return l10n.settingsAppearanceTypingLabelThinking;
    case AiTypingStyle.sparkle:
      return l10n.settingsAppearanceTypingLabelSparkle;
    case AiTypingStyle.skeleton:
      return '';
    case AiTypingStyle.textCursor:
      return l10n.settingsAppearanceTypingLabelDrafting;
    case AiTypingStyle.waveform:
      return l10n.settingsAppearanceTypingLabelGenerating;
    case AiTypingStyle.orbit:
      return l10n.settingsAppearanceTypingLabelReplying;
    case AiTypingStyle.none:
      return '';
  }
}

/// Renders the waiting-for-reply placeholder selected in the appearance page.
///
/// Every style derives its color from [color] so it follows the bubble text
/// color of the active theme, and collapses to a static frame when the platform
/// reports `MediaQuery.disableAnimations`.
class AiTypingIndicator extends StatefulWidget {
  const AiTypingIndicator({
    super.key,
    required this.style,
    required this.color,
    this.label,
    this.showLabel = true,
    this.respectReduceMotion = true,
    this.scale = 1,
  });

  final AiTypingStyle style;
  final Color color;
  final String? label;
  final bool showLabel;

  /// Honors the platform reduce-motion preference when enabled.
  final bool respectReduceMotion;
  final double scale;

  @override
  State<AiTypingIndicator> createState() => _AiTypingIndicatorState();
}

class _AiTypingIndicatorState extends State<AiTypingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.style == AiTypingStyle.none) {
      return const SizedBox.shrink();
    }
    final reduceMotion =
        widget.respectReduceMotion &&
        (MediaQuery.maybeOf(context)?.disableAnimations ?? false);
    final Widget motion = reduceMotion
        ? _motion(enter: false)
        : AnimatedBuilder(
            animation: _controller,
            builder: (context, _) => _motion(enter: true),
          );
    final bool showText =
        widget.showLabel &&
        widget.label != null &&
        widget.label!.trim().isNotEmpty &&
        widget.style != AiTypingStyle.textCursor;
    if (!showText) {
      return motion;
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        motion,
        SizedBox(width: 8 * widget.scale),
        if (reduceMotion)
          Text(
            widget.label!,
            style: TextStyle(
              fontSize: 12.5 * widget.scale,
              height: 1.15,
              fontWeight: FontWeight.w500,
              color: widget.color.withValues(alpha: 0.72),
              letterSpacing: 0.15,
            ),
          )
        else
          AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              final shift = -1.2 + _controller.value * 2.4;
              final Color baseTextColor = widget.style == AiTypingStyle.sparkle
                  ? widget.color.withValues(alpha: 0.58)
                  : widget.color.withValues(alpha: 0.52);
              final Color highlightTextColor =
                  widget.style == AiTypingStyle.sparkle
                  ? const Color(0xFFD97757)
                  : widget.color.withValues(alpha: 0.96);
              return ShaderMask(
                blendMode: BlendMode.srcIn,
                shaderCallback: (bounds) => LinearGradient(
                  begin: Alignment(shift - 0.6, 0),
                  end: Alignment(shift + 0.6, 0),
                  colors: <Color>[
                    baseTextColor,
                    highlightTextColor,
                    baseTextColor,
                  ],
                  stops: const <double>[0.0, 0.5, 1.0],
                ).createShader(bounds),
                child: child,
              );
            },
            child: Text(
              widget.label!,
              style: TextStyle(
                fontSize: 12.5 * widget.scale,
                height: 1.15,
                fontWeight: FontWeight.w500,
                color: Colors.white,
                letterSpacing: 0.15,
              ),
            ),
          ),
      ],
    );
  }

  /// Builds the animated mark for the active style.
  Widget _motion({required bool enter}) {
    switch (widget.style) {
      case AiTypingStyle.sparkle:
        return _sparkle(enter);
      case AiTypingStyle.skeleton:
        return _skeleton(enter);
      case AiTypingStyle.textCursor:
        return _textCursor(enter);
      case AiTypingStyle.waveform:
        return _waveform(enter);
      case AiTypingStyle.orbit:
        return _orbit(enter);
      case AiTypingStyle.dots:
      case AiTypingStyle.none:
        return _dots(enter);
    }
  }

  /// ChatGPT-style single pulsing dot with a soft expanding halo ring.
  Widget _dots(bool enter) {
    final double t = enter ? _controller.value : 0.25;
    final double boxSize = 18 * widget.scale;
    final double wave = 0.5 + 0.5 * math.sin(t * math.pi * 2);
    final double dotSize = (8.8 + 2.8 * wave) * widget.scale;
    final double haloSize = (10.0 + 7.5 * t) * widget.scale;
    final double haloAlpha = enter ? (1.0 - t) * 0.26 : 0.14;
    return SizedBox(
      width: boxSize,
      height: boxSize,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          if (haloAlpha > 0.01)
            Container(
              width: haloSize,
              height: haloSize,
              decoration: BoxDecoration(
                color: widget.color.withValues(alpha: haloAlpha),
                shape: BoxShape.circle,
              ),
            ),
          Container(
            width: dotSize,
            height: dotSize,
            decoration: BoxDecoration(
              color: widget.color.withValues(alpha: 0.88 + 0.12 * wave),
              shape: BoxShape.circle,
            ),
          ),
        ],
      ),
    );
  }

  /// Claude-style warm terracotta radial starburst with gentle rotation and breath.
  Widget _sparkle(bool enter) {
    final double t = enter ? _controller.value : 0.25;
    final double size = 18 * widget.scale;
    final double wave = 0.5 + 0.5 * math.sin(t * math.pi * 2);
    final double scale = 0.90 + 0.14 * wave;
    const Color claudeAccent = Color(0xFFD97757);
    return Transform.rotate(
      angle: t * math.pi * 2,
      child: Transform.scale(
        scale: scale,
        child: Opacity(
          opacity: 0.74 + 0.26 * wave,
          child: SizedBox(
            width: size,
            height: size,
            child: CustomPaint(
              painter: const _ClaudeStarburstPainter(color: claudeAccent),
            ),
          ),
        ),
      ),
    );
  }

  /// Gemini-style gradient four-point spark paired with dual shimmer skeleton bars.
  Widget _skeleton(bool enter) {
    final double t = enter ? _controller.value : 0.35;
    final double wave = 0.5 + 0.5 * math.sin(t * math.pi * 2);
    final double starSize = 18 * widget.scale;
    final double bar1Width = 112 * widget.scale;
    final double bar2Width = 76 * widget.scale;
    final double barHeight = 6.5 * widget.scale;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Transform.rotate(
          angle: t * math.pi,
          child: Transform.scale(
            scale: 0.90 + 0.14 * wave,
            child: SizedBox(
              width: starSize,
              height: starSize,
              child: const CustomPaint(painter: _GeminiSparkPainter()),
            ),
          ),
        ),
        SizedBox(width: 8 * widget.scale),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _geminiShimmerBar(width: bar1Width, height: barHeight, t: t),
            SizedBox(height: 4.5 * widget.scale),
            _geminiShimmerBar(width: bar2Width, height: barHeight, t: t),
          ],
        ),
      ],
    );
  }

  Widget _geminiShimmerBar({
    required double width,
    required double height,
    required double t,
  }) {
    final double shift = -1.1 + t * 2.2;
    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: SizedBox(
        width: width,
        height: height,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment(shift - 0.7, 0),
              end: Alignment(shift + 0.7, 0),
              colors: const <Color>[
                Color(0x224285F4),
                Color(0x789B72CB),
                Color(0x52D96570),
                Color(0x224285F4),
              ],
              stops: const <double>[0.0, 0.42, 0.65, 1.0],
            ),
          ),
        ),
      ),
    );
  }

  /// A terminal-style label with a blinking caret.
  Widget _textCursor(bool enter) {
    final bool caretOn = enter ? _controller.value < 0.55 : true;
    final String text = widget.label?.trim().isNotEmpty == true
        ? widget.label!
        : '…';
    return SizedBox(
      height: 17 * widget.scale,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          if (widget.showLabel)
            Text(
              text,
              style: TextStyle(
                fontSize: 12.5 * widget.scale,
                height: 1.1,
                color: widget.color.withValues(alpha: 0.66),
                letterSpacing: 0.2,
              ),
            ),
          if (widget.showLabel) SizedBox(width: 2 * widget.scale),
          Container(
            width: 1.8 * widget.scale,
            height: 13 * widget.scale,
            decoration: BoxDecoration(
              color: caretOn
                  ? widget.color.withValues(alpha: 0.85)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(1),
            ),
          ),
        ],
      ),
    );
  }

  /// Five thin bars breathing out of phase, a small voice-assistant meter.
  Widget _waveform(bool enter) {
    const int count = 5;
    final double t = enter ? _controller.value : 0.35;
    return SizedBox(
      height: 15 * widget.scale,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          for (var index = 0; index < count; index++)
            Padding(
              padding: EdgeInsetsDirectional.only(
                start: index == 0 ? 0 : 3 * widget.scale,
              ),
              child: Container(
                width: 2.6 * widget.scale,
                height:
                    (4 +
                        8 *
                            (0.5 +
                                0.5 *
                                    math.sin(
                                      (t + index * 0.18) * math.pi * 2,
                                    ))) *
                    widget.scale,
                decoration: BoxDecoration(
                  color: widget.color.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// One light point travelling an ellipse with a short fading trail.
  Widget _orbit(bool enter) {
    final double t = enter ? _controller.value : 0.3;
    final double size = 18 * widget.scale;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _OrbitPainter(color: widget.color, progress: t),
      ),
    );
  }
}

/// Draws Claude's organic 10-ray radial starburst with rounded petal tips.
class _ClaudeStarburstPainter extends CustomPainter {
  const _ClaudeStarburstPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const int rayCount = 10;
    final double r = size.shortestSide / 2;
    final Offset center = Offset(size.width / 2, size.height / 2);
    final Paint rayPaint = Paint()
      ..color = color
      ..strokeWidth = math.max(1.8, r * 0.22)
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke
      ..isAntiAlias = true;

    for (var i = 0; i < rayCount; i++) {
      final double angle = i * (math.pi * 2 / rayCount);
      final double innerR = r * 0.22;
      final double outerR = i.isEven ? r * 0.96 : r * 0.76;
      canvas.drawLine(
        Offset(
          center.dx + innerR * math.cos(angle),
          center.dy + innerR * math.sin(angle),
        ),
        Offset(
          center.dx + outerR * math.cos(angle),
          center.dy + outerR * math.sin(angle),
        ),
        rayPaint,
      );
    }
    canvas.drawCircle(
      center,
      r * 0.21,
      Paint()
        ..color = color
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(_ClaudeStarburstPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Draws Gemini's gradient four-point curved star.
class _GeminiSparkPainter extends CustomPainter {
  const _GeminiSparkPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final double r = size.shortestSide / 2;
    final Offset c = Offset(size.width / 2, size.height / 2);
    final Path path = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
      ..close();

    final Rect bounds = Offset.zero & size;
    final Paint paint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          Color(0xFF4285F4),
          Color(0xFF9B72CB),
          Color(0xFFD96570),
        ],
        stops: <double>[0.0, 0.52, 1.0],
      ).createShader(bounds)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_GeminiSparkPainter oldDelegate) => false;
}

/// Draws a fluid OpenMinis-style fading sweep arc with a glowing head dot.
class _OrbitPainter extends CustomPainter {
  const _OrbitPainter({required this.color, required this.progress});

  final Color color;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = size.shortestSide / 2 - 2.2;
    final Rect rect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = color.withValues(alpha: 0.12)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    final double startAngle = progress * math.pi * 2;
    const double sweepAngle = math.pi * 1.35;
    final Paint arcPaint = Paint()
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: sweepAngle,
        colors: <Color>[
          color.withValues(alpha: 0.0),
          color.withValues(alpha: 0.45),
          color.withValues(alpha: 0.92),
        ],
        stops: const <double>[0.0, 0.55, 1.0],
        transform: GradientRotation(startAngle),
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;
    canvas.drawArc(rect, startAngle, sweepAngle, false, arcPaint);

    final double headAngle = startAngle + sweepAngle;
    final Offset head = Offset(
      center.dx + radius * math.cos(headAngle),
      center.dy + radius * math.sin(headAngle),
    );
    canvas.drawCircle(
      head,
      2.1,
      Paint()..color = color.withValues(alpha: 0.95),
    );
  }

  @override
  bool shouldRepaint(_OrbitPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}
