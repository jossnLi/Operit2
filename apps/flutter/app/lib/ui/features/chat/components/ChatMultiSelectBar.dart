// ignore: file_names

import 'package:flutter/material.dart';

import 'package:operit2/ui/common/icons/operit_icons.dart';

/// Bottom action dock shown while chat messages are being multi-selected.
///
/// Selection state (exit, count, select-all) lives in the top bar, so the dock
/// only carries the three actions users actually came for. Each action has a
/// text label instead of relying on an ambiguous icon, and deletion sits behind
/// a divider in a restrained danger style.
class ChatMultiSelectBar extends StatelessWidget {
  const ChatMultiSelectBar({
    super.key,
    required this.selectedCount,
    required this.onCopy,
    required this.onShareImage,
    required this.onDelete,
  });

  final int selectedCount;
  final VoidCallback? onCopy;
  final VoidCallback? onShareImage;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final hasSelection = selectedCount > 0;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(12, 6, 12, 12),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (!hasSelection) ...<Widget>[
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHigh.withValues(
                      alpha: 0.92,
                    ),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: colorScheme.outlineVariant.withValues(alpha: 0.3),
                      width: 0.8,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    child: Text(
                      '轻点消息进行选择',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 12.5,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              Material(
                color: colorScheme.surface.withValues(alpha: 0.98),
                elevation: 4,
                shadowColor: Colors.black.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(28),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 7,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        _MultiSelectActionButton(
                          icon: OperitIcons.content_copy_outlined,
                          label: '复制',
                          emphasized: true,
                          onTap: hasSelection ? onCopy : null,
                        ),
                        const SizedBox(width: 4),
                        _MultiSelectActionButton(
                          icon: OperitIcons.ios_share_rounded,
                          label: '生成长图',
                          onTap: hasSelection ? onShareImage : null,
                        ),
                        const SizedBox(width: 4),
                        Container(
                          width: 1,
                          height: 24,
                          margin: const EdgeInsets.symmetric(horizontal: 6),
                          color: colorScheme.outlineVariant.withValues(
                            alpha: 0.45,
                          ),
                        ),
                        _MultiSelectActionButton(
                          icon: OperitIcons.delete_outline_rounded,
                          label: '删除',
                          destructive: true,
                          onTap: hasSelection ? onDelete : null,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MultiSelectActionButton extends StatelessWidget {
  const _MultiSelectActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.emphasized = false,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool emphasized;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final enabled = onTap != null;
    final Color foreground;
    final Color background;
    if (!enabled) {
      foreground = colorScheme.onSurfaceVariant.withValues(alpha: 0.42);
      background = Colors.transparent;
    } else if (destructive) {
      foreground = colorScheme.error;
      background = Colors.transparent;
    } else if (emphasized) {
      foreground = colorScheme.primary;
      background = colorScheme.primary.withValues(alpha: 0.18);
    } else {
      foreground = colorScheme.onSurface;
      background = Colors.transparent;
    }
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: SizedBox(
          height: 44,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(icon, size: 18, color: foreground),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.2,
                    fontWeight: FontWeight.w600,
                    color: foreground,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
