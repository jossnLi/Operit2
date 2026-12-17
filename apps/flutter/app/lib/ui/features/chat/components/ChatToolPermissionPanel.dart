// ignore_for_file: file_names

import 'package:flutter/material.dart';

import '../../../../core/proxy/generated/CoreProxyModels.g.dart' as core_proxy;
import '../../../../l10n/generated/app_localizations.dart';
import '../viewmodel/ChatViewModel.dart';

import 'package:operit_ui/operit_ui.dart' show OperitPalette;
import 'tool_permission_risk.dart';

/// Inline approval surface for one pending tool call.
///
/// One card answers three questions in reading order: who is asking, on what,
/// and what happens if you allow it. The decision lives at the bottom as one
/// full-width primary action and a quiet secondary line, so the card never
/// turns into a row of competing buttons. Options shrink as risk grows — a
/// high-risk call never offers a session-wide approval.
class ChatToolPermissionPanel extends StatefulWidget {
  /// Creates the inline permission state surface for one chat.
  const ChatToolPermissionPanel({
    super.key,
    required this.request,
    required this.onRespond,
    this.pendingCount = 1,
  });

  final core_proxy.RuntimeHostInteractionToolPermissionRequest request;
  final Future<void> Function(
    String chatId,
    String requestId,
    ChatToolPermissionResult result,
  )
  onRespond;

  /// Requests queued behind the visible one; only the head is rendered.
  final int pendingCount;

  @override
  State<ChatToolPermissionPanel> createState() =>
      _ChatToolPermissionPanelState();
}

class _ChatToolPermissionPanelState extends State<ChatToolPermissionPanel> {
  bool _submitting = false;
  bool _parametersExpanded = false;

