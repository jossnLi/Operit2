// ignore_for_file: file_names

part of 'DrawerContent.dart';

class _NativeWorkspaceGroup {
  const _NativeWorkspaceGroup({
    required this.key,
    required this.workspaceId,
    required this.name,
    required this.histories,
  });

  final String key;
  final String? workspaceId;
  final String? name;
  final List<core_proxy.ChatHistoryListItem> histories;

  String get label => name ?? '未分组';
  SidebarDirectory get directory =>
      SidebarDirectory.group(workspaceId: workspaceId, groupName: name);
}

enum _GroupQuickAction {
  createChat,
  createGroup,
  organize,
  rename,
  togglePinned,
  dissolve,
}

extension _NativeWorkspaceGroups on _DrawerContentState {
  List<_NativeWorkspaceGroup> _nativeGroups(_WorkspaceSection section) {
    final groups = <String?, List<core_proxy.ChatHistoryListItem>>{};
    final tree = ChatHistoryTree(section.histories);
    // A child follows its parent's group while it belongs to this workspace.
    void addBranch(
      core_proxy.ChatHistoryListItem chat,
      List<core_proxy.ChatHistoryListItem> branch,
    ) {
      branch.add(chat);
      for (final child in tree.children[chat.id]!) {
        addBranch(child, branch);
      }
    }

    for (final root in tree.roots) {
      addBranch(root, groups.putIfAbsent(_normalizedGroupName(root), () => []));
    }
    final result = [
      for (final entry in groups.entries)
        _NativeWorkspaceGroup(
          key: entry.key == null
              ? section.key
              : '${section.key}::group:${entry.key}',
          workspaceId: section.workspaceId,
          name: entry.key,
          histories: entry.value,
        ),
    ];
    return [
      ...result.where((group) => _pinnedDirectories.contains(group.directory)),
      ...result.where((group) => !_pinnedDirectories.contains(group.directory)),
    ];
  }

  String? _normalizedGroupName(core_proxy.ChatHistoryListItem chat) {
    final name = chat.group?.trim();
    return name == null || name.isEmpty ? null : name;
  }

  List<core_proxy.ChatHistoryListItem> _groupMembers(
    _WorkspaceSection section,
    String? name,
  ) => widget.histories
      .where(
        (chat) =>
            _workspaceKey(chat) == section.key &&
            _normalizedGroupName(chat) == name,
      )
      .toList(growable: false);

