// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:operit_ui/operit_ui.dart' show OperitPalette;

import '../workspace/WorkspaceFileIcon.dart';
import '../workspace/WorkspaceInlineDiff.dart';
import 'ToolDisplayComponents.dart' show cleanToolPath;

import 'package:operit2/ui/common/icons/operit_icons.dart';
class FileDiff {
  const FileDiff({
    required this.path,
    required this.diffContent,
    required this.details,
  });

  final String path;
  final String diffContent;
  final String details;
}

/// One file diff rendered as an integrated code card (Cursor-style).
class FileDiffDisplay extends StatelessWidget {
  const FileDiffDisplay({
    super.key,
    required this.diff,
    this.showHeader = true,
    this.actionTitle,
    this.isExpanded = true,
    this.onToggleExpand,
  });

  final FileDiff diff;
  final bool showHeader;
  final String? actionTitle;
  final bool isExpanded;
  final VoidCallback? onToggleExpand;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = OperitPalette.of(context);
    final stats = showHeader
        ? unifiedDiffStats(diff.diffContent)
        : (additions: 0, deletions: 0);
    final (fileName, directory) = _splitPath(diff.path);
    return SelectionContainer.disabled(
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 2, bottom: 6),
        decoration: BoxDecoration(
          color: palette.isDark
              ? palette.surfaceAlt.withValues(alpha: 0.8)
              : Color.alphaBlend(
                  palette.accent.withValues(alpha: 0.03),
                  palette.surfaceAlt,
                ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: palette.line.withValues(alpha: 0.55)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (showHeader)
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: onToggleExpand,
                  borderRadius: isExpanded
                      ? const BorderRadius.vertical(top: Radius.circular(16))
                      : BorderRadius.circular(16),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 8,
                    ),
                    child: Row(
                      children: <Widget>[
                        buildWorkspaceFileIcon(fileName, size: 14),
                        const SizedBox(width: 8),
                        if (actionTitle != null && actionTitle!.isNotEmpty) ...<Widget>[
                          Text(
                            actionTitle!,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: palette.ink3,
                              fontWeight: FontWeight.w500,
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              children: <InlineSpan>[
                                TextSpan(
                                  text: fileName,
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: palette.ink2,
                                    fontWeight: FontWeight.w500,
                                    fontFamily: 'monospace',
                                    fontSize: 11,
                                  ),
                                ),
                                if (directory.isNotEmpty)
                                  TextSpan(
                                    text: '  $directory',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: palette.ink3,
                                      fontFamily: 'monospace',
                                      fontSize: 10.6,
                                    ),
                                  ),
                              ],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (stats.additions > 0) ...<Widget>[
                          Text(
                            '+${stats.additions}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: palette.ok,
                              fontWeight: FontWeight.w600,
                              fontFamily: 'monospace',
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        if (stats.deletions > 0) ...<Widget>[
                          Text(
                            '-${stats.deletions}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: palette.bad,
                              fontWeight: FontWeight.w600,
                              fontFamily: 'monospace',
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(width: 6),
                        ] else if (stats.additions > 0) ...<Widget>[
                          Text(
                            '-0',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: palette.ink3,
                              fontWeight: FontWeight.w600,
                              fontFamily: 'monospace',
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        if (onToggleExpand != null)
                          Icon(
                            isExpanded
                                ? OperitIcons.unfold_less_rounded
                                : OperitIcons.unfold_more_rounded,
                            size: 14,
                            color: theme.colorScheme.onSurfaceVariant
                                .withValues(alpha: 0.7),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            if (isExpanded) ...<Widget>[
              if (showHeader)
                Divider(
                  height: 1,
                  thickness: 1,
                  color: theme.colorScheme.outlineVariant
                      .withValues(alpha: 0.25),
                ),
              WorkspaceInlineDiff(
                diff: diff.diffContent,
                filePath: diff.path,
                embedded: true,
                allowImplicitHunks: true,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

(String, String) _splitPath(String rawPath) {
  final normalized = cleanToolPath(rawPath).replaceAll('\\', '/');
  final slash = normalized.lastIndexOf('/');
  if (slash == -1) {
    return (normalized, '');
  }
  return (
    normalized.substring(slash + 1),
    normalized.substring(0, slash),
  );
}

List<FileDiff> extractFileDiffs(String resultContent) {
  return RegExp(
    r'<file-diff\b([^>]*)>([\s\S]*?)<\/file-diff>',
    caseSensitive: false,
  ).allMatches(resultContent).map((match) {
    final attrs = match.group(1) ?? '';
    final body = match.group(2) ?? '';
    final path =
        RegExp(
          r'\bpath="([^"]*)"',
          caseSensitive: false,
        ).firstMatch(attrs)?.group(1) ??
        '';
    final details =
        RegExp(
          r'\bdetails="([^"]*)"',
          caseSensitive: false,
        ).firstMatch(attrs)?.group(1) ??
        '';
    final cdata = RegExp(
      r'<!\[CDATA\[([\s\S]*?)\]\]>',
      caseSensitive: false,
    ).firstMatch(body)?.group(1);
    return FileDiff(
      path: _decodeXmlText(path),
      details: _decodeXmlText(details),
      diffContent: _decodeXmlText((cdata ?? body).trim()),
    );
  }).toList();
}

String _decodeXmlText(String input) {
  return input
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&apos;', "'");
}
