// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:operit_ui/operit_ui.dart';

import '../../../../core/proxy/generated/CoreProxyModels.g.dart' as core_proxy;
import '../../../theme/OperitGlassSurface.dart';
import '../../settings/components/SettingsControlStyles.dart';
import '../market/ArtifactMarketSupport.dart';
import 'ExtensionMotion.dart';
import 'StoreVisuals.dart';

const double storeDetailMaxWidth = 880;

/// Scrolling body of a detail route; the shell top bar owns title and back.
class StoreDetailScaffold extends StatelessWidget {
  const StoreDetailScaffold({
    super.key,
    required this.header,
    required this.children,
    this.bottomBar,
  });

  final Widget header;
  final List<Widget> children;

  /// Pinned under the scroll body, e.g. the install or uninstall decision, so a
  /// long detail page never buries the only action it has.
  final Widget? bottomBar;

  @override
  Widget build(BuildContext context) {
    final bottomBar = this.bottomBar;
    final scroll = Material(
      type: MaterialType.transparency,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final gutter = constraints.maxWidth < 600 ? 16.0 : 24.0;
          return CustomScrollView(
            slivers: <Widget>[
              SliverPadding(
                padding: storeSliverPadding(
                  constraints.maxWidth,
                  maxWidth: storeDetailMaxWidth,
                  gutter: gutter,
                  top: 12,
                ),
                sliver: SliverToBoxAdapter(child: header),
              ),
              SliverPadding(
                padding: storeSliverPadding(
                  constraints.maxWidth,
                  maxWidth: storeDetailMaxWidth,
                  gutter: gutter,
                  bottom: bottomBar == null ? 48 : 24,
                ),
                sliver: SliverList.list(children: children),
              ),
            ],
          );
        },
      ),
    );
    if (bottomBar == null) {
      return scroll;
    }
    return Column(
      children: <Widget>[
        Expanded(child: scroll),
        bottomBar,
      ],
    );
  }
}

/// Avatar, title, developer line, badges and actions; settles in once.
class StoreDetailHeader extends StatelessWidget {
  const StoreDetailHeader({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.badges = const <Widget>[],
    this.actions = const <Widget>[],
    this.footer,
  });

  final Widget icon;
  final String title;
  final String subtitle;
  final List<Widget> badges;
  final List<Widget> actions;

  /// Line under the actions, e.g. how a switch behaves across devices.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final motion = ExtensionMotion.of(context);
    final footer = this.footer;
    final identity = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          title,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        if (subtitle.trim().isNotEmpty) ...<Widget>[
          const SizedBox(height: 4),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        if (badges.isNotEmpty) ...<Widget>[
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: badges),
        ],
      ],
    );
    final actionBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (actions.isNotEmpty)
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: actions,
          ),
        if (footer != null) ...<Widget>[
          const SizedBox(height: 10),
          DefaultTextStyle.merge(
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            child: footer,
          ),
        ],
      ],
    );
    final hasActions = actions.isNotEmpty || footer != null;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: motion.emphasized,
      curve: ExtensionMotion.enter,
      builder: (context, settle, child) => Transform.translate(
        offset: Offset(0, 8 * (1 - settle)),
        child: child,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 560;
          final avatar = TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0.94, end: 1),
            duration: motion.emphasized,
            curve: ExtensionMotion.enter,
            builder: (context, scale, child) =>
                Transform.scale(scale: scale, child: child),
            child: icon,
          );
          if (wide) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                avatar,
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      identity,
                      if (hasActions) ...<Widget>[
                        const SizedBox(height: 16),
                        actionBlock,
                      ],
                    ],
                  ),
                ),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  avatar,
                  const SizedBox(width: 16),
                  Expanded(child: identity),
                ],
              ),
              if (hasActions) ...<Widget>[
                const SizedBox(height: 16),
                actionBlock,
              ],
            ],
          );
        },
      ),
    );
  }
}

class StoreStat {
  const StoreStat({required this.label, required this.value, this.icon});

  final String label;
  final String value;
  final IconData? icon;
}

/// Row of headline facts separated by hairlines.
class StoreStatsStrip extends StatelessWidget {
  const StoreStatsStrip({super.key, required this.stats});

  final List<StoreStat> stats;

