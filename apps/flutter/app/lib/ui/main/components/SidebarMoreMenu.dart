// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:operit_ui/operit_ui.dart';

@immutable
class SidebarMenuAction<T> {
  const SidebarMenuAction({
    required this.value,
    required this.icon,
    required this.label,
    this.dividerBefore = false,
    this.danger = false,
    this.enabled = true,
  });

  final T value;
  final IconData icon;
  final String label;
  final bool dividerBefore;
  final bool danger;
  final bool enabled;
}

/// Shares the conversation row's menu presentation with sidebar directory rows.
class SidebarMoreMenuButton<T> extends StatelessWidget {
  const SidebarMoreMenuButton({
    super.key,
    required this.actions,
    required this.onSelected,
    required this.color,
    this.tooltip = '更多操作',
    this.onMenuOpenChanged,
    this.compact = false,
  });

  final List<SidebarMenuAction<T>> actions;
  final ValueChanged<T> onSelected;
  final Color color;
  final String tooltip;
  final ValueChanged<bool>? onMenuOpenChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final side = compact ? 20.0 : 24.0;
    return SizedBox(
      width: side,
      height: side,
      child: PopupMenuButton<T>(
        tooltip: tooltip,
        padding: EdgeInsets.zero,
        borderRadius: BorderRadius.circular(8),
        color: palette.surface,
        elevation: 6,
        shadowColor: palette.shadow,
        offset: const Offset(0, 4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: palette.lineSoft),
        ),
        constraints: const BoxConstraints(minWidth: 118, maxWidth: 156),
        menuPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        onOpened: () => onMenuOpenChanged?.call(true),
        onCanceled: () => onMenuOpenChanged?.call(false),
        onSelected: (action) {
          onMenuOpenChanged?.call(false);
          onSelected(action);
        },
        child: ThemeHistoryMoreGlyph(
          color: color,
          side: side,
          compact: compact,
        ),
        itemBuilder: (context) => buildSidebarMenuItems(context, actions),
      ),
    );
  }
}

/// Opens the same compact menu at a long-press or secondary-click position.
Future<T?> showSidebarContextMenu<T>(
  BuildContext context, {
  required Offset position,
  required List<SidebarMenuAction<T>> actions,
}) {
  final palette = OperitPalette.of(context);
  final overlay =
      Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
  return showMenu<T>(
    context: context,
    position: RelativeRect.fromRect(
      Rect.fromLTWH(
        overlay.globalToLocal(position).dx,
        overlay.globalToLocal(position).dy,
        0,
        0,
      ),
      Offset.zero & overlay.size,
    ),
    color: palette.surface,
    elevation: 6,
    shadowColor: palette.shadow,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(color: palette.lineSoft),
    ),
    constraints: const BoxConstraints(minWidth: 118, maxWidth: 156),
    menuPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
    items: buildSidebarMenuItems(context, actions),
  );
}

List<PopupMenuEntry<T>> buildSidebarMenuItems<T>(
  BuildContext context,
  List<SidebarMenuAction<T>> actions,
) {
  final palette = OperitPalette.of(context);
  return [
    for (final action in actions) ...<PopupMenuEntry<T>>[
      if (action.dividerBefore) const PopupMenuDivider(height: 9),
      PopupMenuItem<T>(
        value: action.value,
        enabled: action.enabled,
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              action.icon,
              size: 14.5,
              color: action.enabled
                  ? palette.ink3
                  : palette.ink3.withValues(alpha: 0.45),
            ),
            const SizedBox(width: 9),
            Flexible(
              child: Text(
                action.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: action.enabled
                      ? palette.ink
                      : palette.ink3.withValues(alpha: 0.45),
                  letterSpacing: -0.1,
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  ];
}
