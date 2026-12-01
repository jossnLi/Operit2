// ignore_for_file: file_names

import 'package:flutter/material.dart';

import '../../../../core/proxy/generated/CoreProxyModels.g.dart' as core_proxy;
import '../../settings/components/SettingsControlStyles.dart';
import 'StoreDetailKit.dart';
import 'StoreVisuals.dart';

/// One headline figure of the creator's account card.
class CreatorStat {
  const CreatorStat({
    required this.label,
    required this.value,
    this.attention = false,
  });

  final String label;

  /// Null while the figure is not known yet.
  final int? value;

  /// Draws the figure in the error color while it is above zero.
  final bool attention;
}

/// Who is publishing: the GitHub profile with the numbers that matter, or the
/// invitation to sign in.
class CreatorAccountCard extends StatelessWidget {
  const CreatorAccountCard({
    super.key,
    required this.loading,
    required this.user,
    required this.stats,
    required this.onLogin,
    required this.onLogout,
  });

  /// The saved login has not been read yet.
  final bool loading;
  final core_proxy.CoreDataPreferencesGitHubAuthPreferencesGitHubUser? user;
  final List<CreatorStat> stats;
  final VoidCallback onLogin;
  final Future<void> Function() onLogout;

  @override
  Widget build(BuildContext context) {
    final user = this.user;
    if (loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: StoreShimmer(
          child: Row(
            children: <Widget>[
              StoreSkeletonBox(width: 22, height: 22, radius: 7),
              SizedBox(width: 12),
              StoreSkeletonBox(width: 120, height: 12),
            ],
          ),
        ),
      );
    }
    if (user == null) {
      return _SignedOut(onLogin: onLogin);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        StoreInlineConfirm(
          trigger: (context, requestConfirm) =>
              _Identity(user: user, onLogout: requestConfirm),
          message: '退出后将无法发布或管理市场内容。已安装的扩展不受影响，随时可以重新登录。',
          confirmLabel: '退出登录',
          onConfirm: onLogout,
        ),
        const SizedBox(height: 8),
        _StatLine(stats: stats),
      ],
    );
  }
}

class _Identity extends StatelessWidget {
  const _Identity({required this.user, required this.onLogout});

  final core_proxy.CoreDataPreferencesGitHubAuthPreferencesGitHubUser user;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final name = user.name?.trim();
    final displayName = name == null || name.isEmpty ? user.login : name;
    return Row(
      children: <Widget>[
        StoreAvatar(name: displayName, url: user.avatarUrl, radius: 11),
        const SizedBox(width: 12),
        Expanded(
          child: Row(
            children: <Widget>[
              Flexible(
                child: Text(
                  displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontSize: 13.5,
                    height: 1.2,
                    letterSpacing: 0,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '@${user.login}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 11,
                  height: 1.2,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          'GitHub 已连接',
          style: theme.textTheme.bodySmall?.copyWith(
            fontSize: 11,
            height: 1.2,
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: 4),
        TextButton(
          onPressed: onLogout,
          style: SettingsControlStyles.sectionTextButton(),
          child: const Text('退出'),
        ),
      ],
    );
  }
}

/// Figures in one quiet line instead of tiles.
class _StatLine extends StatelessWidget {
  const _StatLine({required this.stats});

  final List<CreatorStat> stats;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    if (stats.isEmpty) return const SizedBox.shrink();
    final spans = <InlineSpan>[];
    for (var index = 0; index < stats.length; index += 1) {
      final stat = stats[index];
      final value = stat.value;
      final alert = stat.attention && value != null && value > 0;
      if (index > 0) {
        spans.add(
          TextSpan(
            text: ' · ',
            style: TextStyle(color: colorScheme.outline.withValues(alpha: 0.6)),
          ),
        );
      }
      spans.add(
        TextSpan(
          text: value == null ? '–' : '$value',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: alert ? colorScheme.error : colorScheme.onSurface,
            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
          ),
        ),
      );
      spans.add(TextSpan(text: ' ${stat.label}'));
    }
    return Text.rich(
      TextSpan(children: spans),
      style: theme.textTheme.bodySmall?.copyWith(
        fontSize: 11,
        height: 1.25,
        color: colorScheme.onSurfaceVariant,
      ),
    );
  }
}

class _SignedOut extends StatelessWidget {
  const _SignedOut({required this.onLogin});

  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '登录 GitHub，开始创作',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontSize: 13.5,
                  height: 1.2,
                  letterSpacing: 0,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                '发布插件、技能和 MCP，跟踪审核进度，接收评论与审核通知。',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 11,
                  height: 1.3,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        FilledButton(
          onPressed: onLogin,
          style: SettingsControlStyles.sectionFilledButton(),
          child: const Text('登录 GitHub'),
        ),
      ],
    );
  }
}
