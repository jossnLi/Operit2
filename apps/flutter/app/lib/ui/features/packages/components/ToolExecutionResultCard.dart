// ignore_for_file: file_names

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:operit_ui/operit_ui.dart';

import '../../../../core/proxy/generated/CoreProxyModels.g.dart' as core_proxy;

/// Result surface shared by the MCP and package tool run dialogs.
///
/// Success stays on hairline ink; only failure earns colour, and then only on
/// the border, glyph and title so long stack traces remain readable.
class ToolExecutionResultCard extends StatelessWidget {
  const ToolExecutionResultCard({super.key, required this.result});

  final core_proxy.CoreOperitToolsConversationMarkupManagerToolResult result;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final ok = result.success;
    final accent = ok ? palette.ink2 : palette.bad;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: ok ? palette.line : palette.bad.withValues(alpha: 0.35),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                ok ? OperitIcons.check_rounded : OperitIcons.close_rounded,
                size: 14,
                color: accent,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  ok ? '执行完成' : '执行失败',
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SelectableText(
            toolResultText(result),
            style: TextStyle(
              fontFamily: 'monospace',
              fontFamilyFallback: const <String>['Menlo', 'Consolas'],
              fontSize: 11.5,
              height: 1.7,
              color: ok ? palette.ink2 : palette.ink3,
            ),
          ),
        ],
      ),
    );
  }
}

String toolResultText(
  core_proxy.CoreOperitToolsConversationMarkupManagerToolResult result,
) {
  if (!result.success) {
    return result.error ?? '';
  }
  final value = result.result.value;
  if (value is core_proxy.StringResultData) {
    return value.value;
  }
  return const JsonEncoder.withIndent('  ').convert(result.result.toJson());
}