  Future<void> _runGroupMutation(Future<void> Function() mutation) async {
    if (_groupMutationPending) return;
    _groupMutationPending = true;
    try {
      await mutation();
    } catch (error) {
      if (mounted) {
        _showGroupError(error);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      _groupMutationPending = false;
    }
  }

  Future<String?> _groupNameDialog(
    String title,
    String name, {
    String labelText = '分组名称',
  }) async {
    var value = name;
    return showOperitDialog<String>(
      context: context,
      builder: (context) => OperitDialogScaffold(
        title: title,
        showCloseButton: true,
        actions: [
          OperitDialogButton(label: '取消', onTap: () => Navigator.pop(context)),
          OperitDialogButton(
            label: '确认',
            primary: true,
            onTap: () {
              if (value.trim().isNotEmpty) Navigator.pop(context, value.trim());
            },
          ),
        ],
        child: TextFormField(
          initialValue: name,
          autofocus: true,
          decoration: operitSettingsFieldDecoration(hint: labelText),
          onChanged: (text) => value = text,
          onFieldSubmitted: (text) {
            if (text.trim().isNotEmpty) Navigator.pop(context, text.trim());
          },
        ),
      ),
    );
  }

  void _checkGroupNameAvailable(
    _WorkspaceSection section,
    String name, {
    String? replacing,
  }) {
    final duplicate = widget.histories.any(
      (chat) =>
          _workspaceKey(chat) == section.key &&
          _normalizedGroupName(chat) == name &&
          name != replacing,
    );
    if (duplicate) {
      throw StateError('当前项目已存在分组“$name”');
    }
  }

  Future<void> _createWorkspaceGroup(_WorkspaceSection section) async {
    if (!section.canCreate) {
      _showGroupError(StateError('项目记录缺失，无法新建分组'));
      return;
    }
    final name = await _groupNameDialog('新建分组', '');
    if (name == null || !mounted) return;
    try {
      _checkGroupNameAvailable(section, name);
    } catch (error) {
      _showGroupError(error);
      return;
    }
    await _runGroupMutation(() => _createGroupedConversation(section, name));
  }

  Future<void> _createGroupedConversation(
    _WorkspaceSection section,
    String? name,
  ) async {
    if (!section.canCreate) {
      throw StateError('项目记录缺失，无法新建对话');
    }
    final id = await _chatCoreProxy.createNewChat(
      setAsCurrentChat: false,
      sourceChatId: null,
      parentChatId: null,
      workspaceId: section.workspaceId,
      input: null,
    );
    await _chatCoreProxy.updateChatGroups(chatIds: [id], groupName: name);
    newChatIntroArmed.value = true;
    await _activateChat(id);
  }

  Future<void> _renameWorkspaceGroup(
    _WorkspaceSection section,
    _NativeWorkspaceGroup group,
  ) async {
    final name = group.name;
    final renamed = await _groupNameDialog('重命名分组', name ?? '');
    if (renamed == null || renamed == name || !mounted) return;
    try {
      _checkGroupNameAvailable(section, renamed, replacing: name);
    } catch (error) {
      _showGroupError(error);
      return;
    }
    final members = _groupMembers(section, name);
    await _runGroupMutation(() async {
      await _chatCoreProxy.updateChatGroups(
        chatIds: members.map((chat) => chat.id).toList(growable: false),
        groupName: renamed,
      );
      await _directoryPreferences.moveDirectoryPin(
        from: group.directory,
        to: SidebarDirectory.group(
          workspaceId: section.workspaceId,
          groupName: renamed,
        ),
      );
    });
  }

  /// Deletes every chat inside the implicit ungrouped bucket.
  ///
  /// The bucket cannot be dissolved like a named group, so deleting it is
  /// offered as an explicit, confirmed action instead.
  Future<void> _deleteWorkspaceGroupChats(
    _WorkspaceSection section,
    _NativeWorkspaceGroup group,
  ) async {
    final members = _groupMembers(section, group.name);
    if (members.isEmpty) {
      return;
    }
    final confirmed = await showOperitDialog<bool>(
      context: context,
      builder: (context) => OperitConfirmDialog(
        title: '删除分组',
        message: '将删除该分组下的 ${members.length} 个对话，删除后无法恢复。',
        confirmLabel: '删除',
        cancelLabel: '取消',
        destructive: true,
        confirmValue: true,
        cancelValue: false,
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    await _runGroupMutation(() async {
      var failed = 0;
      for (final chat in members) {
        final deleted = await _chatCoreProxy.deleteChatHistory(chatId: chat.id);
        if (!deleted) {
          failed++;
        }
      }
      await _directoryPreferences.setDirectoryPinned(group.directory, false);
      if (failed > 0 && mounted) {
        _showGroupError(StateError('$failed 个对话被锁定，未能删除'));
      }
    });
  }

  Future<void> _dissolveWorkspaceGroup(
    _WorkspaceSection section,
    _NativeWorkspaceGroup group,
  ) async {
    final members = _groupMembers(section, group.name);
    await _runGroupMutation(() async {
      await _chatCoreProxy.updateChatGroups(
        chatIds: members.map((chat) => chat.id).toList(growable: false),
        groupName: null,
      );
      await _directoryPreferences.setDirectoryPinned(group.directory, false);
    });
  }

  Future<void> _moveWorkspaceGroup(
    core_proxy.ChatHistoryListItem chat,
    String? name,
  ) => _chatCoreProxy.updateChatGroups(chatIds: [chat.id], groupName: name);

  /// Asks the title model for a name and a folder for each ungrouped chat.
  ///
  /// The model reads a short transcript per chat and answers with one JSON row,
  /// so a conversation that already has a decent title still gets filed, and a
  /// conversation whose title is still a provisional file name gets renamed.
  /// Nothing is written until every row is back, and a chat whose round trip
  /// failed keeps its current title and stays in the bucket.
  Future<void> _organizeUngroupedChats(
    _WorkspaceSection section, {
    bool quiet = false,
  }) async {
    if (_groupMutationPending) return;
    final members = _groupMembers(section, null)
        .where((chat) => !chat.locked)
        .toList(growable: false);
    if (members.isEmpty) return;
    final existingGroups = <String>{};
    for (final chat in widget.histories) {
      if (_workspaceKey(chat) != section.key) continue;
      final name = _normalizedGroupName(chat);
      if (name != null) existingGroups.add(name);
    }
    final messenger = ScaffoldMessenger.of(context);
    if (!quiet) {
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Row(
            children: <Widget>[
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text('正在用 AI 整理 ${members.length} 个未分组对话…')),
            ],
          ),
          duration: const Duration(minutes: 3),
        ),
      );
    }
    var renamed = 0;
    var filed = 0;
    var failed = 0;
    _groupMutationPending = true;
    try {
      final raw = await _chatCoreProxy.suggestChatOrganization(
        chatIds: members.map((chat) => chat.id).toList(growable: false),
        existingGroups: existingGroups.toList(growable: false),
      );
      final decoded = jsonDecode(raw);
      final suggestions = decoded is Map<String, dynamic>
          ? decoded['suggestions']
          : null;
      if (suggestions is! List) return;
      for (final suggestion in suggestions) {
        if (suggestion is! Map) continue;
        final chatId = (suggestion['chatId'] as String?)?.trim() ?? '';
        if (chatId.isEmpty) continue;
        if (suggestion['error'] != null) {
          failed++;
          continue;
        }
        final title = (suggestion['title'] as String?)?.trim() ?? '';
        final group = (suggestion['group'] as String?)?.trim() ?? '';
        final currentTitle = (suggestion['currentTitle'] as String?)?.trim();
        if (title.isNotEmpty && title != currentTitle) {
          await _chatCoreProxy.updateChatTitle(chatId: chatId, title: title);
          renamed++;
        }
        if (group.isNotEmpty) {
          await _chatCoreProxy.updateChatGroups(
            chatIds: <String>[chatId],
            groupName: group,
          );
          filed++;
        }
      }
    } catch (error) {
      if (mounted) {
        messenger.hideCurrentSnackBar();
        _showGroupError(error);
      }
      return;
    } finally {
      _groupMutationPending = false;
    }
    if (!mounted) return;
    if (quiet && renamed == 0 && filed == 0) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          failed > 0
              ? '已重命名 $renamed 个、归入 $filed 个分组，$failed 个未能整理'
              : '已重命名 $renamed 个、归入 $filed 个分组',
        ),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  /// Files abandoned conversations once per launch without waiting for a tap.
  ///
  /// The sweep is one pass over a single workspace: organized chats leave the
  /// bucket, so a second launch finds nothing to do, and a failed round trip
  /// simply leaves the row for the manual menu entry.
  void _maybeOrganizeUngroupedChats() {
    if (_organizationSweepStarted || widget.loading) return;
    if (widget.histories.isEmpty) return;
    for (final section in _workspaceSections()) {
      final ungrouped = _groupMembers(
        section,
        null,
      ).where((chat) => !chat.locked).toList(growable: false);
      if (ungrouped.isEmpty) continue;
      _organizationSweepStarted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(_organizeUngroupedChats(section, quiet: true));
      });
      return;
    }
    _organizationSweepStarted = true;
  }

  Future<void> _toggleDirectoryPinned(SidebarDirectory directory) {
    return _runGroupMutation(
      () => _directoryPreferences.setDirectoryPinned(
        directory,
        !_pinnedDirectories.contains(directory),
      ),
    );
  }
}

