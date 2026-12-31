// ignore_for_file: file_names

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:operit_ui/operit_ui.dart'
    show operitDesignBridgeEnabled, OperitDesignSource, OperitPalette;
import 'package:flutter/services.dart';

import '../../../../../l10n/generated/app_localizations.dart';
import '../../../../common/interactions/ChainedScrollController.dart';
import 'ChatActivityDisclosure.dart';
import 'ChatActivityRowStyle.dart';
import 'FileDiffDisplay.dart';
import 'ToolCallTimingRegistry.dart';
import '../workspace/WorkspaceFileIcon.dart';
import '../workspace/WorkspaceInlineDiff.dart' show unifiedDiffStats;

import 'package:operit2/ui/common/icons/operit_icons.dart';

class CompactToolDisplay extends StatelessWidget {
  const CompactToolDisplay({
    super.key,
    required this.toolName,
    required this.params,
    required this.textColor,
    required this.isStreaming,
    this.display,
  });

  final String toolName;
  final String params;
  final Color textColor;
  final bool isStreaming;
  final ToolDisplayDeclaration? display;

  @override
  Widget build(BuildContext context) {
    return ToolCallRow(
      presentation: ToolPresentation.fromCall(
        toolName,
        params,
        display: display,
      ),
      isStreaming: isStreaming,
    );
  }
}

class DetailedToolDisplay extends StatelessWidget {
  const DetailedToolDisplay({
    super.key,
    required this.toolName,
    required this.params,
    required this.textColor,
    required this.isStreaming,
    this.display,
  });

  final String toolName;
  final String params;
  final Color textColor;
  final bool isStreaming;
  final ToolDisplayDeclaration? display;

  @override
  Widget build(BuildContext context) {
    return ToolCallRow(
      presentation: ToolPresentation.fromCall(
        toolName,
        params,
        display: display,
      ),
      isStreaming: isStreaming,
    );
  }
}

class CodeContentWithLineNumbers extends StatelessWidget {
  const CodeContentWithLineNumbers({
    super.key,
    required this.lines,
    required this.textColor,
  });

