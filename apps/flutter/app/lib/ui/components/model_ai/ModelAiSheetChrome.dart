// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:operit2/ui/common/icons/operit_icons.dart';
import 'package:operit2/ui/theme/OperitInputDecoration.dart';

import 'ModelAiSurfaces.dart';

/// Unified bottom-sheet shell matching the chat model picker (`AgentModelSelectorPopup`).
class ModelAiSheetShell extends StatelessWidget {
  const ModelAiSheetShell({
    super.key,
    required this.title,
    required this.child,
    this.leading,
    this.searchController,
    this.searchHint = '搜索',
    this.maxHeightFactor = 0.78,
    this.footer,
  });

  final String title;
  final Widget? leading;
  final TextEditingController? searchController;
  final String searchHint;
  final double maxHeightFactor;
  final Widget child;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final sheetBg = dark ? palette.background : const Color(0xFFFFFFFF);
    final maxHeight = MediaQuery.sizeOf(context).height * maxHeightFactor;
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: viewInsetsBottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: maxHeight),
        decoration: BoxDecoration(
          color: sheetBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? 0.35 : 0.12),
              blurRadius: 28,
              offset: const Offset(0, -6),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(top: 10, bottom: 2),
                child: Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: palette.border,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 10, 0),
                child: SizedBox(
                  height: 46,
                  child: Row(
                    children: <Widget>[
                      if (leading != null) ...<Widget>[
                        leading!,
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.1,
                            color: palette.text,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 34,
                        height: 34,
                        child: IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          padding: EdgeInsets.zero,
                          splashRadius: 16,
                          tooltip: MaterialLocalizations.of(
                            context,
                          ).closeButtonTooltip,
                          icon: Icon(
                            OperitIcons.close_rounded,
                            size: 18,
                            color: palette.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (searchController != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: _ModelAiSheetSearchBox(
                    controller: searchController!,
                    hintText: searchHint,
                  ),
                ),
              Flexible(child: child),
              if (footer != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                  child: footer!,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModelAiSheetSearchBox extends StatelessWidget {
  const _ModelAiSheetSearchBox({
    required this.controller,
    required this.hintText,
  });

  final TextEditingController controller;
  final String hintText;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: 36,
      decoration: BoxDecoration(
        color: dark ? palette.group : const Color(0xFFF2F4F7),
        borderRadius: BorderRadius.circular(10),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 11),
      child: Row(
        children: <Widget>[
          Icon(
            OperitIcons.search_rounded,
            size: 16,
            color: palette.textTertiary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: controller,
              cursorColor: palette.text,
              style: TextStyle(
                fontSize: 13.5,
                color: palette.text,
                height: 1.2,
              ),
              decoration: operitBorderlessInput(
                InputDecoration(
                  isDense: true,
                  filled: false,
                  contentPadding: EdgeInsets.zero,
                  hintText: hintText,
                  hintStyle: TextStyle(
                    fontSize: 13.5,
                    color: palette.textTertiary,
                  ),
                ),
              ),
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) => value.text.isEmpty
                ? const SizedBox.shrink()
                : GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: controller.clear,
                    child: Icon(
                      OperitIcons.cancel_outlined,
                      size: 15,
                      color: palette.textTertiary,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// 19px circular radio/check indicator matching OpenMinis & chat model picker.
class ModelAiRadioCircle extends StatelessWidget {
  const ModelAiRadioCircle({super.key, required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final activeColor = dark ? palette.accent : const Color(0xFF34507B);
    return Container(
      width: 19,
      height: 19,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? activeColor : Colors.transparent,
        border: Border.all(
          color: selected ? activeColor : palette.border,
          width: 1.5,
        ),
      ),
      child: selected
          ? const Icon(
              OperitIcons.check_rounded,
              size: 12,
              color: Colors.white,
            )
          : null,
    );
  }
}
