// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:operit2/ui/theme/OperitTheme.dart';

/// Shows the Message Metadata Visibility bottom sheet (`消息元信息展示`).
Future<void> showAppearanceMetaSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (sheetContext) => const _AppearanceMetaSheet(),
  );
}

class _AppearanceMetaSheet extends StatelessWidget {
  const _AppearanceMetaSheet();

  @override
  Widget build(BuildContext context) {
    final controller = OperitTheme.of(context);
    final snap = controller.themePreferenceSnapshot;
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = dark ? scheme.surfaceContainerHigh : const Color(0xFFF8F9FB);
    final bottom = MediaQuery.of(context).viewPadding.bottom;

    final previewParts = <String>[
      if (snap.showRoleName) 'Operit',
      if (snap.showModelName) 'gemini-2.5-pro',
      if (snap.showModelProvider) 'Google Gemini',
      if (snap.showMessageTimingStats) '1.2s',
      if (snap.showMessageTokenStats) '340 tokens',
      if (snap.showMessageTimestamp) '12:34',
    ];
    final previewLine = previewParts.isEmpty
        ? '当前未开启任何页眉元信息'
        : previewParts.join(' · ');

    Future<void> toggle(String field, bool value) {
      return controller.saveAppearanceFields(<String, Object?>{field: value});
    }

    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(16, 10, 16, 16 + bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: scheme.outlineVariant,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                '消息元信息展示',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.close_rounded,
                    size: 16,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: scheme.outlineVariant.withValues(alpha: 0.7),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  previewLine,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '上方展示的字段将同步出现在每条 AI 回复的页眉区域。',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: scheme.outlineVariant.withValues(alpha: 0.7),
              ),
            ),
            child: Column(
              children: <Widget>[
                _MetaRow(
                  title: '模型名称',
                  value: snap.showModelName,
                  onChanged: (v) => toggle('showModelName', v),
                ),
                _divider(scheme),
                _MetaRow(
                  title: '模型供应商',
                  value: snap.showModelProvider,
                  onChanged: (v) => toggle('showModelProvider', v),
                ),
                _divider(scheme),
                _MetaRow(
                  title: '响应耗时',
                  value: snap.showMessageTimingStats,
                  onChanged: (v) => toggle('showMessageTimingStats', v),
                ),
                _divider(scheme),
                _MetaRow(
                  title: 'Token 用量统计',
                  value: snap.showMessageTokenStats,
                  onChanged: (v) => toggle('showMessageTokenStats', v),
                ),
                _divider(scheme),
                _MetaRow(
                  title: '发送时间戳',
                  value: snap.showMessageTimestamp,
                  onChanged: (v) => toggle('showMessageTimestamp', v),
                ),
                _divider(scheme),
                _MetaRow(
                  title: '角色与用户名称',
                  value: snap.showRoleName || snap.showUserName,
                  onChanged: (v) => controller.saveAppearanceFields(
                    <String, Object?>{
                      'showRoleName': v,
                      'showUserName': v,
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 44,
            child: FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text(
                '完成',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _divider(ColorScheme scheme) => Divider(
    height: 1,
    indent: 14,
    endIndent: 14,
    color: scheme.outlineVariant.withValues(alpha: 0.5),
  );
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(
            title,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w500,
            ),
          ),
          Switch.adaptive(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
