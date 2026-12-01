// ignore_for_file: file_names

import 'package:flutter/material.dart';

/// One line describing a settings asset, with its actions on the trailing edge.
///
/// The row used to stack a tinted icon block above a right-aligned button
/// group, which made every asset twice as tall as a normal setting and read as
/// a card inside a card. It is now a single 52dp row: a monochrome glyph, the
/// title and its subtitle, and the actions the page passes in — which should be
/// text buttons rather than filled ones.
class SettingsAssetTile extends StatelessWidget {
  /// Creates a settings asset tile.
  const SettingsAssetTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.actions,
    this.bottom,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final List<Widget> actions;
  final Widget? bottom;

  /// Builds the asset line, its trailing actions, and optional controls.
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Row(
              children: <Widget>[
                Icon(
                  icon,
                  size: 17,
                  color: colorScheme.onSurfaceVariant.withValues(alpha: 0.9),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.3,
                          color: colorScheme.onSurface,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.45,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                if (actions.isNotEmpty) ...<Widget>[
                  const SizedBox(width: 8),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      for (
                        var index = 0;
                        index < actions.length;
                        index++
                      ) ...<Widget>[
                        if (index > 0) const SizedBox(width: 4),
                        actions[index],
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (bottom != null) ...<Widget>[const SizedBox(height: 8), bottom!],
        ],
      ),
    );
  }
}
