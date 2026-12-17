// ignore_for_file: file_names

part of 'TtsSettingsPanel.dart';

/// Color tokens matching the clean white + slate-navy provider editor language.
class _SpeechEditorPalette {
  const _SpeechEditorPalette({
    required this.pageBg,
    required this.cardBg,
    required this.cardBorder,
    required this.inputBg,
    required this.inputBorder,
    required this.segmentTrack,
    required this.segmentActive,
    required this.accent,
    required this.accentBg,
    required this.accentText,
    required this.text,
    required this.textSecondary,
    required this.textMuted,
    required this.ghostBtnBg,
    required this.ghostBtnText,
    required this.divider,
    required this.danger,
  });

  factory _SpeechEditorPalette.of(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (dark) {
      return const _SpeechEditorPalette(
        pageBg: Color(0xFF0F1115),
        cardBg: Color(0xFF171A21),
        cardBorder: Color(0xFF262B36),
        inputBg: Color(0xFF101319),
        inputBorder: Color(0xFF2D3340),
        segmentTrack: Color(0xFF1E222B),
        segmentActive: Color(0xFF2B313E),
        accent: Color(0xFF6B8FD4),
        accentBg: Color(0xFF1D283A),
        accentText: Color(0xFFB5CCF5),
        text: Color(0xFFF3F4F6),
        textSecondary: Color(0xFF9CA3AF),
        textMuted: Color(0xFF6B7280),
        ghostBtnBg: Color(0xFF232833),
        ghostBtnText: Color(0xFFE5E7EB),
        divider: Color(0xFF262B36),
        danger: Color(0xFFEF4444),
      );
    }
    return const _SpeechEditorPalette(
      pageBg: Color(0xFFFFFFFF),
      cardBg: Color(0xFFF9FAFB),
      cardBorder: Color(0xFFECEEF2),
      inputBg: Color(0xFFFFFFFF),
      inputBorder: Color(0xFFE2E5EA),
      segmentTrack: Color(0xFFEAECEF),
      segmentActive: Color(0xFFFFFFFF),
      accent: Color(0xFF34507B),
      accentBg: Color(0xFFF5F7FA),
      accentText: Color(0xFF243B61),
      text: Color(0xFF111827),
      textSecondary: Color(0xFF4B5563),
      textMuted: Color(0xFF9CA3AF),
      ghostBtnBg: Color(0xFFEAECEF),
      ghostBtnText: Color(0xFF1F2937),
      divider: Color(0xFFECEEF2),
      danger: Color(0xFFDC2626),
    );
  }

  final Color pageBg;
  final Color cardBg;
  final Color cardBorder;
  final Color inputBg;
  final Color inputBorder;
  final Color segmentTrack;
  final Color segmentActive;
  final Color accent;
  final Color accentBg;
  final Color accentText;
  final Color text;
  final Color textSecondary;
  final Color textMuted;
  final Color ghostBtnBg;
  final Color ghostBtnText;
  final Color divider;
  final Color danger;
}

class _SpeechSectionHeader extends StatelessWidget {
  const _SpeechSectionHeader({
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final palette = _SpeechEditorPalette.of(context);
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: palette.textSecondary,
            ),
          ),
        ),
        if (actionLabel != null && onAction != null)
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onAction,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    actionLabel!,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: palette.accent,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    OperitIcons.chevron_right_rounded,
                    size: 16,
                    color: palette.accent,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _SpeechPlatformItem {
  const _SpeechPlatformItem({
    required this.id,
    required this.label,
    this.fallbackIcon,
  });

  final String id;
  final String label;
  final IconData? fallbackIcon;
}

class _SpeechPlatformGrid extends StatelessWidget {
  const _SpeechPlatformGrid({
    required this.items,
    required this.selectedId,
    required this.onSelected,
  });