  static const double _cellWidth = 108;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final divider = palette.line;
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.symmetric(horizontal: BorderSide(color: divider)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final fits = stats.length * _cellWidth <= constraints.maxWidth;
              final cells = <Widget>[
                for (
                  var index = 0;
                  index < stats.length;
                  index += 1
                ) ...<Widget>[
                  if (index > 0)
                    SizedBox(
                      height: 30,
                      child: VerticalDivider(
                        width: 1,
                        thickness: 1,
                        color: palette.lineSoft,
                      ),
                    ),
                  if (fits)
                    Expanded(child: _StatCell(stat: stats[index]))
                  else
                    SizedBox(
                      width: _cellWidth,
                      child: _StatCell(stat: stats[index]),
                    ),
                ],
              ];
              if (fits) {
                return Row(children: cells);
              }
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: cells),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({required this.stat});

  final StoreStat stat;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          stat.value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 16,
            height: 1.2,
            fontWeight: FontWeight.w600,
            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            color: palette.ink,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          stat.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11,
            height: 1.2,
            fontWeight: FontWeight.w400,
            color: palette.ink3,
          ),
        ),
      ],
    );
  }
}

/// Titled block on the detail page.
class StoreDetailSection extends StatelessWidget {
  const StoreDetailSection({
    super.key,
    required this.title,
    required this.child,
    this.count,
    this.trailing,
  });

  final String title;
  final Widget child;
  final int? count;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final count = this.count;
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                title,
                style: SettingsControlStyles.sectionTitleTextStyle(context),
              ),
              if (count != null) ...<Widget>[
                const SizedBox(width: 8),
                Text(
                  '$count',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              const Spacer(),
              ?trailing,
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

/// Long description that folds to a few lines with a smooth expand.
class StoreExpandableText extends StatefulWidget {
  const StoreExpandableText({super.key, required this.text, this.maxLines = 4});

  final String text;
  final int maxLines;

  @override
  State<StoreExpandableText> createState() => _StoreExpandableTextState();
}

class _StoreExpandableTextState extends State<StoreExpandableText> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final motion = ExtensionMotion.of(context);
    final style = theme.textTheme.bodyMedium?.copyWith(
      height: 1.6,
      color: theme.colorScheme.onSurface.withValues(alpha: 0.88),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: style),
          maxLines: widget.maxLines,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: constraints.maxWidth);
        final overflows = painter.didExceedMaxLines;
        painter.dispose();
        final text = AnimatedSize(
          duration: motion.emphasized,
          curve: ExtensionMotion.enter,
          alignment: Alignment.topCenter,
          child: SelectableText(
            widget.text,
            style: style,
            maxLines: _expanded || !overflows ? null : widget.maxLines,
          ),
        );
        if (!overflows) {
          return text;
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            text,
            TextButton(
              onPressed: () => setState(() => _expanded = !_expanded),
              style: SettingsControlStyles.sectionTextButton(),
              child: Text(_expanded ? '收起' : '展开全文'),
            ),
          ],
        );
      },
    );
  }
}

/// Settings-style card that stacks rows with hairline separators.
///
/// It keeps the translucent tint but no per-card blur: section switches fade
/// whole panes, and a faded backdrop blur drops out mid-transition.
class StoreGroupedList extends StatelessWidget {
  const StoreGroupedList({
    super.key,
    required this.children,
    this.showDividers = true,
  });

  final List<Widget> children;
  final bool showDividers;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return OperitGlassSurface(
      color: storeCardColor(colorScheme),
      layer: OperitGlassSurfaceLayer.card,
      borderRadius: storeCardRadius,
      border: Border.all(color: storeCardBorderColor(colorScheme)),
      material: true,
      enableBackdropFilter: false,
      child: Column(
        children: <Widget>[
          for (var index = 0; index < children.length; index += 1) ...<Widget>[
            if (showDividers && index > 0)
              Divider(
                height: 1,
                thickness: 1,
                indent: 14,
                endIndent: 14,
                color: colorScheme.outlineVariant.withValues(alpha: 0.4),
              ),
            children[index],
          ],
        ],
      ),
    );
  }
}

/// Tinted square glyph that leads list rows.
class StoreRowGlyph extends StatelessWidget {
  const StoreRowGlyph({super.key, required this.icon, this.color});

  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final tint = color ?? colorScheme.secondary;
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, size: 18, color: tint),
    );
  }
}

/// One row inside [StoreGroupedList].
class StoreListRow extends StatelessWidget {
  const StoreListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.footer,
    this.onTap,
    this.monospaceTitle = false,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final Widget? footer;
  final VoidCallback? onTap;
  final bool monospaceTitle;

