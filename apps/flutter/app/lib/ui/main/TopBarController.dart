// ignore_for_file: file_names

import 'package:flutter/widgets.dart';
import 'package:flutter/scheduler.dart';

typedef TopBarActionsBuilder = List<Widget> Function(BuildContext context);
typedef TopBarTitleBuilder = Widget Function(BuildContext context);

class TopBarTitleContent {
  const TopBarTitleContent(
    this.content, {
    this.toolbarHeight,
    this.surfaceColor,
    this.leading,
    this.onLeadingTap,
    this.leadingTooltip,
    this.hideAppBarEntries = false,
  });

  final TopBarTitleBuilder content;

  /// Replaces the shell's navigation mark (drawer / back) for pages that need
  /// their own leading affordance, such as the chat selection header.
  final WidgetBuilder? leading;
  final VoidCallback? onLeadingTap;
  final String? leadingTooltip;

  /// Hides shell-level app bar entries while the page owns the whole bar.
  final bool hideAppBarEntries;

  /// Optional page-specific bar height; keeps compact pages from inheriting
  /// the shared chrome height.
  final double? toolbarHeight;

  /// Lets the page paint the bar with the surface its body already draws.
  ///
  /// Pages that lay a scrim over a custom background would otherwise leave the
  /// chrome fully transparent, so the wallpaper ran at full strength behind the
  /// title and stopped abruptly at the body's darker sheet. Returning null
  /// keeps the shell's default (transparent over the background, surface
  /// otherwise).
  final Color? Function(BuildContext context)? surfaceColor;
}

class TopBarController extends ChangeNotifier {
  TopBarActionsBuilder? _actions;
  Object? _actionsOwner;
  TopBarTitleContent? _titleContent;
  Object? _titleContentOwner;
  bool _notificationScheduled = false;
  bool _disposed = false;

  TopBarActionsBuilder? get actions => _actions;
  TopBarTitleContent? get titleContent => _titleContent;

  void setActions(TopBarActionsBuilder actions, {Object? owner}) {
    _actions = actions;
    _actionsOwner = owner;
    _notifySafely();
  }

  void clearActions({Object? owner}) {
    if (owner != null &&
        _actionsOwner != null &&
        !identical(owner, _actionsOwner)) {
      return;
    }
    _actions = null;
    _actionsOwner = null;
    _notifySafely();
  }

  void setTitleContent(TopBarTitleContent titleContent, {Object? owner}) {
    _titleContent = titleContent;
    _titleContentOwner = owner;
    _notifySafely();
  }

  void clearTitleContent({Object? owner}) {
    if (owner != null &&
        _titleContentOwner != null &&
        !identical(owner, _titleContentOwner)) {
      return;
    }
    _titleContent = null;
    _titleContentOwner = null;
    _notifySafely();
  }

  void clear() {
    _actions = null;
    _actionsOwner = null;
    _titleContent = null;
    _titleContentOwner = null;
    _notifySafely();
  }

  void _notifySafely() {
    if (_disposed) {
      return;
    }
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.idle) {
      notifyListeners();
      return;
    }
    if (_notificationScheduled) {
      return;
    }
    _notificationScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _notificationScheduled = false;
      if (_disposed) {
        return;
      }
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class TopBarScope extends InheritedWidget {
  const TopBarScope({
    super.key,
    required this.controller,
    required super.child,
  });

  final TopBarController controller;

  static TopBarController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<TopBarScope>();
    if (scope == null) {
      throw StateError('TopBarScope is not installed');
    }
    return scope.controller;
  }

  @override
  bool updateShouldNotify(TopBarScope oldWidget) {
    return controller != oldWidget.controller;
  }
}