  final List<_SpeechPlatformItem> items;
  final String selectedId;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = _SpeechEditorPalette.of(context);
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i += 3) {
      final chunk = items.skip(i).take(3).toList(growable: false);
      if (i > 0) rows.add(const SizedBox(height: 9));
      rows.add(
        Row(
          children: <Widget>[
            for (var j = 0; j < 3; j++) ...<Widget>[
              if (j > 0) const SizedBox(width: 9),
              Expanded(
                child: j < chunk.length
                    ? _buildTile(context, palette, chunk[j])
                    : const SizedBox.shrink(),
              ),
            ],
          ],
        ),
      );
    }
    return Column(children: rows);
  }

  Widget _buildTile(
    BuildContext context,
    _SpeechEditorPalette palette,
    _SpeechPlatformItem item,
  ) {
    final selected = item.id.toUpperCase() == selectedId.trim().toUpperCase();
    return Material(
      color: selected ? palette.accentBg : palette.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected ? palette.accent : palette.cardBorder,
          width: selected ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onSelected(item.id),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (item.fallbackIcon != null)
                Icon(
                  item.fallbackIcon,
                  size: 22,
                  color: selected ? palette.accent : palette.textSecondary,
                )
              else
                ProviderLogo(
                  providerTypeId: item.id,
                  fallbackName: item.label,
                  size: 22,
                  showBackdrop: false,
                  preserveBrandColor: true,
                ),
              const SizedBox(height: 7),
              Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected ? palette.accentText : palette.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SpeechModeSegment extends StatelessWidget {
  const _SpeechModeSegment({
    required this.reuseMode,
    required this.onChanged,
  });

  final bool reuseMode;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = _SpeechEditorPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: palette.segmentTrack,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _SegmentTab(
              label: '独立配置',
              selected: !reuseMode,
              palette: palette,
              onTap: () => onChanged(false),
            ),
          ),
          Expanded(
            child: _SegmentTab(
              label: '复用 AI 供应商',
              selected: reuseMode,
              palette: palette,
              onTap: () => onChanged(true),
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentTab extends StatelessWidget {
  const _SegmentTab({
    required this.label,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final _SpeechEditorPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? palette.segmentActive : Colors.transparent,
          borderRadius: BorderRadius.circular(9.5),
          boxShadow: selected
              ? <BoxShadow>[
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 3,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? palette.text : palette.textMuted,
          ),
        ),
      ),
    );
  }
}

class _SpeechFormCard extends StatelessWidget {
  const _SpeechFormCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = _SpeechEditorPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

InputDecoration _speechInputDecoration(
  BuildContext context, {
  String? hintText,
  String? labelText,
  Widget? suffixIcon,
}) {
  final palette = _SpeechEditorPalette.of(context);
  final normalBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(11),
    borderSide: BorderSide(color: palette.inputBorder),
  );
  final focusedBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(11),
    borderSide: BorderSide(color: palette.accent, width: 1.5),
  );
  final errorBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(11),
    borderSide: BorderSide(color: palette.danger),
  );
  return InputDecoration(
    hintText: hintText,
    labelText: labelText,
    floatingLabelBehavior: FloatingLabelBehavior.never,
    filled: true,
    fillColor: palette.inputBg,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
    suffixIcon: suffixIcon,
    border: normalBorder,
    enabledBorder: normalBorder,
    focusedBorder: focusedBorder,
    errorBorder: errorBorder,
    focusedErrorBorder: errorBorder,
    hintStyle: TextStyle(
      fontSize: 13.5,
      color: palette.textMuted,
      fontWeight: FontWeight.w400,
    ),
  );
}

class _SpeechLabeledField extends StatelessWidget {
  const _SpeechLabeledField({
    required this.label,
    required this.child,
    this.actionLabel,
    this.onAction,
    this.bottomGap = 12,
  });

  final String label;
  final Widget child;
  final String? actionLabel;
  final VoidCallback? onAction;
  final double bottomGap;

  @override
  Widget build(BuildContext context) {
    final palette = _SpeechEditorPalette.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: bottomGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: palette.textSecondary,
                  ),
                ),
              ),
              if (actionLabel != null && onAction != null)
                GestureDetector(
                  onTap: onAction,
                  child: Text(
                    actionLabel!,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: palette.accent,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }
}

class _SpeechApiKeyInput extends StatefulWidget {
  const _SpeechApiKeyInput({
    required this.controller,
    this.labelText = 'API Key',
  });

  final TextEditingController controller;
  final String labelText;

  @override
  State<_SpeechApiKeyInput> createState() => _SpeechApiKeyInputState();
}