class _GroupSectionHeader extends StatefulWidget {
  const _GroupSectionHeader({
    super.key,
    required this.group,
    required this.pinned,
    required this.expanded,
    this.compact = false,
    required this.appearance,
    required this.canCreate,
    required this.onToggleExpanded,
    required this.onCreateChat,
    required this.onCreateGroup,
    required this.onOrganize,
    required this.onRename,
    required this.onTogglePinned,
    required this.onDissolve,
    required this.canAcceptDrop,
    required this.onMoveToGroup,
  });

  final _NativeWorkspaceGroup group;
  final bool pinned;
  final bool expanded;
  final bool compact;
  final NavigationDrawerAppearance appearance;
  final bool canCreate;
  final VoidCallback onToggleExpanded;
  final VoidCallback onCreateChat;
  final VoidCallback onCreateGroup;
  final VoidCallback onOrganize;
  final VoidCallback onRename;
  final VoidCallback onTogglePinned;
  final VoidCallback onDissolve;
  final bool Function(core_proxy.ChatHistoryListItem) canAcceptDrop;
  final ValueChanged<core_proxy.ChatHistoryListItem> onMoveToGroup;

  @override
  State<_GroupSectionHeader> createState() => _GroupSectionHeaderState();
}

class _GroupSectionHeaderState extends State<_GroupSectionHeader> {
  void _select(_GroupQuickAction action) {
    switch (action) {
      case _GroupQuickAction.createChat:
        widget.onCreateChat();
      case _GroupQuickAction.createGroup:
        widget.onCreateGroup();
      case _GroupQuickAction.organize:
        widget.onOrganize();
      case _GroupQuickAction.rename:
        widget.onRename();
      case _GroupQuickAction.togglePinned:
        widget.onTogglePinned();
      case _GroupQuickAction.dissolve:
        widget.onDissolve();
    }
  }

