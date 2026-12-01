// ignore_for_file: file_names

part of 'DrawerContent.dart';

extension _DesktopWorkspaceContent on _DrawerContentState {
  /// Uses canonical activity times across projects, independently of manual order.
  List<core_proxy.ChatHistoryListItem> _desktopRecentHistories(
    List<_WorkspaceSection> sections,
  ) {
    final visibleIds = {
      for (final section in sections)
        for (final history in section.histories) history.id,
    };
    final recent = widget.histories.indexed
        .where((entry) => visibleIds.contains(entry.$2.id))
        .map(
          (entry) => (
            history: entry.$2,
            updatedAt:
                DateTime.tryParse(entry.$2.updatedAt)?.microsecondsSinceEpoch ??
                0,
            originalOrder: entry.$1,
          ),
        )
        .toList();
    recent.sort((left, right) {
      final activity = right.updatedAt.compareTo(left.updatedAt);
      return activity != 0
          ? activity
          : left.originalOrder.compareTo(right.originalOrder);
    });
    return recent.map((entry) => entry.history).toList(growable: false);
  }

  /// Builds only the recent-section header; conversation rows belong to the lazy sliver.
  Widget _desktopRecentHeader() {
    final appearance = widget.appearance;
    final open =
        _searchController.text.trim().isNotEmpty || !_recentHistoryCollapsed;
    return Padding(
      key: const ValueKey('recent-history-section'),
      padding: const EdgeInsetsDirectional.fromSTEB(8, 4, 8, 0),
      child: SizedBox(
        height: 28,
        child: Material(
          key: const ValueKey('recent-history-header'),
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(7),
          child: InkWell(
            borderRadius: BorderRadius.circular(7),
            onTap: _toggleRecentHistory,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(start: 8, end: 6),
              child: Row(
                children: <Widget>[
                  Icon(
                    open
                        ? OperitIcons.keyboard_arrow_down_rounded
                        : OperitIcons.chevron_right_rounded,
                    size: 13,
                    color: appearance.itemColor.withValues(alpha: 0.52),
                  ),
                  const SizedBox(width: 3),
                  Expanded(
                    child: Text(
                      '最近会话',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.2,
                        letterSpacing: 0.2,
                        fontWeight: FontWeight.w600,
                        color: appearance.itemColor.withValues(alpha: 0.62),
                      ),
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

  /// Keeps creation above a single list of expanded projects and their groups.
  Widget _desktopWorkspaceContent(BuildContext context, {Widget? tabs}) {
    final sections = _workspaceSections();
    final recent = _desktopRecentHistories(sections);
    final searching = _searchController.text.trim().isNotEmpty;
    final error = _errorMessage ?? widget.errorMessage;
    final appearance = widget.appearance;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (tabs != null) _sidebarHeader(tabs),
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 2, 16, 6),
          child: ConversationSearchField(
            controller: _searchController,
            focusNode: _searchFocusNode,
            appearance: appearance,
            hintText: '搜索所有项目的对话',
          ),
        ),
        if (error != null)
          SidebarStatusText(text: error, appearance: appearance),
        Expanded(
          child: Stack(
            children: <Widget>[
              CustomScrollView(
                controller: _historyScrollController,
                key: const PageStorageKey<String>('desktop-workspace-scroll'),
                primary: false,
                slivers: <Widget>[
                  _workspaceHistorySliver(sections, searching, recent: recent),
                  if (sections.isEmpty && !widget.loading)
                    SliverToBoxAdapter(
                      child: SidebarStatusText(
                        text: searching ? '没有匹配的会话' : '暂无会话',
                        appearance: appearance,
                      ),
                    ),
                  const SliverToBoxAdapter(child: SizedBox(height: 16)),
                ],
              ),
              if (widget.loading && widget.histories.isEmpty && error == null)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Center(
                      child: M3LoadingIndicator(
                        color: appearance.statusAvailableColor,
                      ),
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

/// Connects group members with one light guide beneath the folder icon.
class _DesktopGroupBody extends StatelessWidget {
  /// Draws one segment of a group guide while its row is materialized.
  const _DesktopGroupBody({
    required this.appearance,
    required this.child,
    required this.first,
    required this.last,
  });

  final NavigationDrawerAppearance appearance;
  final Widget child;
  final bool first;
  final bool last;

  /// Joins adjacent row segments without retaining an offscreen group column.
  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: <Widget>[
      PositionedDirectional(
        start: 28,
        top: first ? -4 : 0,
        bottom: last ? 6 : 0,
        width: 1,
        child: ColoredBox(color: appearance.itemColor.withValues(alpha: 0.12)),
      ),
      child,
    ],
  );
}