  @override
  Widget build(BuildContext context) {
    final subtitle = this.subtitle;
    final footer = this.footer;
    return InkWell(
      onTap: onTap,
      child: Padding(
        // Rows keep the same 14 hairline inset the dividers use, so the glyph,
        // the title column and the trailing control all get air against the
        // card edge instead of sitting flush on it.
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: <Widget>[
            if (leading != null) ...<Widget>[
              leading!,
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.3,
                      fontWeight: FontWeight.w600,
                      color: OperitPalette.of(context).ink,
                      fontFamily: monospaceTitle ? 'monospace' : null,
                    ),
                  ),
                  if (subtitle != null &&
                      subtitle.trim().isNotEmpty) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.6,
                        color: OperitPalette.of(context).ink3,
                      ),
                    ),
                  ],
                  if (footer != null) ...<Widget>[
                    const SizedBox(height: 8),
                    footer,
                  ],
                ],
              ),
            ),
            if (trailing != null) ...<Widget>[
              const SizedBox(width: 12),
              trailing!,
            ],
          ],
        ),
      ),
    );
  }
}

/// Signature of the control that asks [StoreInlineConfirm] to open.
typedef StoreConfirmTrigger =
    Widget Function(BuildContext context, VoidCallback requestConfirm);

/// Explains a consequential action in place and runs it on the second click.
///
/// Replaces confirmation dialogs: the panel unfolds under its trigger, so the
/// user keeps their place and reads exactly what will happen.
class StoreInlineConfirm extends StatefulWidget {
  const StoreInlineConfirm({
    super.key,
    required this.trigger,
    required this.message,
    required this.confirmLabel,
    required this.onConfirm,
    this.destructive = false,
  });

  final StoreConfirmTrigger trigger;
  final String message;
  final String confirmLabel;
  final Future<void> Function() onConfirm;
  final bool destructive;

  @override
  State<StoreInlineConfirm> createState() => _StoreInlineConfirmState();
}

class _StoreInlineConfirmState extends State<StoreInlineConfirm> {
  bool _open = false;
  bool _running = false;

