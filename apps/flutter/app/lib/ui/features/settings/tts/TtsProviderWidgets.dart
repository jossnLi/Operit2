// ignore_for_file: file_names

part of 'TtsSettingsPanel.dart';

/// Group label above one list, sized like the model and AI page labels.
class _VoiceGroupLabel extends StatelessWidget {
  const _VoiceGroupLabel(this.label, {this.first = false});

  final String label;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(6, first ? 4 : 24, 6, 8),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.4,
          color: palette.textTertiary,
        ),
      ),
    );
  }
}

/// One row: the name and its voice on the left, the state on the right.
///
/// The live configuration is marked with a hairline pill instead of a check
/// mark, so the row never reads as a multi-select.
class _VoiceRow extends StatelessWidget {
  const _VoiceRow({
    required this.title,
    this.value,
    this.subtitle,
    this.trailing,
    this.isCurrent = false,
    this.onTap,
  });

  final String title;
  final String? value;
  final String? subtitle;
  final Widget? trailing;
  final bool isCurrent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    final content = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 54),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      letterSpacing: -0.2,
                      color: palette.text,
                    ),
                  ),
                  if (subtitle != null) ...<Widget>[
                    const SizedBox(height: 3),
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: palette.textTertiary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (isCurrent) ...<Widget>[
              const SizedBox(width: 10),
              const _VoiceCurrentPill(),
            ],
            if (value != null) ...<Widget>[
              const SizedBox(width: 12),
              Flexible(
                child: Text(
                  value!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: TextStyle(fontSize: 13, color: palette.textTertiary),
                ),
              ),
            ],
            if (trailing != null) ...<Widget>[
              const SizedBox(width: 8),
              trailing!,
            ],
            if (onTap != null) ...<Widget>[
              const SizedBox(width: 5),
              Icon(
                ModelAiIcons.chevron,
                size: 14,
                color: palette.textTertiary.withValues(alpha: 0.55),
              ),
            ],
          ],
        ),
      ),
    );
    if (onTap == null) {
      return content;
    }
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: content,
    );
  }
}

/// Hairline pill that marks the configuration in use.
class _VoiceCurrentPill extends StatelessWidget {
  const _VoiceCurrentPill();

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: palette.border.withValues(alpha: 0.42)),
      ),
      child: Text(
        '当前',
        style: TextStyle(
          fontSize: 11,
          height: 1.2,
          color: palette.textSecondary,
        ),
      ),
    );
  }
}

/// Frosted list container that holds one section of providers.
class _VoiceGroup extends StatelessWidget {
  const _VoiceGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    final rows = <Widget>[];
    for (var index = 0; index < children.length; index++) {
      if (index > 0) {
        rows.add(
          Divider(
            height: 1,
            thickness: 1,
            indent: 14,
            endIndent: 14,
            color: palette.border.withValues(alpha: 0.3),
          ),
        );
      }
      rows.add(children[index]);
    }
    return OperitGlassSurface(
      color: OperitSurfaceScrim.panelTint(context),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: OperitSurfaceScrim.panelBorder(context)),
      layer: OperitGlassSurfaceLayer.card,
      child: Column(children: rows),
    );
  }
}

/// Text-only add action that closes a group.
class _VoiceAddRow extends StatelessWidget {
  const _VoiceAddRow({required this.label, required this.onTap, this.tooltip});

  final String label;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return Tooltip(
      message: tooltip ?? label,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 50),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              children: <Widget>[
                Icon(ModelAiIcons.add, size: 16, color: palette.textSecondary),
                const SizedBox(width: 11),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: palette.textSecondary,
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

/// One inline text action, used where a row needs a second verb.
class _VoiceTextAction extends StatelessWidget {
  const _VoiceTextAction({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: palette.textSecondary,
          ),
        ),
      ),
    );
  }
}

