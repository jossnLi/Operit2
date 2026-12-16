// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:operit2/ui/theme/OperitTheme.dart';

/// Shows the redesigned Color Customization bottom sheet (`配色定制`).
Future<void> showAppearanceColorsSheet({
  required BuildContext context,
  int initialTab = 0,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (sheetContext) => _AppearanceColorsSheet(initialTab: initialTab),
  );
}

class _AppearanceColorsSheet extends StatefulWidget {
  const _AppearanceColorsSheet({required this.initialTab});

  final int initialTab;

  @override
  State<_AppearanceColorsSheet> createState() => _AppearanceColorsSheetState();
}

class _AppearanceColorsSheetState extends State<_AppearanceColorsSheet> {
  static const List<int> _presetSwatches = <int>[
    0xFF2563EB, // 品牌蓝
    0xFFD97757, // Claude 暖陶土
    0xFF6366F1, // Gemini 靛紫
    0xFF10A37F, // OpenAI 绿
    0xFFEC4899, // 玫红
    0xFFF59E0B, // 琥珀
    0xFF18181B, // 极客黑
    0xFFFFFFFF, // 纯白
  ];

  late int _tabIndex;
  late bool _useCustomTheme;
  late int _primaryColor;
  late int _secondaryColor;
  late int _userBubbleColor;
  late int _userTextColor;
  late int _aiBubbleColor;
  late int _aiTextColor;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _tabIndex = widget.initialTab;
    final snap = OperitTheme.of(context).themePreferenceSnapshot;
    _useCustomTheme = snap.useCustomColors;
    _primaryColor = snap.customPrimaryColor ?? 0xFF2563EB;
    _secondaryColor = snap.customSecondaryColor ?? 0xFF6366F1;
    _userBubbleColor = snap.bubbleUserBubbleColor ?? 0xFF2563EB;
    _userTextColor = snap.bubbleUserTextColor ?? 0xFFFFFFFF;
    _aiBubbleColor = snap.bubbleAiBubbleColor ?? 0xFFFFFFFF;
    _aiTextColor = snap.bubbleAiTextColor ?? 0xFF111827;
  }

  String _hexOf(int argb) =>
      '#${(argb & 0x00FFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  Future<void> _pickColor(String title, int current, ValueChanged<int> onPick) async {
    final chosen = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final scheme = Theme.of(ctx).colorScheme;
        var temp = current;
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
              ),
              padding: EdgeInsets.fromLTRB(
                16,
                14,
                16,
                16 + MediaQuery.of(ctx).viewPadding.bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    title,
                    style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: <Widget>[
                      for (final hex in _presetSwatches)
                        GestureDetector(
                          onTap: () => setModalState(() => temp = hex),
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: Color(hex),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: temp == hex
                                    ? scheme.primary
                                    : scheme.outlineVariant,
                                width: temp == hex ? 2.5 : 1,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => Navigator.of(ctx).pop(temp),
                    child: const Text('确定颜色'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    if (chosen != null && mounted) {
      setState(() => onPick(chosen));
    }
  }

  Future<void> _restoreDefaults() async {
    if (_saving) {
      return;
    }
    setState(() => _saving = true);
    try {
      final controller = OperitTheme.of(context);
      await controller.resetMessageColorSettings();
      await controller.saveThemeSettings(
        useCustomColors: false,
        customPrimaryColor: null,
        customSecondaryColor: null,
      );
      if (mounted) {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _applyColors() async {
    if (_saving) {
      return;
    }
    setState(() => _saving = true);
    try {
      final controller = OperitTheme.of(context);
      await controller.saveAppearanceFields(<String, Object?>{
        'useCustomColors': _useCustomTheme,
        'customPrimaryColor': _primaryColor,
        'customSecondaryColor': _secondaryColor,
        'bubbleUserBubbleColor': _userBubbleColor,
        'bubbleUserTextColor': _userTextColor,
        'bubbleAiBubbleColor': _aiBubbleColor,
        'bubbleAiTextColor': _aiTextColor,
      });
      if (mounted) {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bottom = MediaQuery.of(context).viewPadding.bottom;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = dark ? scheme.surfaceContainerHigh : const Color(0xFFF8F9FB);

    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(16, 10, 16, 16 + bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: scheme.outlineVariant,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                '配色定制',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.close_rounded,
                    size: 16,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: scheme.outlineVariant.withValues(alpha: 0.7),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Align(
                  alignment: Alignment.centerRight,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: Color(_userBubbleColor),
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(14),
                        topRight: Radius.circular(14),
                        bottomLeft: Radius.circular(14),
                        bottomRight: Radius.circular(4),
                      ),
                    ),
                    child: Text(
                      '自定义气泡配色即时预览',
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(_userTextColor),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: Color(_aiBubbleColor),
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(14),
                        topRight: Radius.circular(14),
                        bottomRight: Radius.circular(14),
                        bottomLeft: Radius.circular(4),
                      ),
                      border: Border.all(color: scheme.outlineVariant),
                    ),
                    child: Text(
                      '调整主色与气泡文字色时，效果会实时同步到对话中。',
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(_aiTextColor),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            height: 36,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: _SheetTab(
                    label: '主题强调色',
                    selected: _tabIndex == 0,
                    onTap: () => setState(() => _tabIndex = 0),
                  ),
                ),
                Expanded(
                  child: _SheetTab(
                    label: '消息气泡配色',
                    selected: _tabIndex == 1,
                    onTap: () => setState(() => _tabIndex = 1),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: scheme.outlineVariant.withValues(alpha: 0.7),
              ),
            ),
            child: _tabIndex == 0
                ? Column(
                    children: <Widget>[
                      _ColorRow(
                        label: '启用自定义主题色',
                        trailing: Switch.adaptive(
                          value: _useCustomTheme,
                          onChanged: (v) =>
                              setState(() => _useCustomTheme = v),
                        ),
                      ),
                      Divider(
                        height: 1,
                        indent: 14,
                        endIndent: 14,
                        color: scheme.outlineVariant.withValues(alpha: 0.5),
                      ),
                      _ColorRow(
                        label: '主强调色',
                        trailing: _ColorPill(
                          color: Color(_primaryColor),
                          hex: _hexOf(_primaryColor),
                          onTap: () => _pickColor(
                            '选择主强调色',
                            _primaryColor,
                            (c) {
                              _useCustomTheme = true;
                              _primaryColor = c;
                            },
                          ),
                        ),
                      ),
                      Divider(
                        height: 1,
                        indent: 14,
                        endIndent: 14,
                        color: scheme.outlineVariant.withValues(alpha: 0.5),
                      ),
                      _ColorRow(
                        label: '次强调色',
                        trailing: _ColorPill(
                          color: Color(_secondaryColor),
                          hex: _hexOf(_secondaryColor),
                          onTap: () => _pickColor(
                            '选择次强调色',
                            _secondaryColor,
                            (c) {
                              _useCustomTheme = true;
                              _secondaryColor = c;
                            },
                          ),
                        ),
                      ),
                    ],
                  )
                : Column(
                    children: <Widget>[
                      _ColorRow(
                        label: '用户气泡背景',
                        trailing: _ColorPill(
                          color: Color(_userBubbleColor),
                          hex: _hexOf(_userBubbleColor),
                          onTap: () => _pickColor(
                            '选择用户气泡背景',
                            _userBubbleColor,
                            (c) => _userBubbleColor = c,
                          ),
                        ),
                      ),
                      Divider(
                        height: 1,
                        indent: 14,
                        endIndent: 14,
                        color: scheme.outlineVariant.withValues(alpha: 0.5),
                      ),
                      _ColorRow(
                        label: '用户文字颜色',
                        trailing: _ColorPill(
                          color: Color(_userTextColor),
                          hex: _hexOf(_userTextColor),
                          onTap: () => _pickColor(
                            '选择用户文字颜色',
                            _userTextColor,
                            (c) => _userTextColor = c,
                          ),
                        ),
                      ),
                      Divider(
                        height: 1,
                        indent: 14,
                        endIndent: 14,
                        color: scheme.outlineVariant.withValues(alpha: 0.5),
                      ),
                      _ColorRow(
                        label: 'AI 气泡背景',
                        trailing: _ColorPill(
                          color: Color(_aiBubbleColor),
                          hex: _hexOf(_aiBubbleColor),
                          onTap: () => _pickColor(
                            '选择 AI 气泡背景',
                            _aiBubbleColor,
                            (c) => _aiBubbleColor = c,
                          ),
                        ),
                      ),
                      Divider(
                        height: 1,
                        indent: 14,
                        endIndent: 14,
                        color: scheme.outlineVariant.withValues(alpha: 0.5),
                      ),
                      _ColorRow(
                        label: 'AI 文字颜色',
                        trailing: _ColorPill(
                          color: Color(_aiTextColor),
                          hex: _hexOf(_aiTextColor),
                          onTap: () => _pickColor(
                            '选择 AI 文字颜色',
                            _aiTextColor,
                            (c) => _aiTextColor = c,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                flex: 10,
                child: SizedBox(
                  height: 44,
                  child: TextButton(
                    onPressed: _saving ? null : _restoreDefaults,
                    style: TextButton.styleFrom(
                      backgroundColor: scheme.surfaceContainerHighest,
                      foregroundColor: scheme.onSurface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      '恢复默认',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 16,
                child: SizedBox(
                  height: 44,
                  child: FilledButton(
                    onPressed: _saving ? null : _applyColors,
                    style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      '应用配色',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SheetTab extends StatelessWidget {
  const _SheetTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? (dark ? scheme.surfaceContainerHigh : Colors.white)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          boxShadow: selected && !dark
              ? <BoxShadow>[
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 2,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _ColorRow extends StatelessWidget {
  const _ColorRow({required this.label, required this.trailing});

  final String label;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w500,
            ),
          ),
          trailing,
        ],
      ),
    );
  }
}

class _ColorPill extends StatelessWidget {
  const _ColorPill({
    required this.color,
    required this.hex,
    required this.onTap,
  });

  final Color color;
  final String hex;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 4, 10, 4),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.7),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              hex,
              style: TextStyle(
                fontSize: 12,
                fontFamily: 'monospace',
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
