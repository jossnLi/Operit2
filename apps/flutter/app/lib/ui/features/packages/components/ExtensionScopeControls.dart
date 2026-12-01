// ignore_for_file: file_names
import 'package:flutter/material.dart';

import '../../../common/components/OperitDialog.dart';

/// Asks where a new extension should live and explains shared configuration.
Future<String?> chooseExtensionScope(BuildContext context) =>
    showOperitDialog<String>(
      context: context,
      builder: (context) => OperitDialogScaffold(
        title: '选择存放位置',
        maxWidth: 420,
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _ScopeChoice(
              value: 'device',
              title: '仅本设备',
              detail: '内容和配置仅保存在本设备，不同步到其他设备。',
            ),
            _ScopeChoice(
              value: 'space',
              title: '设备空间',
              detail: '内容、配置和启用状态同步到空间中的其他设备。配置中的密钥也会共享。',
            ),
          ],
        ),
      ),
    );

class _ScopeChoice extends StatelessWidget {
  const _ScopeChoice({
    required this.value,
    required this.title,
    required this.detail,
  });

  final String value;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => Navigator.pop(context, value),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontSize: 13.5,
                height: 1.2,
                letterSpacing: 0,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              detail,
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 11,
                height: 1.3,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
