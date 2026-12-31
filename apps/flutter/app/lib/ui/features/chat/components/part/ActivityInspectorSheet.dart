// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:operit2/ui/common/icons/operit_icons.dart';
import 'package:operit_ui/operit_ui.dart' show OperitPalette;

import '../../../../common/components/OperitDialog.dart';

/// Filter categories for the borderless activity inspector bottom sheet.
enum ActivityInspectorFilter { all, thinking, files, commands }

/// Summarizes one grouped activity entry for display in [ActivityInspectorSheet].
class ActivityInspectorItem {
  const ActivityInspectorItem({
    required this.category,
    required this.widget,
  });

  final ActivityInspectorFilter category;
  final Widget widget;
}

/// Opens the v2 borderless "工作过程" BottomSheet with underline category tabs.
Future<void> showActivityInspectorSheet({
  required BuildContext context,
  required String summarySubtitle,
  required int thinkingCount,
  required int fileCount,
  required int commandCount,
  required List<ActivityInspectorItem> items,
}) {
  return showOperitSheet<void>(
    context: context,
    builder: (sheetContext) => _ActivityInspectorSheetBody(
      summarySubtitle: summarySubtitle,
      thinkingCount: thinkingCount,
      fileCount: fileCount,
      commandCount: commandCount,
      items: items,
    ),
  );
}

class _ActivityInspectorSheetBody extends StatefulWidget {
  const _ActivityInspectorSheetBody({
    required this.summarySubtitle,
    required this.thinkingCount,
    required this.fileCount,
    required this.commandCount,
    required this.items,
  });

  final String summarySubtitle;
  final int thinkingCount;
  final int fileCount;
  final int commandCount;
  final List<ActivityInspectorItem> items;

  @override
  State<_ActivityInspectorSheetBody> createState() =>
      _ActivityInspectorSheetBodyState();
}

class _ActivityInspectorSheetBodyState
    extends State<_ActivityInspectorSheetBody> {
  ActivityInspectorFilter _filter = ActivityInspectorFilter.all;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final isEn = Localizations.localeOf(context).languageCode == 'en';
    final filtered = _filter == ActivityInspectorFilter.all
        ? widget.items
        : widget.items
              .where((item) => item.category == _filter)
              .toList(growable: false);

    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 560,
          maxHeight: MediaQuery.sizeOf(context).height * 0.84,
        ),
        child: Material(
          color: palette.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          clipBehavior: Clip.antiAlias,
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const SizedBox(height: 10),
                Center(
                  child: Container(
                    width: 34,
                    height: 3.5,
                    decoration: BoxDecoration(
                      color: palette.line,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 12, 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              isEn ? 'Activity' : '工作过程',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: palette.ink,
                                height: 1.3,
                              ),
                            ),
                            if (widget.summarySubtitle.isNotEmpty) ...<Widget>[
                              const SizedBox(height: 2),
                              Text(
                                widget.summarySubtitle,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: palette.ink3,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: Icon(
                          OperitIcons.close_rounded,
                          size: 18,
                          color: palette.ink3,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                ),
                // Delicate underline category tabs (v2 design)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: palette.line.withValues(alpha: 0.65),
                        width: 0.8,
                      ),
                    ),
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: <Widget>[
                        _UnderlineTab(
                          label: isEn ? 'All' : '全部',
                          active: _filter == ActivityInspectorFilter.all,
                          onTap: () => setState(
                            () => _filter = ActivityInspectorFilter.all,
                          ),
                        ),
                        if (widget.thinkingCount > 0) ...<Widget>[
                          const SizedBox(width: 18),
                          _UnderlineTab(
                            label: isEn
                                ? 'Thinking ${widget.thinkingCount}'
                                : '思考 ${widget.thinkingCount}',
                            active: _filter == ActivityInspectorFilter.thinking,
                            onTap: () => setState(
                              () => _filter = ActivityInspectorFilter.thinking,
                            ),
                          ),
                        ],
                        if (widget.fileCount > 0) ...<Widget>[
                          const SizedBox(width: 18),
                          _UnderlineTab(
                            label: isEn
                                ? 'Files ${widget.fileCount}'
                                : '文件 ${widget.fileCount}',
                            active: _filter == ActivityInspectorFilter.files,
                            onTap: () => setState(
                              () => _filter = ActivityInspectorFilter.files,
                            ),
                          ),
                        ],
                        if (widget.commandCount > 0) ...<Widget>[
                          const SizedBox(width: 18),
                          _UnderlineTab(
                            label: isEn
                                ? 'Tools ${widget.commandCount}'
                                : '命令 ${widget.commandCount}',
                            active: _filter == ActivityInspectorFilter.commands,
                            onTap: () => setState(
                              () => _filter = ActivityInspectorFilter.commands,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                Flexible(
                  child: filtered.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 32),
                          child: Center(
                            child: Text(
                              isEn ? 'No entries in this category' : '当前分类暂无记录',
                              style: TextStyle(
                                fontSize: 13,
                                color: palette.ink3,
                              ),
                            ),
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 4),
                          itemBuilder: (_, index) => filtered[index].widget,
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UnderlineTab extends StatelessWidget {
  const _UnderlineTab({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: active ? palette.ink : Colors.transparent,
              width: 1.8,
            ),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
            color: active ? palette.ink : palette.ink3,
          ),
        ),
      ),
    );
  }
}