/// Two quiet segments that split one provider page into voices and connection.
///
/// Drawn from the same frosted tint as the cards below it, so the control reads
/// as part of the page instead of a Material chrome strip.
class _VoiceSegmented extends StatelessWidget {
  const _VoiceSegmented({
    required this.labels,
    required this.index,
    required this.onChanged,
  });

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    final tint = OperitSurfaceScrim.panelTint(context);
    final border = OperitSurfaceScrim.panelBorder(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border.withValues(alpha: 0.22)),
      ),
      child: Row(
        children: <Widget>[
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(9),
                onTap: () => onChanged(i),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  decoration: i == index
                      ? BoxDecoration(
                          borderRadius: BorderRadius.circular(9),
                          color: tint,
                          border: Border.all(color: border),
                        )
                      : null,
                  child: Text(
                    labels[i],
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: i == index
                          ? FontWeight.w500
                          : FontWeight.w400,
                      color: i == index ? palette.text : palette.textTertiary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Destructive text action that stays outside the group it belongs to.
class _VoiceDangerRow extends StatelessWidget {
  const _VoiceDangerRow({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w500,
              color: palette.danger,
            ),
          ),
        ),
      ),
    );
  }
}

/// The fixed bar that closes a speech editor page.
///
/// The page actions used to be blocks stacked at the end of the form, which
/// read as leftover rows instead of an ending. They now share one pill so the
/// page closes on a single line. The audition circle only appears when the page
/// can actually play something, and a destructive action that is not available
/// is dropped (with its reason shown above) rather than greyed out, because a
/// dead button explains less than a sentence.
class _VoiceActionBar extends StatelessWidget {
  const _VoiceActionBar({
    required this.onSave,
    this.label,
    this.onTest,
    this.onDelete,
    this.deleteLabel = '删除音色',
    this.testing = false,
    this.hint,
  });

  final String? label;

  /// Null disables the primary button while the page is still loading.
  final VoidCallback? onSave;
  final VoidCallback? onTest;
  final VoidCallback? onDelete;
  final String deleteLabel;
  final bool testing;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: palette.border.withValues(alpha: 0.16)),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Align(
            alignment: Alignment.topCenter,
            // heightFactor keeps the bar as tall as the pill: a bare Align
            // expands to the loose height the Scaffold offers its bottom bar,
            // which left the form above it with no height at all.
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (hint != null) ...<Widget>[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 0, 10, 9),
                      child: Text(
                        hint!,
                        // The bar is a single centred column, so a left-aligned
                        // note under the pill would look like it belongs to the
                        // button on that side.
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.35,
                          color: palette.textTertiary,
                        ),
                      ),
                    ),
                  ],
                  Container(
                    height: 54,
                    padding: const EdgeInsets.fromLTRB(9, 0, 8, 0),
                    decoration: BoxDecoration(
                      color: OperitSurfaceScrim.panelTint(context),
                      borderRadius: BorderRadius.circular(27),
                      border: Border.all(
                        color: OperitSurfaceScrim.panelBorder(context),
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        if (onTest != null) ...<Widget>[
                          _circle(context, palette),
                          const SizedBox(width: 10),
                        ] else
                          const SizedBox(width: 6),
                        if (label case final text?)
                          Expanded(
                            child: Text(
                              text,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                color: palette.textTertiary,
                              ),
                            ),
                          )
                        else
                          const Spacer(),
                        if (onDelete case final delete?) ...<Widget>[
                          _button(
                            label: deleteLabel,
                            onTap: delete,
                            foreground: palette.danger,
                            borderColor: palette.danger.withValues(alpha: 0.4),
                            background: Colors.transparent,
                          ),
                          const SizedBox(width: 8),
                        ],
                        _button(
                          label: '保存',
                          onTap: onSave,
                          foreground: onSave == null
                              ? scheme.onPrimary.withValues(alpha: 0.5)
                              : scheme.onPrimary,
                          borderColor: Colors.transparent,
                          background: onSave == null
                              ? palette.accent.withValues(alpha: 0.32)
                              : palette.accent,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Round audition button that turns into the loading ring while playing.
  Widget _circle(BuildContext context, ModelAiPalette palette) {
    return InkResponse(
      radius: 22,
      onTap: onTest,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: palette.border.withValues(alpha: 0.2)),
        ),
        child: Center(
          child: testing
              ? const M3LoadingIndicator(size: 16)
              : Icon(
                  ModelAiIcons.runTest,
                  size: 18,
                  color: palette.textSecondary,
                ),
        ),
      ),
    );
  }

  /// One geometry for both bar buttons; only the fill separates them.
  Widget _button({
    required String label,
    required VoidCallback? onTap,
    required Color foreground,
    required Color borderColor,
    required Color background,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(17),
      onTap: onTap,
      child: Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 15),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: borderColor),
        ),
        child: Text(
          label,
          maxLines: 1,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: foreground,
          ),
        ),
      ),
    );
  }
}