  @override
  Widget build(BuildContext context) {
    final appearance = widget.appearance;
    return DragTarget<core_proxy.ChatHistoryListItem>(
      onWillAcceptWithDetails: (details) => widget.canAcceptDrop(details.data),
      onAcceptWithDetails: (details) => widget.onMoveToGroup(details.data),
      builder: (context, candidateData, rejectedData) {
        return Padding(
          padding: EdgeInsetsDirectional.only(
            start: widget.compact ? 18 : 8,
            end: 8,
            top: widget.compact ? 2 : 2,
          ),
          child: SizedBox(
            height: widget.compact ? 26 : 28,
            child: Row(
              children: <Widget>[
                Expanded(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(7),
                      border: candidateData.isEmpty
                          ? null
                          : Border.all(
                              color: appearance.statusAvailableColor.withValues(
                                alpha: 0.55,
                              ),
                            ),
                    ),
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(7),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(7),
                        onTap: widget.onToggleExpanded,
                        child: Padding(
                          padding: const EdgeInsetsDirectional.only(
                            start: 8,
                            end: 4,
                          ),
                          child: Row(
                            children: <Widget>[
                              Icon(
                                widget.expanded
                                    ? OperitIcons.keyboard_arrow_down_rounded
                                    : OperitIcons.chevron_right_rounded,
                                size: widget.compact ? 12 : 13,
                                color: appearance.itemColor.withValues(
                                  alpha: 0.44,
                                ),
                              ),
                              const SizedBox(width: 3),
                              Expanded(
                                child: Text(
                                  widget.group.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: widget.compact ? 11 : 11.5,
                                    height: 1.2,
                                    letterSpacing: 0.1,
                                    fontWeight: FontWeight.w500,
                                    color: appearance.itemColor.withValues(
                                      alpha: widget.compact ? 0.48 : 0.58,
                                    ),
                                  ),
                                ),
                              ),
                              if (widget.pinned) ...<Widget>[
                                const SizedBox(width: 4),
                                Icon(
                                  OperitIcons.push_pin_rounded,
                                  size: 11,
                                  color: appearance.itemColor.withValues(
                                    alpha: 0.55,
                                  ),
                                ),
                              ],
                              if (widget
                                  .group
                                  .histories
                                  .isNotEmpty) ...<Widget>[
                                const SizedBox(width: 6),
                                Text(
                                  '${widget.group.histories.length}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    height: 1.2,
                                    letterSpacing: 0,
                                    fontWeight: FontWeight.w400,
                                    fontFeatures: const <FontFeature>[
                                      FontFeature.tabularFigures(),
                                    ],
                                    color: appearance.itemColor.withValues(
                                      alpha: 0.42,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                _HoverMenuReveal(
                  appearance: appearance,
                  child: SidebarMoreMenuButton<_GroupQuickAction>(
                    compact: true,
                    tooltip: '分组操作',
                    color: appearance.itemColor.withValues(alpha: 0.78),
                    onSelected: _select,
                    actions: <SidebarMenuAction<_GroupQuickAction>>[
                      SidebarMenuAction(
                        value: _GroupQuickAction.createChat,
                        icon: OperitIcons.edit_note_rounded,
                        label: '新建对话',
                        enabled: widget.canCreate,
                      ),
                      SidebarMenuAction(
                        value: _GroupQuickAction.createGroup,
                        icon: OperitIcons.create_new_folder_outlined,
                        label: '新建分组',
                        enabled: widget.canCreate,
                      ),
                      if (widget.group.name == null)
                        SidebarMenuAction(
                          value: _GroupQuickAction.organize,
                          icon: OperitIcons.auto_awesome_rounded,
                          label: 'AI 重命名并分组',
                          enabled: widget.group.histories.isNotEmpty,
                        ),
                      const SidebarMenuAction(
                        value: _GroupQuickAction.rename,
                        icon: OperitIcons.edit_outlined,
                        label: '重命名',
                      ),
                      SidebarMenuAction(
                        value: _GroupQuickAction.togglePinned,
                        icon: widget.pinned
                            ? OperitIcons.push_pin_outlined
                            : OperitIcons.push_pin_rounded,
                        label: widget.pinned ? '取消置顶' : '置顶',
                      ),
                      SidebarMenuAction(
                        value: _GroupQuickAction.dissolve,
                        icon: widget.group.name == null
                            ? OperitIcons.delete_outline_rounded
                            : OperitIcons.folder_off_outlined,
                        label: widget.group.name == null ? '删除分组' : '解散分组',
                        dividerBefore: true,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
