// ignore_for_file: file_names

import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../common/components/OperitDialog.dart';
import 'StoreVisuals.dart' show storeCardRadius;

/// Tone of one action in [PackageActionBar].
enum PackageActionTone {
  /// Primary decision of the page; the only filled capsule on screen.
  primary,

  /// Quiet alternative, e.g. cancel or open.
  neutral,

  /// Destructive action such as uninstall. The label turns to the error colour
  /// while the capsule keeps the neutral frame, so it never outweighs the
  /// decision beside it.
  danger,
}

/// One capsule inside [PackageActionBar].
class PackageActionButton {
  const PackageActionButton({
    required this.label,
    required this.tone,
    this.onPressed,
    this.busy = false,
  });

  final String label;
  final PackageActionTone tone;
  final VoidCallback? onPressed;
  final bool busy;
}

/// Bottom action bar of a package surface.
///
/// Two 44-high capsules of equal width sit on a frosted strip with a hairline
/// on top, the same frame as the settings pages: a destructive action placed in
/// the scroll body can be scrolled past, or read as ordinary content.
class PackageActionBar extends StatelessWidget {
  const PackageActionBar({
    super.key,
    this.secondary,
    this.primary,
    this.note,
  }) : assert(
         secondary != null || primary != null,
         'A bar with no action would be an empty strip.',
       );

  final PackageActionButton? secondary;
  final PackageActionButton? primary;

  /// One muted line above the capsules, e.g. why an action is unavailable.
  final String? note;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final note = this.note;
    final capsules = <Widget>[
      if (secondary != null) Expanded(child: _Capsule(action: secondary!)),
      if (primary != null) Expanded(child: _Capsule(action: primary!)),
    ];
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colorScheme.surface.withValues(alpha: 0.76),
            border: Border(
              top: BorderSide(
                color: colorScheme.outlineVariant.withValues(alpha: 0.4),
              ),
            ),
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              note == null ? 10 : 12,
              16,
              10 + MediaQuery.paddingOf(context).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (note != null) ...<Widget>[
                  Text(
                    note,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                Row(
                  children: <Widget>[
                    for (var index = 0; index < capsules.length; index++) ...<Widget>[
                      if (index > 0) const SizedBox(width: 10),
                      capsules[index],
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Capsule extends StatelessWidget {
  const _Capsule({required this.action});

  final PackageActionButton action;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final enabled = action.onPressed != null && !action.busy;
    final foreground = switch (action.tone) {
      PackageActionTone.primary => colorScheme.onPrimary,
      PackageActionTone.danger => colorScheme.error,
      PackageActionTone.neutral => colorScheme.onSurface,
    };
    final background = switch (action.tone) {
      PackageActionTone.primary => colorScheme.primary,
      _ => colorScheme.surface.withValues(alpha: 0.55),
    };
    final borderColor = switch (action.tone) {
      PackageActionTone.primary => colorScheme.primary,
      PackageActionTone.danger => colorScheme.error.withValues(alpha: 0.3),
      PackageActionTone.neutral => colorScheme.outlineVariant.withValues(
        alpha: 0.7,
      ),
    };
    return Semantics(
      button: true,
      enabled: enabled,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: enabled ? action.onPressed : null,
          borderRadius: BorderRadius.circular(PackageActionBarMetrics.capsule / 2),
          child: Container(
            height: PackageActionBarMetrics.capsule,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: enabled ? background : background.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(
                PackageActionBarMetrics.capsule / 2,
              ),
              border: Border.all(
                color: enabled
                    ? borderColor
                    : borderColor.withValues(alpha: 0.5),
              ),
            ),
            child: action.busy
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.8,
                      color: foreground,
                    ),
                  )
                : Text(
                    action.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelLarge?.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.1,
                      color: enabled
                          ? foreground
                          : foreground.withValues(alpha: 0.45),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// Confirmation used by the destructive side of [PackageActionBar]: the bar
/// cannot host an inline confirm, so the shared dialog surface carries the
/// consequence line and the paired decision.
Future<bool> confirmPackageAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
}) async {
  final confirmed = await showOperitDialog<bool>(
    context: context,
    builder: (context) => OperitConfirmDialog(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      destructive: true,
    ),
  );
  return confirmed ?? false;
}

/// Measurements shared by the bar and the pages that host it.
abstract final class PackageActionBarMetrics {
  /// Height of the capsule itself.
  static const double capsule = 44;

  /// Extra bottom padding the scroll body needs under the bar.
  static const double scrollInset = capsule + 34;
}

/// Frame radius of the bar, kept aligned with [storeCardRadius].
BorderRadius packageActionBarRadius() => BorderRadius.vertical(
  top: Radius.circular(storeCardRadius.topLeft.x),
);