  final List<String> lines;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (var index = 0; index < lines.length; index++)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SizedBox(
                width: 40,
                child: Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(
                    '${index + 1}',
                    textAlign: TextAlign.end,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  lines[index],
                  softWrap: true,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: textColor.withValues(alpha: 0.8),
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

enum ToolResultRenderer { text, directory, fileDiff }

/// Immutable display metadata supplied by the registered tool owner.
class ToolDisplayDeclaration {
  const ToolDisplayDeclaration({
    required this.labels,
    this.icon = 'tool',
    this.targetParameter,
    this.resultRenderer = ToolResultRenderer.text,
  });

  factory ToolDisplayDeclaration.fromJson(Map<String, dynamic> json) =>
      ToolDisplayDeclaration(
        labels: (json['label'] as Map? ?? const {}).map(
          (key, value) => MapEntry(key.toString(), value.toString()),
        ),
        icon: json['icon'] as String? ?? 'tool',
        targetParameter: json['targetParameter'] as String?,
        resultRenderer: switch (json['resultRenderer']) {
          'directory' => ToolResultRenderer.directory,
          'fileDiff' => ToolResultRenderer.fileDiff,
          _ => ToolResultRenderer.text,
        },
      );

  final Map<String, String> labels;
  final String icon;
  final String? targetParameter;
  final ToolResultRenderer resultRenderer;

  String labelFor(Locale locale, String fallback) =>
      labels[locale.toLanguageTag()] ??
      labels[locale.languageCode] ??
      labels['default'] ??
      labels['en'] ??
      (labels.isNotEmpty ? labels.values.first : fallback);
}

/// Decodes only explicit renderer metadata, accepting raw events or XML attributes.
Map<String, dynamic>? decodeToolMetadata(String? value) {
  if (value == null || value.isEmpty) return null;
  for (final candidate in [value, unescapeXmlForDisplay(value)]) {
    try {
      final decoded = jsonDecode(candidate);
      if (decoded is Map<String, dynamic>) return decoded;
    } on FormatException {
      continue;
    }
  }
  return null;
}

ToolDisplayDeclaration? toolDisplayFromAttributes(
  Map<String, String>? attributes,
) {
  final json = decodeToolMetadata(attributes?['display']);
  if (json == null || json['label'] is! Map) return null;
  final labels = json['label'] as Map;
  if (labels.entries.any(
        (entry) => entry.key is! String || entry.value is! String,
      ) ||
      (json['icon'] != null && json['icon'] is! String) ||
      (json['targetParameter'] != null && json['targetParameter'] is! String) ||
      (json['resultRenderer'] != null && json['resultRenderer'] is! String)) {
    return null;
  }
  return ToolDisplayDeclaration.fromJson(json);
}

class ToolPresentation {
  const ToolPresentation({
    required this.toolName,
    required this.icon,
    String? parameterSummary,
    required this.result,
    required this.isSuccess,
    required this.fileDiffs,
    this.rawParams = '',
    this.callId,
    this.display,
    this.resultData,
    this.elapsed,
    this.startedAt,
  }) : _parameterSummary = parameterSummary;

  factory ToolPresentation.fromCall(
    String toolName,
    String params, {
    String? callId,
    String result = '',
    bool? isSuccess,
    ToolDisplayDeclaration? display,
    Map<String, dynamic>? resultData,
    Duration? elapsed,
    DateTime? startedAt,
  }) {
    final call = normalizeToolDisplayForStrictProxy(toolName, params);
    return ToolPresentation(
      toolName: call.toolName,
      callId: callId,
      icon: toolDisplayIcon(display?.icon, toolName: call.toolName),
      rawParams: call.params,
      result: result,
      isSuccess: isSuccess,
      display: display,
      resultData: resultData,
      elapsed: elapsed,
      startedAt: startedAt,
      fileDiffs: fileDiffsForResult(result, resultData, display: display),
    );
  }

  factory ToolPresentation.fromResult(
    String toolName,
    String result, {
    required bool isSuccess,
    ToolDisplayDeclaration? display,
    Map<String, dynamic>? resultData,
  }) => ToolPresentation.fromCall(
    toolName,
    '',
    result: result,
    isSuccess: isSuccess,
    display: display,
    resultData: resultData,
  );

  final String toolName;
  final String? callId;
  final IconData icon;
  final String rawParams;
  final String? _parameterSummary;
  final String result;
  final bool? isSuccess;
  final ToolDisplayDeclaration? display;
  final Map<String, dynamic>? resultData;
  final List<FileDiff> fileDiffs;

  /// 已完成调用的实测耗时；历史回放或未测到时为 null，行尾留空。
  final Duration? elapsed;

  /// 调用上屏时刻，运行中的行用它每秒刷新已走秒数。
  final DateTime? startedAt;

  /// Formats the full parameter payload only when its details are requested.
  String get parameterSummary =>
      _parameterSummary ?? formatToolParameters(rawParams);

  bool get hasParameters =>
      _parameterSummary?.isNotEmpty ?? rawParams.isNotEmpty;

  bool get hasDetails =>
      hasParameters ||
      result.isNotEmpty ||
      resultData != null ||
      fileDiffs.isNotEmpty;

  bool get hasDirectoryListing =>
      display?.resultRenderer == ToolResultRenderer.directory &&
      isDirectoryListingData(resultData);

  String get target {
    final parameter = display?.targetParameter;
    return parameter == null
        ? ''
        : extractToolParamMap(rawParams)[parameter] ?? '';
  }
}

/// Selects a visual for a declared semantic icon, independently of tool names.
///
/// [toolName] is only consulted when the declaration is missing or carries an
/// unknown semantic, so built-in tools without a display declaration still get
/// an icon that matches what they actually do instead of the wrench fallback.
IconData toolDisplayIcon(String? icon, {String? toolName}) {
  final resolved = _declaredToolDisplayIcon(icon);
  return resolved ??
      _inferredToolDisplayIcon(toolName) ??
      OperitIcons.build_outlined;
}

IconData? _declaredToolDisplayIcon(String? icon) => switch (icon) {
  'file' => OperitIcons.description_outlined,
  'folder' => OperitIcons.folder_outlined,
  'edit' => OperitIcons.edit_outlined,
  'delete' => OperitIcons.delete_outline_rounded,
  'search' => OperitIcons.search_rounded,
  'terminal' || 'console' => OperitIcons.terminal_rounded,
  'web' || 'navigate' || 'goto' => OperitIcons.language_rounded,
  'download' => OperitIcons.download_outlined,
  'upload' => OperitIcons.file_upload_outlined,
  'package' => OperitIcons.extension_outlined,
  'time' || 'wait' => OperitIcons.schedule_rounded,
  'notification' => OperitIcons.notifications_outlined,
  'clipboard' => OperitIcons.content_paste_outlined,
  'audio' => OperitIcons.volume_up_outlined,
  'info' => OperitIcons.info_outline_rounded,
  'screen' => OperitIcons.screenshot_outlined,
  'snapshot' => OperitIcons.description_outlined,
  'tap' => OperitIcons.touch_app_outlined,
  'double_tap' || 'cursor' => OperitIcons.ads_click_outlined,
  'long_press' || 'drag' => OperitIcons.pan_tool_outlined,
  'swipe' => OperitIcons.swipe_outlined,
  'keyboard' => OperitIcons.keyboard_outlined,
  'code' => OperitIcons.code_rounded,
  'dialog' => OperitIcons.chat_bubble_outline_rounded,
  'back' => OperitIcons.undo_rounded,
  'network' => OperitIcons.lan_outlined,
  'resize' => OperitIcons.aspect_ratio_outlined,
  'select' => OperitIcons.checklist_rounded,
  'tabs' => OperitIcons.view_column_outlined,
  'close' => OperitIcons.close_rounded,
  'settings' => OperitIcons.settings_outlined,
  'thinking' => OperitIcons.psychology_outlined,
  _ => null,
};

IconData? _inferredToolDisplayIcon(String? toolName) {
  final name = (toolName ?? '').toLowerCase();
  if (name.isEmpty) {
    return null;
  }
  for (final rule in _toolNameIconRules) {
    if (name.contains(rule.$1)) {
      return rule.$2;
    }
  }
  return null;
}

const List<(String, IconData)> _toolNameIconRules = [
  ('screenshot', OperitIcons.screenshot_outlined),
  ('snapshot', OperitIcons.description_outlined),
  ('console', OperitIcons.terminal_rounded),
  ('dialog', OperitIcons.chat_bubble_outline_rounded),
  ('hover', OperitIcons.ads_click_outlined),
  ('click', OperitIcons.touch_app_outlined),
  ('drag', OperitIcons.pan_tool_outlined),
  ('type', OperitIcons.keyboard_outlined),
  ('key', OperitIcons.keyboard_outlined),
  ('select', OperitIcons.checklist_rounded),
  ('evaluate', OperitIcons.code_rounded),
  ('code', OperitIcons.code_rounded),
  ('upload', OperitIcons.file_upload_outlined),
  ('resize', OperitIcons.aspect_ratio_outlined),
  ('tabs', OperitIcons.view_column_outlined),
  ('tab', OperitIcons.view_column_outlined),
  ('network', OperitIcons.lan_outlined),
  ('wait', OperitIcons.schedule_rounded),
  ('back', OperitIcons.undo_rounded),
  ('close', OperitIcons.close_rounded),
  ('navigate', OperitIcons.language_rounded),
  ('goto', OperitIcons.language_rounded),
];

String formatToolParameters(String rawParams) {
  final parameters = extractToolParamMap(rawParams);
  return parameters.isEmpty
      ? rawParams
      : parameters.entries
            .map((entry) => '${entry.key}: ${entry.value}')
            .join('\n');
}

/// Reads parameter markup without selecting, suppressing, or interpreting parameter names.
Map<String, String> extractToolParamMap(String params) => {
  for (final match in RegExp(
    r'<param\s+name="([^"]+)">([\s\S]*?)</param>',
  ).allMatches(params))
    unescapeXmlForDisplay(match.group(1)!): unescapeXmlForDisplay(
      match.group(2)!,
    ),
};

/// Retains paths from the execution host exactly as supplied.
String cleanToolPath(String path) => path;

List<FileDiff> fileDiffsForResult(
  String text,
  Map<String, dynamic>? data, {
  ToolDisplayDeclaration? display,
}) {
  if (display?.resultRenderer != ToolResultRenderer.fileDiff) {
    return const [];
  }
  final operation = data?['operation'];
  final diff = data?['diffContent'];
  if (operation is Map &&
      operation['path'] is String &&
      (operation['details'] == null || operation['details'] is String) &&
      diff is String &&
      diff.isNotEmpty) {
    return [
      FileDiff(
        path: operation['path'] as String,
        diffContent: diff,
        details: operation['details'] as String? ?? '',
      ),
    ];
  }
  // Historical results may carry the explicit file-diff protocol instead of typed data.
  return extractFileDiffs(text);
}

/// Validates the directory payload after its renderer was explicitly declared.
bool isDirectoryListingData(Map<String, dynamic>? data) {
  if (data?['path'] is! String) return false;
  final entries = data?['entries'];
  return entries is List &&
      entries.every(
        (entry) =>
            entry is Map &&
            entry['name'] is String &&
            entry['isDirectory'] is bool &&
            entry['size'] is num,
      );
}

class ToolCallRow extends StatefulWidget {
  const ToolCallRow({
    super.key,
    required this.presentation,
    required this.isStreaming,
  });
  final ToolPresentation presentation;
  final bool isStreaming;
  @override
  State<ToolCallRow> createState() => _ToolCallRowState();
}

class _ToolCallRowState extends State<ToolCallRow> {
  bool _expanded = false;
  bool _userToggled = false;
  Timer? _elapsedTicker;

  @override
  void initState() {
    super.initState();
    _expanded = widget.presentation.fileDiffs.isNotEmpty;
    _syncElapsedTicker();
  }

  @override
  void didUpdateWidget(covariant ToolCallRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_userToggled &&
        oldWidget.presentation.fileDiffs.isEmpty &&
        widget.presentation.fileDiffs.isNotEmpty) {
      _expanded = true;
    }
    _syncElapsedTicker();
  }

  @override
  void dispose() {
    _elapsedTicker?.cancel();
    _elapsedTicker = null;
    super.dispose();
  }

  /// 只有「运行中且有起点」的行才需要每秒重绘，其它行一次也不起定时器。
  void _syncElapsedTicker() {
    final needsTicker =
        widget.isStreaming && widget.presentation.startedAt != null;
    if (!needsTicker) {
      _elapsedTicker?.cancel();
      _elapsedTicker = null;
      return;
    }
    _elapsedTicker ??= Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  /// 行尾耗时文案：运行中按已走时间每秒递增，已完成用实测值，测不到留空。
  String? _resolveDurationLabel() {
    final startedAt = widget.presentation.startedAt;
    if (widget.isStreaming) {
      if (startedAt == null) {
        return null;
      }
      final elapsed = DateTime.now().difference(startedAt);
      return '${(elapsed.inMilliseconds / 1000).toStringAsFixed(1)}s';
    }
    final elapsed = widget.presentation.elapsed;
    return elapsed == null ? null : formatToolCallDuration(elapsed);
  }

  @override
  Widget build(BuildContext context) {
    final presentation = widget.presentation;
    final theme = Theme.of(context);
    final palette = OperitPalette.of(context);
    final l10n =
        AppLocalizations.of(context) ??
        lookupAppLocalizations(Localizations.localeOf(context));
    final title =
        presentation.display?.labelFor(
          Localizations.localeOf(context),
          presentation.toolName,
        ) ??
        presentation.toolName;
    final status = widget.isStreaming
        ? l10n.toolRunning
        : presentation.isSuccess == false
        ? l10n.failed
        : l10n.completed;
    final durationLabel = _resolveDurationLabel();
    final target = presentation.target;
    final showOfficialIcon = _shouldRenderOfficialFileIcon(
      target: target,
      toolName: presentation.toolName,
      iconHint: presentation.display?.icon,
    );
    var totalAdditions = 0;
    var totalDeletions = 0;
    for (final diff in presentation.fileDiffs) {
      final stats = unifiedDiffStats(diff.diffContent);
      totalAdditions += stats.additions;
      totalDeletions += stats.deletions;
    }

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: presentation.hasDetails
              ? () => setState(() {
                  _expanded = !_expanded;
                  _userToggled = true;
                })
              : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12.8,
                    height: 1.35,
                    fontWeight: FontWeight.w400,
                    color: presentation.isSuccess == false
                        ? theme.colorScheme.error
                        : palette.ink3,
                  ),
                ),
                if (target.isNotEmpty) ...[
                  const SizedBox(width: 7),
                  if (showOfficialIcon) ...[
                    buildWorkspaceFileIcon(target, size: 14),
                    const SizedBox(width: 6),
                  ],
                  Expanded(
                    child: Text(
                      target,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.8,
                        height: 1.35,
                        color: palette.ink2,
                      ),
                    ),
                  ),
                ] else
                  const Spacer(),
                if (totalAdditions > 0) ...[
                  const SizedBox(width: 6),
                  Text(
                    '+$totalAdditions',
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'OperitTerminalMono',
                      color: palette.ok,
                    ),
                  ),
                ],
                if (totalDeletions > 0) ...[
                  const SizedBox(width: 4),
                  Text(
                    '-$totalDeletions',
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'OperitTerminalMono',
                      color: palette.bad,
                    ),
                  ),
                ],
                const SizedBox(width: 6),
                _ToolRowStatus(
                  isStreaming: widget.isStreaming,
                  isFailure: presentation.isSuccess == false,
                  label: status,
                  durationLabel: durationLabel,
                  accent: palette.ink2,
                  onError: palette.bad,
                ),
                if (presentation.hasDetails) ...[
                  const SizedBox(width: 2),
                  AnimatedRotation(
                    turns: _expanded ? 0.25 : 0,
                    duration: ChatActivityDisclosure.duration,
                    curve: ChatActivityDisclosure.curve,
                    child: Icon(
                      OperitIcons.chevron_right_rounded,
                      size: 14,
                      color: palette.ink3.withValues(alpha: 0.65),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        ChatActivityDisclosure(
          child: _expanded && presentation.hasDetails
              ? Container(
                  key: const ValueKey('tool-details'),
                  margin: const EdgeInsets.only(left: 4, top: 2, bottom: 6),
                  padding: const EdgeInsets.only(left: 11),
                  decoration: BoxDecoration(
                    border: Border(
                      left: BorderSide(
                        color: palette.line.withValues(alpha: 0.85),
                        width: 1.4,
                      ),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (presentation.hasParameters)
                        ToolInlineDetailSurface(
                          title: l10n.toolParametersLabel,
                          text: '',
                          textBuilder: () => presentation.parameterSummary,
                          initiallyCollapsed: true,
                        ),
                      for (final diff in presentation.fileDiffs)
                        FileDiffDisplay(diff: diff, actionTitle: title),
                      if (presentation.hasDirectoryListing)
                        DirectoryListingDisplay(
                          data: presentation.resultData!,
                          showPath:
                              presentation.resultData!['path'] !=
                              presentation.target,
                        ),
                      if (presentation.result.isNotEmpty)
                        ToolInlineDetailSurface(
                          title: l10n.toolResultLabel,
                          text: presentation.result,
                          isSuccess: presentation.isSuccess,
                          initiallyCollapsed:
                              presentation.fileDiffs.isNotEmpty ||
                              presentation.hasDirectoryListing,
                        ),
                      if (presentation.result.isEmpty &&
                          presentation.resultData != null)
                        ToolInlineDetailSurface(
                          title: l10n.toolResultLabel,
                          text: '',
                          textBuilder: () => const JsonEncoder.withIndent(
                            '  ',
                          ).convert(presentation.resultData),
                          initiallyCollapsed:
                              presentation.fileDiffs.isNotEmpty ||
                              presentation.hasDirectoryListing,
                        ),
                    ],
                  ),
                )
              : null,
        ),
      ],
    );
    // Borderless quiet activity log row (v2 design, no nested gray cards).
    return operitDesignBridgeEnabled
        ? OperitDesignSource(
            source: {
              'kind': 'tool-result',
              'tool': presentation.toolName,
              'expanded': _expanded,
            },
            child: content,
          )
        : content;
  }
}