/// One modal surface for the speech module.
///
/// A stock alert dialog painted an opaque Material sheet over the wallpaper and
/// squeezed its title, content and every action into three separate paddings.
/// This keeps the card tint and the hairline border the rest of the module uses,
/// and lets the title carry the sentence that explains the choice.
class _SpeechDialog extends StatelessWidget {
  const _SpeechDialog({
    required this.title,
    this.description,
    this.content,
    this.actions = const <Widget>[],
    this.maxHeight = 560,
  });

  final String title;
  final String? description;
  final Widget? content;
  final List<Widget> actions;
  final double maxHeight;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    final scheme = Theme.of(context).colorScheme;
    // Dialogs carry text, so they take the card tint already blended onto an
    // opaque surface: the same grey as every other panel, but nothing of the
    // page behind it can show through the sentences.
    final sheet = Color.alphaBlend(
      OperitSurfaceScrim.panelTint(context),
      scheme.surfaceContainerHigh,
    );
    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 40),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 520, maxHeight: maxHeight),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: sheet,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: OperitSurfaceScrim.panelBorder(context)),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: _buildBody(context, palette),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, ModelAiPalette palette) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                  color: palette.text,
                ),
              ),
              if (description != null) ...<Widget>[
                const SizedBox(height: 5),
                Text(
                  description!,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.45,
                    color: palette.textTertiary,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (content != null)
          Flexible(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 4),
              child: content,
            ),
          ),
        if (actions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: <Widget>[
                for (final action in actions)
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: action,
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Hairline-separated rows inside [_SpeechDialog].
///
/// The dialog already stands on the frosted sheet, so the rows do not bring a
/// second card edge of their own; only the dividers between them.
class _SpeechDialogList extends StatelessWidget {
  const _SpeechDialogList({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    final rows = <Widget>[];
    for (var index = 0; index < children.length; index++) {
      if (index > 0) {
        rows.add(
          Divider(
            height: 1,
            thickness: 1,
            indent: 14,
            endIndent: 14,
            color: palette.border.withValues(alpha: 0.3),
          ),
        );
      }
      rows.add(children[index]);
    }
    return Column(mainAxisSize: MainAxisSize.min, children: rows);
  }
}

/// Quiet rule that explains the list instead of decorating it.
class _VoiceFootNote extends StatelessWidget {
  const _VoiceFootNote(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 0, 6, 0),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          height: 1.5,
          color: ModelAiPalette.of(context).textTertiary,
        ),
      ),
    );
  }
}

/// Label, rows and the add action that closes one list.
class _VoiceSectionBlock extends StatelessWidget {
  const _VoiceSectionBlock({
    required this.label,
    required this.rows,
    required this.addLabel,
    required this.addTooltip,
    required this.onAdd,
    this.first = false,
    this.emptyTitle,
  });

  final String label;
  final List<Widget> rows;
  final String addLabel;
  final String addTooltip;
  final VoidCallback onAdd;
  final bool first;
  final String? emptyTitle;

  @override
  Widget build(BuildContext context) {
    final palette = ModelAiPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _VoiceGroupLabel(label, first: first),
        _VoiceGroup(
          children: <Widget>[
            if (rows.isEmpty)
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 54),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      emptyTitle ?? '还没有配置',
                      style: TextStyle(
                        fontSize: 13.5,
                        color: palette.textTertiary,
                      ),
                    ),
                  ),
                ),
              )
            else
              ...rows,
            _VoiceAddRow(label: addLabel, tooltip: addTooltip, onTap: onAdd),
          ],
        ),
      ],
    );
  }
}

/// Loading placeholder that keeps the page from collapsing while reading.
class _VoiceSectionLoading extends StatelessWidget {
  const _VoiceSectionLoading();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 34),
      child: Center(child: M3LoadingIndicator()),
    );
  }
}

/// Inline error surface without a modal dialog.
class _VoiceSectionError extends StatelessWidget {
  const _VoiceSectionError({
    required this.title,
    required this.message,
    required this.onRetry,
  });

  final String title;
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 8),
      child: ModelAiInlineError(message: '$title：$message', onRetry: onRetry),
    );
  }
}

