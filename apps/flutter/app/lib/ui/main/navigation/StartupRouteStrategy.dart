// ignore_for_file: file_names

import 'package:flutter/material.dart';

import '../../features/announcement/RemoteAnnouncementHost.dart';
import '../../common/ChatBackupDirectoryPanel.dart';

import '../screens/OperitMainScreen.dart';
import 'StartupSplashOverlay.dart';

typedef StartupRouteCompleteCallback = void Function();
typedef StartupRoutePageBuilder =
    Widget Function(
      BuildContext context,
      StartupRouteCompleteCallback complete,
    );

abstract class StartupRouteStrategy {
  const StartupRouteStrategy();

  Future<StartupRouteDecision?> resolve();
}

class StartupRouteDecision {
  const StartupRouteDecision({required this.builder});

  final StartupRoutePageBuilder builder;
}

class StartupRouteRegistry {
  final List<StartupRouteStrategy> _strategies = <StartupRouteStrategy>[];

  void register(StartupRouteStrategy strategy) {
    for (final registered in _strategies) {
      if (registered.runtimeType == strategy.runtimeType) {
        return;
      }
    }
    _strategies.add(strategy);
  }

  List<StartupRouteStrategy> strategies() {
    return List<StartupRouteStrategy>.unmodifiable(_strategies);
  }
}

class StartupRouteHost extends StatefulWidget {
  const StartupRouteHost({super.key, required this.registry});

  final StartupRouteRegistry registry;

  @override
  State<StartupRouteHost> createState() => _StartupRouteHostState();
}

class _StartupRouteHostState extends State<StartupRouteHost> {
  late Future<StartupRouteDecision?> _decisionFuture;
  bool _startupRouteCompleted = false;
  bool _splashDismissed = false;

  @override
  void initState() {
    super.initState();
    _decisionFuture = _resolveStartupRoute();
  }

  @override
  void didUpdateWidget(covariant StartupRouteHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.registry != widget.registry) {
      _startupRouteCompleted = false;
      _decisionFuture = _resolveStartupRoute();
    }
  }

  Future<StartupRouteDecision?> _resolveStartupRoute() async {
    for (final strategy in widget.registry.strategies()) {
      final decision = await strategy.resolve();
      if (decision != null) {
        return decision;
      }
    }
    return null;
  }

  void _completeStartupRoute() {
    if (!mounted) {
      return;
    }
    setState(() {
      _startupRouteCompleted = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<StartupRouteDecision?>(
      future: _decisionFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          Error.throwWithStackTrace(snapshot.error!, snapshot.stackTrace!);
        }
        final isReady = snapshot.connectionState == ConnectionState.done;
        final Widget content;
        if (!isReady) {
          content = const StartupRouteShell();
        } else if (_startupRouteCompleted) {
          content = const ChatBackupHost(
            child: RemoteAnnouncementHost(child: OperitMainScreen()),
          );
        } else {
          final decision = snapshot.data;
          if (decision != null) {
            content = decision.builder(context, _completeStartupRoute);
          } else {
            content = const ChatBackupHost(
              child: RemoteAnnouncementHost(child: OperitMainScreen()),
            );
          }
        }
        if (_splashDismissed) {
          return content;
        }
        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            content,
            CaelumStartupSplashOverlay(
              ready: isReady,
              onDismissed: () {
                if (mounted) {
                  setState(() => _splashDismissed = true);
                }
              },
            ),
          ],
        );
      },
    );
  }
}

class StartupRouteShell extends StatelessWidget {
  const StartupRouteShell({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: isDark ? const Color(0xFF141518) : const Color(0xFFFFFFFF),
      child: Center(
        child: CaelumBrandIcon(size: 72, isDark: isDark),
      ),
    );
  }
}