/// Trailing state of one tool row: breathing dot while running, the measured
/// duration when finished, a red mark on failure.
class _ToolRowStatus extends StatefulWidget {
  const _ToolRowStatus({
    required this.isStreaming,
    required this.isFailure,
    required this.label,
    required this.durationLabel,
    required this.accent,
    required this.onError,
  });

  final bool isStreaming;
  final bool isFailure;
  final String label;
  final String? durationLabel;
  final Color accent;
  final Color onError;

  @override
  State<_ToolRowStatus> createState() => _ToolRowStatusState();
}

class _ToolRowStatusState extends State<_ToolRowStatus>
    with SingleTickerProviderStateMixin {
  AnimationController? _breath;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(covariant _ToolRowStatus oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isStreaming != widget.isStreaming) {
      _sync();
    }
  }

  void _sync() {
    if (widget.isStreaming) {
      _breath ??= AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1100),
      )..repeat(reverse: true);
    } else {
      _breath?.dispose();
      _breath = null;
    }
  }

  @override
  void dispose() {
    _breath?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tooltip = widget.durationLabel == null
        ? widget.label
        : '${widget.label} · ${widget.durationLabel}';
    final Widget mark;
    if (widget.isStreaming) {
      final controller = _breath;
      mark = FadeTransition(
        opacity: controller == null
            ? const AlwaysStoppedAnimation<double>(1)
            : Tween<double>(begin: 0.35, end: 1).animate(controller),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: widget.accent,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
            Text(
              '运行中',
              style: TextStyle(fontSize: 11, height: 1.2, color: widget.accent),
            ),
          ],
        ),
      );
    } else if (widget.isFailure) {
      mark = Icon(
        OperitIcons.error_outline_rounded,
        size: 13,
        color: widget.onError,
      );
    } else if (widget.durationLabel != null) {
      // 完成的行尾给实测耗时，比一个恒亮的对勾更有信息量；宽度固定成等宽数字，
      // 让一列行尾读起来是齐的。历史回放没有计时，就留空而不是补一个假的对勾。
      mark = Text(
        widget.durationLabel!,
        style: TextStyle(
          fontSize: 10.5,
          height: 1.1,
          fontFamily: 'OperitTerminalMono',
          fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
          color: widget.accent.withValues(alpha: 0.62),
        ),
      );
    } else {
      mark = const SizedBox.shrink();
    }
    return Tooltip(message: tooltip, child: mark);
  }
}