class _SpeechApiKeyInputState extends State<_SpeechApiKeyInput> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    final palette = _SpeechEditorPalette.of(context);
    return TextFormField(
      controller: widget.controller,
      obscureText: _obscure,
      style: TextStyle(
        fontSize: 13.5,
        color: palette.text,
        fontFamily: 'monospace',
      ),
      decoration: _speechInputDecoration(
        context,
        labelText: widget.labelText,
        hintText: '输入或粘贴 API Key',
        suffixIcon: IconButton(
          tooltip: _obscure ? '显示 API Key' : '隐藏 API Key',
          onPressed: () => setState(() => _obscure = !_obscure),
          icon: Icon(
            _obscure
                ? Icons.visibility_off_rounded
                : Icons.visibility_rounded,
            size: 19,
            color: palette.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _SpeechPillOption<T> {
  const _SpeechPillOption({required this.value, required this.label});

  final T value;
  final String label;
}

class _SpeechPillSelector<T> extends StatelessWidget {
  const _SpeechPillSelector({
    required this.options,
    required this.selectedValue,
    required this.onSelected,
  });

  final List<_SpeechPillOption<T>> options;
  final T selectedValue;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = _SpeechEditorPalette.of(context);
    return Row(
      children: <Widget>[
        for (var i = 0; i < options.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: _buildPill(palette, options[i]),
          ),
        ],
      ],
    );
  }

  Widget _buildPill(_SpeechEditorPalette palette, _SpeechPillOption<T> option) {
    final selected = option.value == selectedValue;
    return GestureDetector(
      onTap: () => onSelected(option.value),
      child: Container(
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? palette.accentBg : palette.inputBg,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: selected ? palette.accent : palette.inputBorder,
            width: selected ? 1.3 : 1,
          ),
        ),
        child: Text(
          option.label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? palette.accentText : palette.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _SpeechReuseProviderList extends StatelessWidget {
  const _SpeechReuseProviderList({
    required this.loading,
    required this.error,
    required this.profiles,
    required this.selectedProfileId,
    required this.describeMatch,
    required this.onSelect,
    required this.onRetry,
  });

  final bool loading;
  final String? error;
  final List<core_proxy.ProviderProfile> profiles;
  final String? selectedProfileId;
  final String Function(core_proxy.ProviderProfile profile) describeMatch;
  final ValueChanged<core_proxy.ProviderProfile> onSelect;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final palette = _SpeechEditorPalette.of(context);
    if (loading) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 28),
        decoration: BoxDecoration(
          color: palette.cardBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: palette.cardBorder),
        ),
        child: const Center(child: M3LoadingIndicator(size: 24)),
      );
    }
    if (error != null) {
      return ModelAiInlineError(message: '加载失败：$error', onRetry: onRetry);
    }
    if (profiles.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        decoration: BoxDecoration(
          color: palette.cardBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: palette.cardBorder),
        ),
        child: Text(
          '暂无可复用的 AI 供应商，请先在「模型与 AI」中添加。',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: palette.textMuted),
        ),
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: palette.cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.cardBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: <Widget>[
          for (var i = 0; i < profiles.length; i++) ...<Widget>[
            if (i > 0) Divider(height: 1, color: palette.divider),
            _buildRow(palette, profiles[i]),
          ],
        ],
      ),
    );
  }

  Widget _buildRow(
    _SpeechEditorPalette palette,
    core_proxy.ProviderProfile profile,
  ) {
    final selected = profile.id == selectedProfileId;
    final hasPool =
        profile.useMultipleApiKeys && profile.apiKeyPool.isNotEmpty;
    final badgeText = hasPool
        ? 'Key 池 · ${profile.apiKeyPool.length}'
        : _resolveAiProviderApiKey(profile).isNotEmpty
        ? 'API Key'
        : '无 Key';
    return Material(
      color: selected ? palette.inputBg : palette.cardBg,
      child: InkWell(
        onTap: () => onSelect(profile),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: <Widget>[
              ProviderLogo(
                providerId: profile.id,
                providerTypeId: profile.providerTypeId,
                fallbackName: profile.name,
                size: 24,
                preserveBrandColor: true,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            profile.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: palette.text,
                            ),
                          ),
                        ),
                        const SizedBox(width: 7),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: hasPool
                                ? palette.accentBg
                                : palette.segmentTrack,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            badgeText,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: hasPool
                                  ? palette.accent
                                  : palette.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      describeMatch(profile),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? palette.accent : Colors.transparent,
                  border: Border.all(
                    color: selected ? palette.accent : palette.inputBorder,
                    width: 1.5,
                  ),
                ),
                child: selected
                    ? const Icon(
                        OperitIcons.check_rounded,
                        size: 13,
                        color: Colors.white,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SpeechAdvancedCollapseRow extends StatelessWidget {
  const _SpeechAdvancedCollapseRow({
    required this.title,
    required this.summary,
    required this.expanded,
    required this.onToggle,
    this.child,
  });

  final String title;
  final String summary;
  final bool expanded;
  final VoidCallback onToggle;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final palette = _SpeechEditorPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        color: palette.cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.cardBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onToggle,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: <Widget>[
                    Icon(
                      OperitIcons.tune_rounded,
                      size: 17,
                      color: palette.textSecondary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          color: palette.text,
                        ),
                      ),
                    ),
                    Text(
                      summary,
                      style: TextStyle(fontSize: 12, color: palette.textMuted),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      expanded
                          ? OperitIcons.keyboard_arrow_up_rounded
                          : OperitIcons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: palette.textMuted,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (expanded && child != null) ...<Widget>[
            Divider(height: 1, color: palette.divider),
            Padding(
              padding: const EdgeInsets.all(14),
              child: child,
            ),
          ],
        ],
      ),
    );
  }
}

class _SpeechBottomActionBar extends StatelessWidget {
  const _SpeechBottomActionBar({
    required this.primaryLabel,
    required this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
    this.destructiveSecondary = false,
  });

  final String primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final bool destructiveSecondary;

  @override
  Widget build(BuildContext context) {
    final palette = _SpeechEditorPalette.of(context);
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
        color: palette.pageBg,
        child: Row(
          children: <Widget>[
            if (secondaryLabel != null && onSecondary != null) ...<Widget>[
              Expanded(
                flex: 7,
                child: SizedBox(
                  height: 46,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      backgroundColor: palette.ghostBtnBg,
                      foregroundColor: destructiveSecondary
                          ? palette.danger
                          : palette.ghostBtnText,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: onSecondary,
                    child: Text(
                      secondaryLabel!,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              flex: 14,
              child: SizedBox(
                height: 46,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.accent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: onPrimary,
                  child: Text(
                    primaryLabel,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
