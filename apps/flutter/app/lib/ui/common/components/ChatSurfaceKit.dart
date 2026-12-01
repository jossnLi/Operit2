// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:operit_ui/operit_ui.dart' show OperitPalette;

/// 对话模块统一动作语言。
///
/// 规则：一屏只留一个填色胶囊（[ChatPrimaryPill]），其余动作一律降级为
/// [ChatActionText]；分隔只用一条 [ChatHairline]；分组标题用
/// [ChatSectionLabel]。颜色全部来自 [OperitPalette]，不写死黑白。
class ChatActionText extends StatelessWidget {
  const ChatActionText({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.color,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color? color;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final enabled = onPressed != null && !busy;
    final fg = enabled
        ? (color ?? palette.ink2)
        : palette.ink3.withValues(alpha: 0.36);
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (busy) ...<Widget>[
          SizedBox(
            width: 11,
            height: 11,
            child: CircularProgressIndicator(strokeWidth: 1.5, color: fg),
          ),
          const SizedBox(width: 6),
        ] else if (icon != null) ...<Widget>[
          Icon(icon, size: 12, color: fg),
          const SizedBox(width: 4),
        ],
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            height: 1.2,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.1,
            color: fg,
          ),
        ),
      ],
    );
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onPressed : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: content,
        ),
      ),
    );
  }
}

/// 36 高填色胶囊：整屏唯一的强动作。
class ChatPrimaryPill extends StatelessWidget {
  const ChatPrimaryPill({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final enabled = onPressed != null && !busy;
    final bg = enabled
        ? palette.ink
        : palette.ink.withValues(alpha: palette.isDark ? 0.2 : 0.12);
    final fg = enabled ? palette.page : palette.page.withValues(alpha: 0.62);
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onPressed : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 15),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (busy) ...<Widget>[
                SizedBox(
                  width: 11,
                  height: 11,
                  child: CircularProgressIndicator(strokeWidth: 1.5, color: fg),
                ),
                const SizedBox(width: 6),
              ] else if (icon != null) ...<Widget>[
                Icon(icon, size: 13, color: fg),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.1,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.1,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 面板内的小分组标题（10px、字距）。
class ChatSectionLabel extends StatelessWidget {
  const ChatSectionLabel(this.text, {super.key, this.padding});

  final String text;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Padding(
      padding: padding ?? const EdgeInsets.fromLTRB(12, 10, 12, 4),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          height: 1.2,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.0,
          color: palette.ink3,
        ),
      ),
    );
  }
}

/// 一条发丝线。
class ChatHairline extends StatelessWidget {
  const ChatHairline({super.key, this.indent = 0});

  final double indent;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Padding(
      padding: EdgeInsetsDirectional.only(start: indent),
      child: Container(height: 1, color: palette.lineSoft),
    );
  }
}