/// Renders the native directory result schema, including empty directories.
class DirectoryListingDisplay extends StatelessWidget {
  const DirectoryListingDisplay({
    super.key,
    required this.data,
    this.showPath = true,
  });

  final Map<String, dynamic> data;
  final bool showPath;

  /// Uses chat-sized rows instead of Material list tiles and bounds long listings.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = ChatActivityRowStyle.textStyle(context);
    final entries = data['entries'] as List;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 240),
        child: ChainedSingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showPath)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: SelectableText(
                    data['path'] as String,
                    style: style.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              if (entries.isEmpty)
                Text(
                  (AppLocalizations.of(context) ??
                          lookupAppLocalizations(
                            Localizations.localeOf(context),
                          ))
                      .emptyFolder,
                  style: style.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              for (final entry in entries)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        entry['isDirectory'] as bool
                            ? OperitIcons.folder_outlined
                            : OperitIcons.description_outlined,
                        size: ChatActivityRowStyle.iconSize,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: ChatActivityRowStyle.iconGap),
                      Expanded(
                        child: SelectableText(
                          entry['name'] as String,
                          style: style,
                        ),
                      ),
                      if (entry['isDirectory'] == false) ...[
                        const SizedBox(width: 8),
                        Text(
                          '${entry['size']} B',
                          style: style.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact, independently expandable tool payload with complete copyable text.
class ToolInlineDetailSurface extends StatefulWidget {
  const ToolInlineDetailSurface({
    super.key,
    required this.title,
    required this.text,
    this.textBuilder,
    this.isSuccess,
    this.initiallyCollapsed = false,
  });
  final String title;
  final String text;

  /// Resolves formatted payloads only when expanded or explicitly copied.
  final String Function()? textBuilder;
  final bool? isSuccess;
  final bool initiallyCollapsed;

  /// Keeps disclosure state local so streaming updates do not reopen details.
  @override
  State<ToolInlineDetailSurface> createState() =>
      _ToolInlineDetailSurfaceState();
}

class _ToolInlineDetailSurfaceState extends State<ToolInlineDetailSurface> {
  late bool _expanded;
  String? _resolvedText;

  String get _text =>
      _resolvedText ??= widget.textBuilder?.call() ?? widget.text;

  @override
  void didUpdateWidget(covariant ToolInlineDetailSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text ||
        oldWidget.textBuilder != widget.textBuilder) {
      _resolvedText = null;
    }
  }

  /// Applies the initial disclosure choice only when this payload first appears.
  @override
  void initState() {
    super.initState();
    _expanded = !widget.initiallyCollapsed;
  }

  /// Renders a small disclosure header and a bounded, selectable payload body.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = widget.isSuccess == false
        ? theme.colorScheme.error
        : theme.colorScheme.onSurfaceVariant;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: () => setState(() => _expanded = !_expanded),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      AnimatedRotation(
                        turns: _expanded ? 0.25 : 0,
                        duration: ChatActivityDisclosure.duration,
                        curve: ChatActivityDisclosure.curve,
                        child: Icon(
                          OperitIcons.chevron_right_rounded,
                          size: 14,
                          color: color,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          widget.title,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: color,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: MaterialLocalizations.of(context).copyButtonLabel,
              constraints: const BoxConstraints.tightFor(width: 28, height: 28),
              padding: EdgeInsets.zero,
              visualDensity: VisualDensity.compact,
              style: IconButton.styleFrom(
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: Icon(
                OperitIcons.content_copy_outlined,
                size: 14,
                color: color,
              ),
              onPressed: () => Clipboard.setData(ClipboardData(text: _text)),
            ),
          ],
        ),
        ChatActivityDisclosure(
          child: _expanded
              ? Container(
                  key: const ValueKey('tool-payload'),
                  margin: const EdgeInsets.only(top: 2, bottom: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: theme.colorScheme.outlineVariant.withValues(
                        alpha: 0.3,
                      ),
                      width: 0.8,
                    ),
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 240),
                    child: ChainedSingleChildScrollView(
                      child: SelectableText(
                        _text,
                        style: ChatActivityRowStyle.textStyle(context).copyWith(
                          color: widget.isSuccess == false
                              ? theme.colorScheme.error
                              : theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                )
              : null,
        ),
      ],
    );
  }
}

class ToolDisplayData {
  const ToolDisplayData({required this.toolName, required this.params});
  final String toolName;
  final String params;
}

/// Unwraps only the explicit proxy protocol; malformed envelopes remain readable as submitted.
ToolDisplayData normalizeToolDisplayForStrictProxy(
  String toolName,
  String params,
) {
  if (toolName != 'package_proxy' && toolName != 'proxy') {
    return ToolDisplayData(toolName: toolName, params: params);
  }
  final parameters = extractToolParamMap(params);
  final target = parameters['tool_name'];
  final payload = parameters['params'];
  if (target == null || target.trim().isEmpty || payload == null) {
    return ToolDisplayData(toolName: toolName, params: params);
  }
  final decoded = decodeToolMetadata(payload);
  if (decoded == null) {
    return ToolDisplayData(toolName: toolName, params: params);
  }
  return ToolDisplayData(
    toolName: target,
    params: decoded.entries
        .map(
          (entry) =>
              '<param name="${escapeXmlAttribute(entry.key)}">${escapeXmlText(jsonValueToParamText(entry.value))}</param>',
        )
        .join('\n'),
  );
}

String normalizeEscapedTextForDisplay(String input) {
  final unescaped = unescapeXmlForDisplay(input).replaceAll(r'\"', '"');
  final trimmed = unescaped.trim();
  if ((trimmed.startsWith('"{') && trimmed.endsWith('}"')) ||
      (trimmed.startsWith('"[') && trimmed.endsWith(']"'))) {
    return trimmed.substring(1, trimmed.length - 1).replaceAll(r'\"', '"');
  }
  return unescaped;
}

String unescapeXmlForDisplay(String input) {
  var result = input;
  if (result.startsWith('<![CDATA[') && result.endsWith(']]>')) {
    result = result.substring(9, result.length - 3);
  }
  if (result.endsWith(']]>')) {
    result = result.substring(0, result.length - 3);
  }
  if (result.startsWith('<![CDATA[')) {
    result = result.substring(9);
  }
  return result
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&apos;', "'")
      .replaceAll('&amp;', '&');
}

String? parseProxyJsonParamsToXml(String input) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) {
    return '';
  }
  try {
    final parsed = jsonDecode(trimmed);
    if (parsed is Map<String, Object?>) {
      return parsed.entries
          .map(
            (entry) =>
                '<param name="${escapeXmlAttribute(entry.key)}">${escapeXmlText(jsonValueToParamText(entry.value))}</param>',
          )
          .join('\n');
    }
    if (parsed is List<Object?>) {
      return parsed
          .asMap()
          .entries
          .map(
            (entry) =>
                '<param name="${entry.key}">${escapeXmlText(jsonValueToParamText(entry.value))}</param>',
          )
          .join('\n');
    }
  } on FormatException {
    return null;
  }
  return null;
}

