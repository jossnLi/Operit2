import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// The title treatment used by the main app bar and the Studio fixture.
class ThemeTopBarTitle extends StatelessWidget {
  const ThemeTopBarTitle({
    super.key,
    required this.primaryText,
    required this.contentColor,
    this.secondaryText = '',
  });

  final String primaryText;
  final String secondaryText;
  final Color contentColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          if (primaryText.isNotEmpty)
            Flexible(
              fit: FlexFit.loose,
              child: Text(
                primaryText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: contentColor,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                ),
              ),
            ),
          if (primaryText.isNotEmpty && secondaryText.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                '·',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: contentColor.withValues(alpha: 0.6),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          if (secondaryText.isNotEmpty)
            Flexible(
              child: Text(
                secondaryText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: contentColor.withValues(alpha: 0.78),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Shared visual frame for the main client bar. Routing and action creation
/// remain with the host; this widget owns only the fixed paint geometry.
class ThemeTopBarChrome extends StatelessWidget {
  const ThemeTopBarChrome({
    super.key,
    required this.title,
    this.navigationIcon,
    this.navigationLeading,
    this.navigationTooltip,
    this.onNavigationPressed,
    required this.contentColor,
    required this.contentForeground,
    this.topPadding = 0,
    this.flipNavigationIcon = false,
    this.barHeight,
    this.actions = const <Widget>[],
    this.centerTitle = false,
  });

  /// Shared vertical geometry for the app bar and desktop sidebar headers.
  static const double toolbarHeight = 52;

  /// Page-specific bar height, falling back to [toolbarHeight].
  final double? barHeight;

  final Widget title;
  final IconData? navigationIcon;

  /// Bespoke leading glyph, used when the navigation mark is not a font icon
  /// (the root page's three-bar menu). Takes precedence over [navigationIcon];
  /// either one reserves the same leading slot.
  final Widget? navigationLeading;
  final String? navigationTooltip;
  final VoidCallback? onNavigationPressed;
  final Color contentColor;
  final Color contentForeground;
  final double topPadding;
  final bool flipNavigationIcon;
  final List<Widget> actions;

  /// Centers the title on the bar's optical centre instead of the space left
  /// between the leading icon and the actions.
  ///
  /// Root pages (opened from the sidebar) pass true: their title should sit on
  /// the screen's midline. Back-navigable pages keep false so the title stays
  /// beside the arrow. Centering uses symmetric insets on both sides, so the
  /// title's centre is exactly the bar's centre regardless of how wide the
  /// leading icon or the actions are.
  final bool centerTitle;

  @override
  Widget build(BuildContext context) {
    final navIcon = navigationIcon;
    final navigationIconWidget =
        navigationLeading ??
        (navIcon != null ? Icon(navIcon, size: 22, color: contentForeground) : null);
    final hasNavigation = navigationIconWidget != null;
    final leadingExtent = hasNavigation ? 44.0 : 8.0;
    final trailingExtent = actions.length * 44.0 + 8.0;
    // 根页面（侧边栏进入）按屏幕中线居中；可返回页面贴箭头；无导航图标也居中。
    // 居中时左右留白取两侧较宽的一侧，标题几何中心才等于整条栏的中心。
    final centered = centerTitle || (actions.isEmpty && !hasNavigation);
    final symmetricExtent = leadingExtent > trailingExtent
        ? leadingExtent
        : trailingExtent;
    final titleInset = centered
        ? EdgeInsetsDirectional.symmetric(horizontal: symmetricExtent)
        : EdgeInsetsDirectional.only(start: leadingExtent, end: trailingExtent);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: contentColor,
        border: Border(
          bottom: BorderSide(
            color: contentForeground.withValues(alpha: 0.08),
            width: 0.5,
          ),
        ),
      ),
      child: SizedBox(
        height: topPadding + (barHeight ?? toolbarHeight),
        child: Padding(
          padding: EdgeInsets.only(top: topPadding),
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: Padding(
                  padding: titleInset,
                  child: Align(
                    alignment: centered
                        ? Alignment.center
                        : Alignment.centerLeft,
                    child: title,
                  ),
                ),
              ),
              // Leading icons share the bar's full height so their optical
              // centre matches the vertically centred title on every page.
              Positioned.fill(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    if (navigationIconWidget != null) ...<Widget>[
                      const SizedBox(width: 5),
                      SizedBox(
                        width: 34,
                        height: 34,
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          onPressed: onNavigationPressed,
                          icon: flipNavigationIcon
                              ? Transform(
                                  alignment: Alignment.center,
                                  transform: Matrix4.identity()
                                    ..scaleByDouble(-1.0, 1.0, 1.0, 1.0),
                                  child: navigationIconWidget,
                                )
                              : navigationIconWidget,
                          tooltip: navigationTooltip,
                        ),
                      ),
                    ] else ...<Widget>[
                      SizedBox(width: actions.isNotEmpty ? 46 : 16),
                    ],
                    const Spacer(),
                    ...actions,
                    const SizedBox(width: 6),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The root page's navigation mark: three equal bars — 18dp long, 5.2dp apart,
/// 2.1dp rounded stroke on a 22dp box — so its weight matches the outline
/// icons sitting beside it in the bar.
class ThemeMenuGlyph extends StatelessWidget {
  const ThemeMenuGlyph({super.key, this.size = 22, this.color});

  final double size;
  final Color? color;

  static const String _menuSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" width="22" height="22" viewBox="0 0 22 22" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round">
  <path d="M2 5.8h18"/>
  <path d="M2 11h18"/>
  <path d="M2 16.2h18"/>
</svg>''';

  @override
  Widget build(BuildContext context) {
    final resolvedColor =
        color ??
        IconTheme.of(context).color ??
        Theme.of(context).colorScheme.onSurface;
    return SvgPicture.string(
      _menuSvg,
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(resolvedColor, BlendMode.srcIn),
    );
  }
}

/// Shared workspace toggle used as a top-bar action.
class ThemeWorkspaceTopBarButton extends StatelessWidget {
  const ThemeWorkspaceTopBarButton({
    super.key,
    required this.open,
    required this.hasBoundWorkspace,
    required this.onPressed,
  });

  final bool open;
  final bool hasBoundWorkspace;
  final VoidCallback onPressed;

  static const String _workspaceClosedSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">
  <path d="M4 20h16a2 2 0 0 0 2-2V8a2 2 0 0 0-2-2h-7.93a2 2 0 0 1-1.66-.9l-.82-1.2A2 2 0 0 0 7.93 3H4a2 2 0 0 0-2 2v13c0 1.1.9 2 2 2Z"/>
  <path d="M2 10h20"/>
</svg>''';

  static const String _workspaceOpenSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">
  <path d="M4 20h16a2 2 0 0 0 2-2V8a2 2 0 0 0-2-2h-7.93a2 2 0 0 1-1.66-.9l-.82-1.2A2 2 0 0 0 7.93 3H4a2 2 0 0 0-2 2v13c0 1.1.9 2 2 2Z"/>
  <path d="M2 10h20"/>
  <circle cx="17" cy="15" r="2" fill="currentColor"/>
</svg>''';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final iconColor = open ? scheme.primary : scheme.onSurface;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 4),
      child: SizedBox(
        width: 48,
        height: 48,
        child: IconButton(
          onPressed: onPressed,
          icon: SvgPicture.string(
            open ? _workspaceOpenSvg : _workspaceClosedSvg,
            width: 20,
            height: 20,
            colorFilter: ColorFilter.mode(iconColor, BlendMode.srcIn),
          ),
          tooltip: open ? 'Close workspace' : 'Workspace',
        ),
      ),
    );
  }
}
