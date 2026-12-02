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

    return Semantics(
      container: true,
      label: '工具权限请求：${assessment.actionLabel}，${assessment.riskLabel}，需要你确认',
      child: Container(
        margin: const EdgeInsets.fromLTRB(0, 6, 0, 10),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: const BorderRadius.all(Radius.circular(20)),
          border: Border.all(color: palette.line.withValues(alpha: 0.9)),
          boxShadow: palette.isDark
              ? palette.cardShadow
              : <BoxShadow>[
                  BoxShadow(
                    color: palette.shadow.withValues(alpha: 0.5),
                    blurRadius: 32,
                    offset: const Offset(0, 12),
                  ),
                ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 15, 16, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // Layer one: the small授权 tag and the action family.
              Row(
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: palette.surfaceAlt,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      '需要授权',
                      style: TextStyle(
                        fontSize: 10,
                        height: 1.1,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.2,
                        color: palette.accentInk,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    assessment.actionLabel,
                    style: TextStyle(
                      fontSize: 10.5,
                      height: 1.1,
                      color: palette.ink3,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Layer two: the question, the target and the change itself.
              Text(
                _headline(assessment.kind),
                style: TextStyle(
                  fontSize: 15.5,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                  color: palette.ink,
                ),
              ),
              if (target != null) ...<Widget>[
                const SizedBox(height: 7),
                Text(
                  assessment.objects.length > 1
                      ? '$target  等 ${assessment.objects.length} 项'
                      : target,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.6,
                    height: 1.3,
                    fontFamily: 'OperitTerminalMono',
                    color: palette.ink3,
                  ),
                ),
              ],
              if (diff.isNotEmpty) ...<Widget>[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(11, 10, 11, 10),
                  decoration: BoxDecoration(
                    color: Color.alphaBlend(
                      palette.surface.withValues(alpha: 0.6),
                      palette.surfaceAlt,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      for (final line in diff)
                        Text(
                          '${line.added ? '+' : '−'} ${line.text}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.8,
                            height: 1.65,
                            fontFamily: 'OperitTerminalMono',
                            color: line.added ? palette.ok : palette.bad,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 9),
              // Layer three: the cost of saying yes.
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      assessment.consequence,
                      style: TextStyle(
                        fontSize: 10.8,
                        height: 1.5,
                        color: palette.ink3,
                      ),
                    ),
                  ),
                  if (parameters.isNotEmpty) ...<Widget>[
                    const SizedBox(width: 8),
                    _QuietTextAction(
                      label: _parametersExpanded ? '收起' : '参数',
                      onPressed: () {
                        setState(() {
                          _parametersExpanded = !_parametersExpanded;
                        });
                      },
                    ),
                  ],
                ],
              ),
              if (_parametersExpanded && parameters.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                _ChatToolPermissionParameters(parameters: parameters),
              ],
              const SizedBox(height: 14),
              // Layer four: one primary decision, everything else quiet.
              _PrimaryDecisionButton(
                label: '允许并继续',
                busy: _submitting,
                palette: palette,
                onPressed: _submitting
                    ? null
                    : () => _respond(ChatToolPermissionResult.allow),
              ),
              const SizedBox(height: 2),
              _SecondaryDecisions(
                palette: palette,
                busy: _submitting,
                sessionAllowed: assessment.sessionAllowed,
                onSession: () =>
                    _respond(ChatToolPermissionResult.allowSession),
                onDeny: () => _respond(ChatToolPermissionResult.deny),
                denyColor: assessment.risk == ToolPermissionRisk.high
                    ? palette.bad
                    : palette.ink3,
              ),
              if (assessment.risk == ToolPermissionRisk.high)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '高风险不提供「本次会话始终允许」，如需放行请逐次确认。',
                    style: TextStyle(
                      fontSize: 10.8,
                      height: 1.45,
                      color: palette.ink3,
                    ),
                  ),
                ),
              if (widget.pendingCount > 1)
                Padding(
                  padding: const EdgeInsets.only(top: 2, bottom: 4),
                  child: Text(
                    '另有 ${widget.pendingCount - 1} 个请求排队，处理完这条会自动出现。',
                    style: TextStyle(fontSize: 10.8, color: palette.ink3),
                  ),
                ),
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
      height: 44,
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
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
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

/// "本会话都允许 · 拒绝" — one quiet line, never a second button row.
class _SecondaryDecisions extends StatelessWidget {
  const _SecondaryDecisions({
    required this.palette,
    required this.busy,
    required this.sessionAllowed,
    required this.onSession,
    required this.onDeny,
    required this.denyColor,
  });

  final OperitPalette palette;
  final bool busy;
  final bool sessionAllowed;
  final VoidCallback onSession;
  final VoidCallback onDeny;
  final Color denyColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 34,
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (sessionAllowed) ...<Widget>[
              _QuietTextAction(
                label: '本会话都允许',
                color: palette.ink3,
                onPressed: busy ? null : onSession,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  '·',
                  style: TextStyle(fontSize: 11, color: palette.ink3),
                ),
              ),
            ],
            _QuietTextAction(
              label: '拒绝',
              color: denyColor,
              onPressed: busy ? null : onDeny,
            ),
          ],
        ),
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
  const _ChatToolPermissionParameters({required this.parameters});

  final List<core_proxy.RuntimeHostInteractionToolPermissionToolParameter>
  parameters;

  /// Builds a compact, scrollable summary of requested tool arguments.
  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxHeight: 120),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
      decoration: BoxDecoration(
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