  Future<void> _confirm() async {
    setState(() => _running = true);
    try {
      await widget.onConfirm();
    } finally {
      if (mounted) {
        setState(() {
          _running = false;
          _open = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final motion = ExtensionMotion.of(context);
    final (tint, onTint) = widget.destructive
        ? (colorScheme.errorContainer, colorScheme.onErrorContainer)
        : (colorScheme.secondaryContainer, colorScheme.onSecondaryContainer);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        widget.trigger(context, () {
          if (!_running) {
            setState(() => _open = true);
          }
        }),
        AnimatedSize(
          duration: motion.standard,
          curve: ExtensionMotion.enter,
          alignment: Alignment.topCenter,
          child: !_open
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: tint.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 8, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Text(
                            widget.message,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: onTint,
                              height: 1.45,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: <Widget>[
                              TextButton(
                                onPressed: _running
                                    ? null
                                    : () => setState(() => _open = false),
                                style:
                                    SettingsControlStyles.sectionTextButton(),
                                child: const Text('取消'),
                              ),
                              const SizedBox(width: 6),
                              FilledButton(
                                onPressed: _running ? null : _confirm,
                                style:
                                    SettingsControlStyles.sectionFilledButton()
                                        .copyWith(
                                          backgroundColor: widget.destructive
                                              ? WidgetStatePropertyAll<Color>(
                                                  colorScheme.error,
                                                )
                                              : null,
                                          foregroundColor: widget.destructive
                                              ? WidgetStatePropertyAll<Color>(
                                                  colorScheme.onError,
                                                )
                                              : null,
                                        ),
                                child: _running
                                    ? SizedBox.square(
                                        dimension: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: widget.destructive
                                              ? colorScheme.onError
                                              : colorScheme.onPrimary,
                                        ),
                                      )
                                    : Text(widget.confirmLabel),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

class StoreInfoItem {
  const StoreInfoItem(this.label, this.value);

  final String label;
  final String value;
}

/// Label/value facts; rows without a value are left out.
class StoreInfoTable extends StatelessWidget {
  const StoreInfoTable({super.key, required this.items});

  final List<StoreInfoItem> items;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final rows = items.where((item) => item.value.trim().isNotEmpty);
    return StoreGroupedList(
      children: <Widget>[
        for (final item in rows)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SizedBox(
                  width: 88,
                  child: Text(
                    item.label,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.6,
                      color: palette.ink3,
                    ),
                  ),
                ),
                Expanded(
                  child: SelectableText(
                    item.value,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.6,
                      color: palette.ink2,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

enum StoreNoticeTone { info, warning, error }

/// Tinted callout for problems that need the user's attention.
class StoreNoticeCard extends StatelessWidget {
  const StoreNoticeCard({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.tone = StoreNoticeTone.warning,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? message;
  final StoreNoticeTone tone;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final foreground = switch (tone) {
      StoreNoticeTone.info => palette.ink2,
      StoreNoticeTone.warning => palette.warn,
      StoreNoticeTone.error => palette.bad,
    };
    final message = this.message;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: palette.line),
        borderRadius: storeCardRadius,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(icon, color: foreground, size: 16),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.4,
                      color: foreground,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (message != null && message.trim().isNotEmpty) ...<Widget>[
                    const SizedBox(height: 5),
                    SelectableText(
                      message,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.7,
                        color: palette.ink3,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (action != null) ...<Widget>[const SizedBox(width: 8), action!],
          ],
        ),
      ),
    );
  }
}

/// Circular avatar from a URL, or the person's initial when they have none.
class StoreAvatar extends StatelessWidget {
  const StoreAvatar({
    super.key,
    required this.name,
    this.url,
    this.radius = 14,
  });

  final String name;
  final String? url;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final url = this.url;
    if (url != null && url.trim().isNotEmpty) {
      return CircleAvatar(radius: radius, backgroundImage: NetworkImage(url));
    }
    final trimmed = name.trim();
    return CircleAvatar(
      radius: radius,
      backgroundColor: palette.ink.withValues(alpha: 0.08),
      foregroundColor: palette.ink2,
      child: Text(
        trimmed.isEmpty ? '?' : trimmed.characters.first.toUpperCase(),
        style: TextStyle(fontSize: radius * 0.86, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// One market comment with author, date and the owner's edit/delete menu.
class StoreCommentTile extends StatefulWidget {
  const StoreCommentTile({
    super.key,
    required this.comment,
    this.parentComment,
    this.loadConversation,
    this.onReplyTo,
    this.onReply,
    this.onEdit,
    this.onDelete,
    this.inConversation = false,
    this.conversationActive = false,
    this.onConversationChanged,
  });

  final core_proxy.MarketComment comment;
  final core_proxy.MarketComment? parentComment;
  final Future<List<core_proxy.MarketComment>> Function()? loadConversation;
  final ValueChanged<core_proxy.MarketComment>? onReplyTo;
  final VoidCallback? onReply;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final bool inConversation;
  final bool conversationActive;
  final ValueChanged<List<core_proxy.MarketComment>?>? onConversationChanged;

  @override
  State<StoreCommentTile> createState() => _StoreCommentTileState();
}

class _StoreCommentTileState extends State<StoreCommentTile> {
  List<core_proxy.MarketComment>? _conversation;
  bool _open = false;
  bool _loading = false;
  bool _failed = false;
  int _generation = 0;

  Future<void> _toggleConversation() async {
    if (_loading) return;
    if (_open) {
      setState(() => _open = false);
      widget.onConversationChanged?.call(null);
      return;
    }
    if (_conversation != null) {
      setState(() => _open = true);
      widget.onConversationChanged?.call(_conversation);
      return;
    }
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final comments = await widget.loadConversation!();
      if (!mounted || generation != _generation) return;
      setState(() {
        _conversation = comments;
        _open = true;
        _loading = false;
      });
      widget.onConversationChanged?.call(comments);
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _failed = true;
        _loading = false;
      });
    }
  }

  @override
  void didUpdateWidget(covariant StoreCommentTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.conversationActive && !widget.conversationActive) {
      _open = false;
    }
    if (oldWidget.comment != widget.comment) {
      _generation++;
      _conversation = null;
      _open = false;
      _loading = false;
      _failed = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final comment = widget.comment;
    final hasParent = comment.parentId?.isNotEmpty ?? false;
    final ancestors = _conversation;
    final parent =
        widget.parentComment ??
        (ancestors != null && ancestors.length > 1
            ? ancestors[ancestors.length - 2]
            : null);
    final indented = hasParent && (widget.inConversation || _open);
    final metaStyle = TextStyle(fontSize: 11, height: 1.4, color: palette.ink3);
    return Column(
      key: ValueKey('comment-thread-${comment.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_open && ancestors != null) ...[
          if (ancestors.first.parentId?.isNotEmpty ?? false)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 0, 0),
              child: Text(
                '原评论已删除或暂不可用',
                style: TextStyle(
                  fontSize: 11,
                  height: 1.6,
                  color: palette.ink3,
                ),
              ),
            ),
          for (var index = 0; index < ancestors.length - 1; index++)
            StoreCommentTile(
              key: ValueKey('context-${ancestors[index].id}'),
              comment: ancestors[index],
              parentComment: index > 0 ? ancestors[index - 1] : null,
              inConversation: index > 0,
              onReply: widget.onReplyTo == null
                  ? null
                  : () => widget.onReplyTo!(ancestors[index]),
            ),
        ],
        Container(
          margin: EdgeInsets.only(left: indented ? 14 : 0),
          decoration: indented
              ? BoxDecoration(
                  border: Border(left: BorderSide(color: palette.line)),
                )
              : null,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StoreAvatar(
                name: comment.author.login,
                url: comment.author.avatar,
                radius: 11,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 2,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                comment.author.login,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  height: 1.3,
                                  fontWeight: FontWeight.w600,
                                  color: palette.ink,
                                ),
                              ),
                              if (hasParent) ...[
                                Text(
                                  '回复',
                                  style: TextStyle(
                                    fontSize: 11,
                                    height: 1.3,
                                    color: palette.ink3,
                                  ),
                                ),
                                if (parent != null)
                                  Text(
                                    parent.author.login,
                                    style: TextStyle(
                                      fontSize: 11,
                                      height: 1.3,
                                      color: palette.ink3,
                                    ),
                                  ),
                              ],
                              Text(
                                formatMarketDate(comment.createdAt),
                                style: metaStyle,
                              ),
                            ],
                          ),
                        ),
                        if (widget.onEdit != null || widget.onDelete != null)
                          SizedBox.square(
                            dimension: 24,
                            child: PopupMenuButton<String>(
                              tooltip: '评论操作',
                              padding: EdgeInsets.zero,
                              iconSize: 16,
                              icon: Icon(
                                OperitIcons.more_horiz_rounded,
                                color: palette.ink3,
                              ),
                              onSelected: (value) {
                                if (value == 'edit') widget.onEdit?.call();
                                if (value == 'delete') widget.onDelete?.call();
                              },
                              itemBuilder: (_) => [
                                if (widget.onEdit != null)
                                  const PopupMenuItem(
                                    value: 'edit',
                                    child: Text('编辑评论'),
                                  ),
                                if (widget.onDelete != null)
                                  const PopupMenuItem(
                                    value: 'delete',
                                    child: Text('删除评论'),
                                  ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    StoreExpandableText(
                      key: ValueKey(comment.id),
                      text: comment.body,
                    ),
                    if (widget.onReply != null ||
                        (hasParent && widget.loadConversation != null) ||
                        _loading) ...[
                      const SizedBox(height: 7),
                      Row(
                        children: [
                          if (widget.onReply != null)
                            _CommentAction(
                              key: ValueKey('comment-reply-${comment.id}'),
                              label: '回复',
                              onTap: widget.onReply,
                            ),
                          if (widget.onReply != null &&
                              hasParent &&
                              widget.loadConversation != null)
                            const SizedBox(width: 16),
                          if (hasParent && widget.loadConversation != null)
                            _CommentAction(
                              key: ValueKey('comment-parent-${comment.id}'),
                              label: _open
                                  ? '收起对话'
                                  : _failed
                                  ? '重试'
                                  : '展开对话',
                              emphasis: _open,
                              onTap: _loading ? null : _toggleConversation,
                            ),
                          if (_loading) ...[
                            const SizedBox(width: 10),
                            SizedBox.square(
                              dimension: 10,
                              child: CircularProgressIndicator(
                                strokeWidth: 1.5,
                                color: palette.ink3,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CommentAction extends StatelessWidget {
  const _CommentAction({
    super.key,
    required this.label,
    required this.onTap,
    this.emphasis = false,
  });

  final String label;
  final VoidCallback? onTap;
  final bool emphasis;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final enabled = onTap != null;
    final color = !enabled
        ? palette.ink3
        : emphasis
        ? palette.ink
        : palette.ink3;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Text(
        label,
        style: TextStyle(fontSize: 12, height: 1.2, color: color),
      ),
    );
  }
}
