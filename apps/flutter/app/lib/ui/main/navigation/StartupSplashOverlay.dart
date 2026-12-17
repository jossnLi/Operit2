// ignore_for_file: file_names

import 'package:flutter/material.dart';

/// Branded launch splash overlay for Caelum with smooth reveal into the first route.
class CaelumStartupSplashOverlay extends StatefulWidget {
  const CaelumStartupSplashOverlay({
    super.key,
    required this.ready,
    required this.onDismissed,
  });

  final bool ready;
  final VoidCallback onDismissed;

  @override
  State<CaelumStartupSplashOverlay> createState() =>
      _CaelumStartupSplashOverlayState();
}

class _CaelumStartupSplashOverlayState extends State<CaelumStartupSplashOverlay>
    with TickerProviderStateMixin {
  static const Color _accentColor = Color(0xFFD96B4B);
  static const Duration _introDuration = Duration(milliseconds: 680);
  static const Duration _exitDuration = Duration(milliseconds: 260);

  late final AnimationController _introController = AnimationController(
    vsync: this,
    duration: _introDuration,
  );
  late final AnimationController _exitController = AnimationController(
    vsync: this,
    duration: _exitDuration,
  );

  bool _introCompleted = false;
  bool _showSlowLoading = false;
  bool _exitStarted = false;

  @override
  void initState() {
    super.initState();
    _introController.addStatusListener(_handleIntroStatus);
    _exitController.addStatusListener(_handleExitStatus);
    _introController.forward();
  }

  @override
  void didUpdateWidget(covariant CaelumStartupSplashOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.ready && widget.ready) {
      _maybeStartExit();
    }
  }

  void _handleIntroStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && mounted) {
      _introCompleted = true;
      if (widget.ready) {
        _maybeStartExit();
      } else {
        setState(() => _showSlowLoading = true);
      }
    }
  }

  void _maybeStartExit() {
    if (_exitStarted || !_introCompleted || !widget.ready || !mounted) {
      return;
    }
    _exitStarted = true;
    _exitController.forward();
  }

  void _handleExitStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && mounted) {
      widget.onDismissed();
    }
  }

  @override
  void dispose() {
    _introController.dispose();
    _exitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF141518) : const Color(0xFFFFFFFF);
    final inkColor = isDark ? const Color(0xFFEEF0F2) : const Color(0xFF16181C);
    final subColor = isDark ? const Color(0xFF9CA0A8) : const Color(0xFF828892);
    final trackColor = isDark
        ? const Color(0xFF2A2B30)
        : const Color(0xFFEAECF0);

    final iconScale = Tween<double>(begin: 0.86, end: 1.0).animate(
      CurvedAnimation(
        parent: _introController,
        curve: const Interval(0.0, 0.45, curve: Curves.easeOutCubic),
      ),
    );
    final iconOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _introController,
        curve: const Interval(0.0, 0.28, curve: Curves.easeOut),
      ),
    );
    final wordOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _introController,
        curve: const Interval(0.20, 0.56, curve: Curves.easeOut),
      ),
    );
    final wordSlide = Tween<double>(begin: 8.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _introController,
        curve: const Interval(0.20, 0.56, curve: Curves.easeOutCubic),
      ),
    );

    final exitOpacity = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(parent: _exitController, curve: Curves.easeInOutCubic),
    );
    final exitScale = Tween<double>(begin: 1.0, end: 1.04).animate(
      CurvedAnimation(parent: _exitController, curve: Curves.easeOutCubic),
    );

    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[_introController, _exitController]),
      builder: (context, _) {
        return IgnorePointer(
          ignoring: _exitStarted,
          child: Opacity(
            opacity: exitOpacity.value,
            child: Material(
              color: bgColor,
              child: SafeArea(
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    Center(
                      child: Transform.scale(
                        scale: exitScale.value,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Opacity(
                              opacity: iconOpacity.value,
                              child: Transform.scale(
                                scale: iconScale.value,
                                child: CaelumBrandIcon(
                                  size: 72,
                                  isDark: isDark,
                                ),
                              ),
                            ),
                            const SizedBox(height: 18),
                            Opacity(
                              opacity: wordOpacity.value,
                              child: Transform.translate(
                                offset: Offset(0, wordSlide.value),
                                child: Text(
                                  'Caelum',
                                  style: TextStyle(
                                    fontSize: 25,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 1.4,
                                    color: inkColor,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 52,
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 220),
                        opacity: _showSlowLoading && !_exitStarted ? 1.0 : 0.0,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            SizedBox(
                              width: 96,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(2),
                                child: LinearProgressIndicator(
                                  minHeight: 2.5,
                                  backgroundColor: trackColor,
                                  valueColor: const AlwaysStoppedAnimation<Color>(
                                    _accentColor,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              '正在准备个人工作区…',
                              style: TextStyle(
                                fontSize: 12,
                                color: subColor,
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
      },
    );
  }
}

/// Renders the Caelum squircle icon with soft ambient shadow.
class CaelumBrandIcon extends StatelessWidget {
  const CaelumBrandIcon({
    super.key,
    required this.size,
    required this.isDark,
  });

  final double size;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final radius = size * 0.225;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: const Color(0xFFD96B4B).withValues(
              alpha: isDark ? 0.26 : 0.18,
            ),
            blurRadius: size * 0.34,
            offset: Offset(0, size * 0.08),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Image.asset(
          'assets/brand/caelum_icon.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => Container(
            color: const Color(0xFFD96B4B),
            alignment: Alignment.center,
            child: Icon(
              Icons.auto_awesome_rounded,
              color: Colors.white,
              size: size * 0.5,
            ),
          ),
        ),
      ),
    );
  }
}
