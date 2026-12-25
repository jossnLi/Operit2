// ignore_for_file: file_names

part of 'DrawerContent.dart';

/// Describes one visible tree row without constructing its controls or render objects.
class _SidebarRow {
  /// Keeps identity independent of position when a directory expands or moves.
  const _SidebarRow(this.id, this.build);

  final String id;
  final Widget Function() build;
}

extension _LazyWorkspaceContent on _DrawerContentState {
  /// Renders the quiet 28dp section caption that opens the pinned block.
  Widget _pinnedSectionLabel() => Padding(
    padding: const EdgeInsetsDirectional.only(start: 8, end: 8, top: 4),
    child: SizedBox(
      height: 28,
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Padding(
          padding: const EdgeInsetsDirectional.only(start: 8),
          child: Text(
            '置顶',
            style: TextStyle(
              fontSize: 11.5,
              height: 1.2,
              letterSpacing: 0.2,
              fontWeight: FontWeight.w600,
              color: widget.appearance.itemColor.withValues(alpha: 0.62),
            ),
          ),
        ),
      ),
    ),
  );

  /// Wraps one conversation row with the branch indent and its hairline rail.
  Widget _indentedHistoryRow(
    core_proxy.ChatHistoryListItem chat, {
    required int depth,
    required int childCount,
    required bool childrenExpanded,
  }) {
    final row = _historyRow(
      chat,
      childCount: childCount,
      childrenExpanded: childrenExpanded,
    );
    if (depth == 0) return row;
    return Padding(
      padding: EdgeInsetsDirectional.only(start: 20.0 + (depth - 1) * 14),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: BorderDirectional(
            start: BorderSide(
              color: widget.appearance.dividerColor.withValues(alpha: 0.9),
              width: 1,
            ),
          ),
        ),
        child: row,
      ),
    );
  }

  /// Projects pinned conversations as their own top block, never repeated below.
  Iterable<_SidebarRow> _pinnedHistoryRows() sync* {
    final pinned =
        widget.histories
            .where((history) => history.pinned && _matchesSearch(history))
            .toList()
          ..sort(
            (left, right) => left.displayOrder.compareTo(right.displayOrder),
          );
    if (pinned.isEmpty) return;
    yield _SidebarRow('pinned:label', _pinnedSectionLabel);
    final children = <String, List<core_proxy.ChatHistoryListItem>>{};
    for (final history in widget.histories) {
      final parent = history.parentChatId?.trim();
      if (parent == null || parent.isEmpty) continue;
      children
          .putIfAbsent(parent, () => <core_proxy.ChatHistoryListItem>[])
          .add(history);
    }
    final rows = <_SidebarRow>[];
    void append(core_proxy.ChatHistoryListItem chat, int depth) {
      final kids =
          children[chat.id] ?? const <core_proxy.ChatHistoryListItem>[];
      final open = _expandedChatBranches.contains(chat.id);
      rows.add(
        _SidebarRow(
          'pinned:${chat.id}',
          () => _indentedHistoryRow(
            chat,
            depth: depth,
            childCount: kids.length,
            childrenExpanded: open,
          ),
        ),
      );
      if (!open) return;
      for (final kid in kids) {
        append(kid, depth + 1);
      }
    }

    for (final chat in pinned) {
      append(chat, 0);
    }
    yield* rows;
  }

  /// Shares one recycling sliver across projects, groups, branches, and recent chats.
  Widget _workspaceHistorySliver(
    List<_WorkspaceSection> sections, {
    List<core_proxy.ChatHistoryListItem> recent = const [],
  }) {
    final rows = <_SidebarRow>[
      if (recent.isNotEmpty) ..._recentHistoryRows(recent),
      ..._pinnedHistoryRows(),
      for (var index = 0; index < sections.length; index++)
        ..._workspaceSectionRows(
          sections[index],
          topPadding: widget.conversationsOnly
              ? (index == 0 && recent.isEmpty ? 2 : 12)
              : 0,
        ),
    ];
    final indices = <String, int>{
      for (var index = 0; index < rows.length; index++) rows[index].id: index,
    };
    return SliverList(
      key: const ValueKey('workspace-history-list'),
      delegate: SliverChildBuilderDelegate(
        (context, index) => KeyedSubtree(
          key: ValueKey(rows[index].id),
          child: rows[index].build(),
        ),
        childCount: rows.length,
        findChildIndexCallback: (key) =>
            key is ValueKey<String> ? indices[key.value] : null,
        addAutomaticKeepAlives: false,
      ),
    );
  }

  /// Flattens a project header and only its currently expanded groups.
  /// Keeps collapsed and empty workspaces available as drop destinations.
  Widget _workspaceDropTarget(_WorkspaceSection section, Widget header) {
    final id = section.workspaceId;
    if (id == null || !section.canCreate) return header;
    return DragTarget<core_proxy.ChatHistoryListItem>(
      onWillAcceptWithDetails: (details) =>
          !_groupMutationPending && _workspaceKey(details.data) != section.key,
      onAcceptWithDetails: (details) =>
          unawaited(_moveConversationToWorkspace(details.data, id)),
      builder: (context, candidates, rejected) => DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          color: candidates.isEmpty
              ? null
              : widget.appearance.statusAvailableColor.withValues(alpha: 0.15),
        ),
        child: header,
      ),
    );
  }

  /// Lists workspace sections and rows for the sidebar list.
  Iterable<_SidebarRow> _workspaceSectionRows(
    _WorkspaceSection section, {
    required double topPadding,
  }) sync* {
    final expanded =
        _searchQuery.trim().isNotEmpty ||
        !_collapsedWorkspaces.contains(section.key);
    yield _SidebarRow(
      'header:${section.key}',
      () => Padding(
        padding: EdgeInsets.only(top: topPadding),
        child: _workspaceDropTarget(
          section,
          _WorkspaceHeader(
            key: ValueKey('workspace-header:${section.key}'),
            label: section.label,
            subtitle: section.subtitle,
            unbound: section.workspaceId == null,
            flat: widget.conversationsOnly,
            expanded: expanded,
            count: section.histories.length,
            pinned: _pinnedDirectories.contains(
              SidebarDirectory.workspace(section.workspaceId),
            ),
            appearance: widget.appearance,
            canCreate: section.canCreate,
            onToggleExpanded: () => _toggleWorkspace(section.key),
            onCreateConversation: () =>
                unawaited(_createConversation(workspaceId: section.workspaceId)),
            onCreateGroup: () => unawaited(_createWorkspaceGroup(section)),
            onTogglePinned: () => unawaited(
              _toggleDirectoryPinned(
                SidebarDirectory.workspace(section.workspaceId),
              ),
            ),
            onSettings: section.workspace == null
                ? null
                : () => unawaited(
                    WorkspaceSettingsDialog.show(
                      context,
                      section.workspace!,
                      _chatCoreProxy,
                    ),
                  ),
            onDelete: section.workspaceId == null
                ? null
                : () => unawaited(_deleteWorkspace(section)),
          ),
        ),
      ),
    );
    if (!expanded) return;
    if (section.histories.isEmpty) {
      if (widget.conversationsOnly) {
        yield _SidebarRow(
          'empty:${section.key}',
          () => SidebarStatusText(text: '暂无会话', appearance: widget.appearance),
        );
      }
      return;
    }
    final groups = _nativeGroups(section);
    for (var index = 0; index < groups.length; index++) {
      final group = groups[index];
      final open = !_collapsedGroups.contains(group.key);
      final top = widget.conversationsOnly ? 8.0 : 0.0;
      yield _SidebarRow(
        'group:${group.key}',
        () => Padding(
          padding: EdgeInsets.only(top: top),
          child: _GroupSectionHeader(
            key: ValueKey('workspace-group:${group.key}'),
            group: group,
            pinned: _pinnedDirectories.contains(group.directory),
            expanded: open,
            compact: widget.conversationsOnly,
            appearance: widget.appearance,
            canCreate: section.canCreate,
            onToggleExpanded: () => _toggleGroup(group.key),
            onCreateChat: () => unawaited(
              _runGroupMutation(
                () => _createGroupedConversation(section, group.name),
              ),
            ),
            onCreateGroup: () => unawaited(_createWorkspaceGroup(section)),
            onOrganize: () => unawaited(_organizeUngroupedChats(section)),
            onRename: () => unawaited(_renameWorkspaceGroup(section, group)),
            onTogglePinned: () =>
                unawaited(_toggleDirectoryPinned(group.directory)),
            onDissolve: () => unawaited(
              group.name == null
                  ? _deleteWorkspaceGroupChats(section, group)
                  : _dissolveWorkspaceGroup(section, group),
            ),
            canAcceptDrop: (chat) => _workspaceKey(chat) == section.key,
            onMoveToGroup: (chat) => unawaited(
              _runGroupMutation(() => _moveWorkspaceGroup(chat, group.name)),
            ),
          ),
        ),
      );
      if (open) yield* _workspaceGroupRows(group);
    }
  }

  /// Keeps expansion in the drawer owner while offscreen conversation widgets are disposed.
  Iterable<_SidebarRow> _workspaceGroupRows(_NativeWorkspaceGroup group) sync* {
    final tree = ChatHistoryTree(group.histories);
    final unpinnedRoots = [
      for (final root in tree.roots)
        if (!root.pinned) root,
    ];
    final retained = tree.matching(
      (chat) =>
          chat.pinned ||
          chat.id == widget.currentChatId ||
          widget.activeStreamingChatIds.contains(chat.id),
    );
    final preview = [
      for (var index = 0; index < unpinnedRoots.length; index++)
        if (index < _DrawerContentState._previewLimit ||
            retained.contains(unpinnedRoots[index].id))
          unpinnedRoots[index],
    ];
    final expanded = _expandedWorkspaces.contains(group.key);
    final rows = <_SidebarRow>[];

    /// Appends lightweight row factories for expanded descendants in tree order.
    void append(core_proxy.ChatHistoryListItem chat, int depth) {
      final children = tree.children[chat.id]!;
      final open = _expandedChatBranches.contains(chat.id);
      rows.add(
        _SidebarRow(
          'chat:${chat.id}',
          () => _indentedHistoryRow(
            chat,
            depth: depth,
            childCount: children.length,
            childrenExpanded: open,
          ),
        ),
      );
      if (open) {
        for (final child in children) {
          append(child, depth + 1);
        }
      }
    }

    for (final chat in expanded ? unpinnedRoots : preview) {
      append(chat, 0);
    }
    if (preview.length < unpinnedRoots.length) {
      rows.add(
        _SidebarRow(
          'limit:${group.key}',
          () => Padding(
            padding: EdgeInsetsDirectional.only(
              start: widget.conversationsOnly ? 20 : 0,
            ),
            child: _HistoryLimitButton(
              key: ValueKey('history-limit:${group.key}'),
              icon: expanded
                  ? OperitIcons.expand_less_rounded
                  : OperitIcons.expand_more_rounded,
              label: expanded
                  ? '收起'
                  : '展开更多 ${unpinnedRoots.length - preview.length}',
              workspaceStyle: true,
              flat: widget.conversationsOnly,
              appearance: widget.appearance,
              onClick: () => _togglePreview(group.key),
            ),
          ),
        ),
      );
    }
    for (var index = 0; index < rows.length; index++) {
      final row = rows[index];
      final first = index == 0, last = index == rows.length - 1;
      yield _SidebarRow(
        row.id,
        () => widget.conversationsOnly
            ? _DesktopGroupBody(
                appearance: widget.appearance,
                first: first,
                last: last,
                child: row.build(),
              )
            : row.build(),
      );
    }
  }

  /// Virtualizes recent shortcuts independently of the same chats in their projects.
  Iterable<_SidebarRow> _recentHistoryRows(
    List<core_proxy.ChatHistoryListItem> histories,
  ) sync* {
    yield _SidebarRow('recent:header', _desktopRecentHeader);
    if (_recentHistoryCollapsed) return;
    final expanded = _recentHistoryExpanded;
    for (final chat
        in expanded
            ? histories
            : histories.take(_DrawerContentState._previewLimit)) {
      yield _SidebarRow(
        'recent:${chat.id}',
        () => _historyRow(chat, recent: true, timeLabel: _timeLabelFor(chat)),
      );
    }
    if (histories.length > _DrawerContentState._previewLimit) {
      yield _SidebarRow(
        'recent:limit',
        () => _HistoryLimitButton(
          key: const ValueKey('recent-history-limit'),
          icon: expanded
              ? OperitIcons.expand_less_rounded
              : OperitIcons.expand_more_rounded,
          label: expanded
              ? '收起'
              : '展开更多 ${histories.length - _DrawerContentState._previewLimit}',
          workspaceStyle: true,
          flat: true,
          appearance: widget.appearance,
          onClick: _toggleRecentPreview,
        ),
      );
    }
  }
}