  @override
  void didUpdateWidget(covariant ChatToolPermissionPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.request.requestId != widget.request.requestId ||
        oldWidget.request.chatId != widget.request.chatId) {
      _submitting = false;
      _parametersExpanded = false;
    }
  }

  /// Sends one decision for the request displayed by this chat.
  Future<void> _respond(ChatToolPermissionResult result) async {
    if (_submitting) {
      return;
    }
    setState(() {
      _submitting = true;
    });
    final request = widget.request;
    try {
      await widget.onRespond(request.chatId, request.requestId, result);
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'chat tool permission panel',
          context: ErrorDescription('responding to chat tool permission'),
        ),
      );
      if (mounted &&
          widget.request.requestId == request.requestId &&
          widget.request.chatId == request.chatId) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${AppLocalizations.of(context)!.failed}: $error'),
          ),
        );
        setState(() {
          _submitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final assessment = assessToolPermission(widget.request);

    final parameters = widget.request.tool.parameters
        .where(
          (parameter) =>
              parameter.name != '__operit_package_caller_name' &&
              parameter.name != '__operit_package_chat_id' &&
              parameter.name != '__operit_package_caller_card_id',
        )
        .toList(growable: false);
    final diff = _diffLines(parameters);
    final target = assessment.objects.isEmpty
        ? null
        : assessment.objects.first.value.trim();

    final hasTargetBlock =
        target != null || diff.isNotEmpty || parameters.isNotEmpty;
    final riskDotColor = switch (assessment.risk) {
      ToolPermissionRisk.high => palette.bad,
      ToolPermissionRisk.medium => palette.warn,
      ToolPermissionRisk.low => palette.accent,
    };

    return Semantics(
      container: true,
      label: '工具权限请求：${assessment.actionLabel}，${assessment.riskLabel}，需要你确认',
      child: Container(
        margin: const EdgeInsets.fromLTRB(0, 6, 0, 10),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: const BorderRadius.all(Radius.circular(18)),
          border: Border.all(color: palette.line.withValues(alpha: 0.9)),
          boxShadow: palette.isDark
              ? palette.cardShadow
              : <BoxShadow>[
                  BoxShadow(
                    color: palette.shadow.withValues(alpha: 0.45),
                    blurRadius: 28,
                    offset: const Offset(0, 10),
                  ),
                ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(15, 14, 15, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // Layer one: 6px risk dot + action category + queue/high-risk label.
              Row(
                children: <Widget>[
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: riskDotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    assessment.actionLabel,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.1,
                      fontWeight: FontWeight.w600,
                      color: palette.ink2,
                    ),
                  ),
                  const Spacer(),
                  if (assessment.risk == ToolPermissionRisk.high)
                    Text(
                      '高风险 · 需逐次确认',
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.1,
                        fontWeight: FontWeight.w600,
                        color: palette.bad,
                      ),
                    )
                  else if (widget.pendingCount > 1)
                    Text(
                      '1 / ${widget.pendingCount}',
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.1,
                        color: palette.ink3,
                        fontFeatures: const <FontFeature>[
                          FontFeature.tabularFigures(),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 9),
              // Layer two: clear question.
              Text(
                _headline(assessment.kind),
                style: TextStyle(
                  fontSize: 15,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                  color: palette.ink,
                ),
              ),
              if (hasTargetBlock) ...<Widget>[
                const SizedBox(height: 9),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(11, 9, 11, 9),
                  decoration: BoxDecoration(
                    color: palette.surfaceAlt,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              target != null
                                  ? (assessment.objects.length > 1
                                        ? '$target  等 ${assessment.objects.length} 项'
                                        : target)
                                  : widget.request.tool.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                height: 1.3,
                                fontFamily: 'OperitTerminalMono',
                                color: assessment.risk == ToolPermissionRisk.high
                                    ? palette.ink
                                    : palette.ink2,
                              ),
                            ),
                          ),
                          if (parameters.isNotEmpty) ...<Widget>[
                            const SizedBox(width: 8),
                            _QuietTextAction(
                              label: _parametersExpanded ? '收起' : '参数',
                              color: palette.accentInk,
                              onPressed: () {
                                setState(() {
                                  _parametersExpanded = !_parametersExpanded;
                                });
                              },
                            ),
                          ],
                        ],
                      ),
                      if (diff.isNotEmpty) ...<Widget>[
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Container(height: 1, color: palette.lineSoft),
                        ),
                        for (final line in diff)
                          Text(
                            '${line.added ? '+' : '−'} ${line.text}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              height: 1.55,
                              fontFamily: 'OperitTerminalMono',
                              color: line.added ? palette.ok : palette.bad,
                            ),
                          ),
                      ],
                      if (_parametersExpanded && parameters.isNotEmpty) ...<Widget>[
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Container(height: 1, color: palette.lineSoft),
                        ),
                        _ChatToolPermissionParameters(
                          parameters: parameters,
                          embedded: true,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 9),
              // Layer three: consequence caption.
              Text(
                assessment.consequence,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.45,
                  color: palette.ink3,
                ),
              ),
              const SizedBox(height: 11),
              // Layer four: balanced deny / allow decision row.
              Row(
                children: <Widget>[
                  Expanded(
                    flex: 10,
                    child: SizedBox(
                      height: 38,
                      child: OutlinedButton(
                        onPressed: _submitting
                            ? null
                            : () => _respond(ChatToolPermissionResult.deny),
                        style: OutlinedButton.styleFrom(
                          foregroundColor:
                              assessment.risk == ToolPermissionRisk.high
                              ? palette.bad
                              : palette.ink2,
                          side: BorderSide(color: palette.line),
                          padding: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          textStyle: TextStyle(
                            fontSize: 13,
                            fontWeight:
                                assessment.risk == ToolPermissionRisk.high
                                ? FontWeight.w600
                                : FontWeight.w500,
                          ),
                        ),
                        child: const Text('拒绝'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 14,
                    child: _PrimaryDecisionButton(
                      label: '允许',
                      busy: _submitting,
                      palette: palette,
                      onPressed: _submitting
                          ? null
                          : () => _respond(ChatToolPermissionResult.allow),
                    ),
                  ),
                ],
              ),
              if (assessment.sessionAllowed) ...<Widget>[
                const SizedBox(height: 4),
                Center(
                  child: _QuietTextAction(
                    label: '本会话都允许',
                    color: palette.ink3,
                    onPressed: _submitting
                        ? null
                        : () => _respond(ChatToolPermissionResult.allowSession),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The card asks a question instead of naming a permission mode.
String _headline(ToolActionKind kind) {
  return switch (kind) {
    ToolActionKind.read => '允许 Operit 读取这个文件吗？',
    ToolActionKind.write => '允许 Operit 修改这个文件吗？',
    ToolActionKind.command => '允许 Operit 执行这条命令吗？',
    ToolActionKind.network => '允许 Operit 访问这个地址吗？',
    ToolActionKind.other => '允许 Operit 调用这个工具吗？',
  };
}

class _DiffLine {
  const _DiffLine({required this.text, required this.added});
  final String text;
  final bool added;
}

/// Pulls a short before/after snippet out of the requested parameters, so the
/// card shows the real change instead of a restatement of the tool name.
List<_DiffLine> _diffLines(
  List<core_proxy.RuntimeHostInteractionToolPermissionToolParameter> parameters,
) {
  String? pick(List<String> keys) {
    for (final parameter in parameters) {
      final name = parameter.name.toLowerCase();
      if (keys.any(name.contains)) {
        final value = parameter.value.trim();
        if (value.isNotEmpty) {
          return value;
        }
      }
    }
    return null;
  }

  List<String> head(String value, {required int max}) {
    return value
        .split('\n')
        .map((line) => line.trimRight())
        .where((line) => line.trim().isNotEmpty)
        .take(max)
        .toList(growable: false);
  }

  final removed = pick(<String>['old_string', 'old_str', 'old_text']);
  final added = pick(<String>[
    'new_string',
    'new_str',
    'new_text',
    'content',
    'text',
  ]);
  final lines = <_DiffLine>[];
  if (removed != null) {
    for (final line in head(removed, max: 3)) {
      lines.add(_DiffLine(text: line, added: false));
    }
  }
  if (added != null) {
    for (final line in head(added, max: 3)) {
      lines.add(_DiffLine(text: line, added: true));
    }
  }
  return lines;
}

/// Full-width decision: the only saturated element on the card.
class _PrimaryDecisionButton extends StatelessWidget {
  const _PrimaryDecisionButton({
    required this.label,
    required this.busy,
    required this.palette,
    required this.onPressed,
  });

  final String label;
  final bool busy;
  final OperitPalette palette;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 38,
      width: double.infinity,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: palette.ink,
          foregroundColor: palette.surface,
          disabledBackgroundColor: palette.ink.withValues(alpha: 0.45),
          disabledForegroundColor: palette.surface.withValues(alpha: 0.9),
          elevation: 0,
          padding: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.1,
          ),
        ),
        child: busy
            ? SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(palette.surface),
                ),
              )
            : Text(label),
      ),
    );
  }
}

class _QuietTextAction extends StatelessWidget {
  const _QuietTextAction({
    required this.label,
    required this.onPressed,
    this.color,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            height: 1.1,
            fontWeight: FontWeight.w500,
            color: color ?? OperitPalette.of(context).ink3,
          ),
        ),
      ),
    );
  }
}

class _ChatToolPermissionParameters extends StatelessWidget {
  const _ChatToolPermissionParameters({
    required this.parameters,
    this.embedded = false,
  });

  final List<core_proxy.RuntimeHostInteractionToolPermissionToolParameter>
  parameters;
  final bool embedded;

  /// Builds a compact, scrollable summary of requested tool arguments.
  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxHeight: 120),
      padding: embedded
          ? EdgeInsets.zero
          : const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
      decoration: embedded
          ? null
          : BoxDecoration(
              color: palette.surfaceAlt,
              borderRadius: BorderRadius.circular(10),
            ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            for (final parameter in parameters)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Flexible(
                      flex: 2,
                      child: Text(
                        parameter.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.6,
                          height: 1.3,
                          fontWeight: FontWeight.w600,
                          color: palette.ink3,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 3,
                      child: SelectableText(
                        parameter.value,
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.35,
                          color: palette.ink2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