String jsonValueToParamText(Object? value) {
  if (value == null) {
    return 'null';
  }
  if (value is String) {
    return value;
  }
  return jsonEncode(value);
}

String escapeXmlAttribute(String input) {
  return input
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');
}

String escapeXmlText(String input) {
  return input
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');
}

String buildParamsHeadPreview(String params, {int maxChars = 120}) {
  final match = RegExp(r'<param.*?>([^<]*)<\/param>').firstMatch(params);
  final matched = match?.group(1)?.trim();
  var cleaned = (matched != null && matched.isNotEmpty ? matched : params)
      .replaceAll('\n', ' ')
      .trim();
  cleaned = unescapeXmlForDisplay(cleaned);
  cleaned = cleaned
      .replaceAll(RegExp(r'<[^>]+>'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return cleaned.length <= maxChars
      ? cleaned
      : '${cleaned.substring(0, maxChars)}...';
}

int calculateToolParamsBytes(String params) {
  if (params.isEmpty) {
    return 0;
  }
  final payloads = extractParamPayloadsForSize(params);
  return payloads.fold<int>(
    0,
    (total, payload) => total + utf8.encode(payload).length,
  );
}

String buildToolParamsSizeLabel(String params) {
  return '${calculateToolParamsBytes(params)} B';
}

List<String> extractParamPayloadsForSize(String params) {
  final tagRegex = RegExp(r'</?param\b[^>]*>');
  final payloads = <String>[];
  var insideParam = false;
  var valueStart = -1;

  for (final match in tagRegex.allMatches(params)) {
    final tagText = match.group(0)!;
    if (tagText.startsWith('</')) {
      if (insideParam) {
        final rawValue = params.substring(valueStart, match.start);
        payloads.add(normalizeEscapedTextForDisplay(rawValue));
        insideParam = false;
        valueStart = -1;
      }
      continue;
    }

    if (!insideParam) {
      insideParam = true;
      valueStart = match.end;
    }
  }

  if (insideParam && valueStart >= 0 && valueStart <= params.length) {
    payloads.add(normalizeEscapedTextForDisplay(params.substring(valueStart)));
  }

  return payloads.isNotEmpty
      ? payloads
      : <String>[normalizeEscapedTextForDisplay(params)];
}

bool _shouldRenderOfficialFileIcon({
  required String target,
  required String toolName,
  String? iconHint,
}) {
  final trimmed = target.trim();
  if (trimmed.isEmpty) return false;
  if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
    return true;
  }
  if (iconHint == 'file' || iconHint == 'edit' || iconHint == 'web' || iconHint == 'navigate') {
    return true;
  }
  final lowerTool = toolName.toLowerCase();
  if (lowerTool.contains('file') ||
      lowerTool.contains('read') ||
      lowerTool.contains('write') ||
      lowerTool.contains('edit') ||
      lowerTool.contains('patch')) {
    return true;
  }
  final normalized = trimmed.replaceAll('\\', '/');
  final lastSegment = normalized.contains('/')
      ? normalized.split('/').last
      : normalized;
  return lastSegment.contains('.') && !lastSegment.contains(' ');
}
