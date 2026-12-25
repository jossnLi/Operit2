// ignore_for_file: file_names

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import 'package:operit2/ui/common/components/OperitDialog.dart';
import 'package:operit2/ui/theme/OperitInputDecoration.dart';
import 'package:operit_folder_access/operit_folder_access.dart';
import 'package:operit_ui/operit_ui.dart';

import '../../../core/bridge/OperitRuntimeBridge.dart';
import '../../../core/bridge/ProxyCoreRuntimeBridge.dart';
import '../../../core/logging/ClientLogger.dart';
import '../../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../../core/proxy/generated/CoreProxyModels.g.dart' as core_proxy;
import '../../../l10n/generated/app_localizations.dart';
import '../../common/contributions/ChatSidebarTabHost.dart';
import '../../features/chat/viewmodel/ChatSelectionTransition.dart';
import '../../features/chat/viewmodel/ChatMessageLookupRequests.dart';
import '../../features/chat/components/NewChatIntro.dart';
import '../../features/chat/components/workspace/WorkspaceUnbindDialog.dart';
import '../navigation/AppNavigationModels.dart';
import '../layout/SidebarDockController.dart';
import '../layout/NavigationLayoutMetrics.dart';
import '../layout/SidebarDockPreferences.dart';
import '../screens/ScreenRouteRegistry.dart';
import '../../theme/OperitTheme.dart';
import '../../window/DetachedChatWindowLauncher.dart';
import '../../window/OperitWindowPlatform.dart';
import 'CollapsedDrawerContent.dart';
import 'ChatHistoryTree.dart';
import '../../common/components/M3LoadingIndicator.dart';
import 'DrawerContentDialogs.dart';
import 'NavigationDrawerAppearance.dart';
import 'SidebarMoreMenu.dart';
import 'SidebarChatCreation.dart';

part 'DrawerContentGroups.dart';
part 'DrawerContentDesktop.dart';
part 'DrawerContentList.dart';

enum _WorkspaceBindingChoice { existing, folder, create }

class DrawerContent extends StatefulWidget {
  /// Receives generic chat metadata; plugin tabs own all subject-specific views.
  const DrawerContent({
    super.key,
    required this.navigationEntries,
    required this.pluginEntries,
    required this.selectedRouteId,
    required this.appearance,
    required this.histories,
    required this.activeStreamingChatIds,
    required this.currentChatId,
    required this.errorMessage,
    required this.loading,
    required this.onNavigationEntrySelected,
    required this.onConversationActivated,
    this.onCollapseSidebar,
    this.onPluginDockDragChanged,
    this.conversationsOnly = false,
    this.bridge = const ProxyCoreRuntimeBridge(),
  });

  final List<NavigationEntrySpec> navigationEntries;
  final List<NavigationEntrySpec> pluginEntries;
  final String selectedRouteId;
  final NavigationDrawerAppearance appearance;
  final List<core_proxy.ChatHistoryListItem> histories;
  final Set<String> activeStreamingChatIds;
  final String? currentChatId;
  final String? errorMessage;
  final bool loading;
  final ValueChanged<NavigationEntrySpec> onNavigationEntrySelected;
  final VoidCallback onConversationActivated;
  final VoidCallback? onCollapseSidebar;
  final ValueChanged<bool>? onPluginDockDragChanged;
  final OperitRuntimeBridge bridge;

  /// Hides global navigation when hosted beside the fixed desktop rail.
  final bool conversationsOnly;

  /// Creates the native workspace consumer and real registered-tab surface.
  @override
  State<DrawerContent> createState() => _DrawerContentState();
}

class _DrawerContentState extends State<DrawerContent> {
  static const int _previewLimit = 4;
  static final Set<String> _rememberedCollapsedWorkspaces = <String>{};
  final ScrollController _historyScrollController = ScrollController();
  final Set<String> _collapsedWorkspaces = Set<String>.of(
    _rememberedCollapsedWorkspaces,
  );
  final Set<String> _expandedWorkspaces = <String>{};
  final Set<String> _expandedChatBranches = <String>{};
  final Set<String> _collapsedGroups = <String>{};
  Set<SidebarDirectory> _pinnedDirectories = const <SidebarDirectory>{};
  bool _recentHistoryCollapsed = false;
  bool _recentHistoryExpanded = false;
  bool _searchExpanded = false;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  String _searchQuery = '';
  String? _errorMessage;
  bool _groupMutationPending = false;
  bool _organizationSweepStarted = false;
  List<core_proxy.Workspace> _workspaces = const <core_proxy.Workspace>[];
  int _workspaceLoadGeneration = 0;
  StreamSubscription<List<core_proxy.Workspace>>? _workspacesSubscription;
  StreamSubscription<Set<SidebarDirectory>>? _directoryPinsSubscription;

  /// Uses the actual receiving bridge for native conversation operations.
  GeneratedCoreProxyClients get _clients =>
      GeneratedCoreProxyClients(widget.bridge);

  /// Returns the shared canonical chat runtime without creating business managers.
  GeneratedChatRuntimeHolderMainCoreProxy get _chatCoreProxy =>
      _clients.chatRuntimeHolderMain;

  SidebarDockPreferences get _directoryPreferences =>
      SidebarDockPreferences(clients: _clients);

  /// Observes the persisted workspaces the sidebar renders.
  @override
  void initState() {
    super.initState();
    if (widget.conversationsOnly) _collapsedWorkspaces.clear();
    unawaited(_loadWorkspaces());
    _workspacesSubscription = _clients.repositoryWorkspacePreferenceStore
        .allWorkspacesFlow()
        .listen(
          (workspaces) {
            if (!mounted) return;
            setState(() {
              _workspaces = List<core_proxy.Workspace>.unmodifiable(workspaces);
            });
          },
          onError: (Object error) {
            debugPrint('Failed to watch workspaces: $error');
          },
        );
    _directoryPinsSubscription = _directoryPreferences
        .watchDirectoryPins()
        .listen(
          (directories) {
            if (!mounted) return;
            setState(() => _pinnedDirectories = directories);
          },
          onError: (Object error) {
            debugPrint('Failed to watch sidebar directory pins: $error');
            if (mounted) setState(() => _errorMessage = error.toString());
          },
        );
  }

  /// Clears local errors only after fresh canonical drawer state arrives.
  @override
  void didUpdateWidget(covariant DrawerContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.errorMessage != widget.errorMessage) _errorMessage = null;
    if (oldWidget.conversationsOnly != widget.conversationsOnly) {
      _collapsedWorkspaces
        ..clear()
        ..addAll(
          widget.conversationsOnly
              ? const <String>{}
              : _rememberedCollapsedWorkspaces,
        );
    }
    if (_workspaceMembershipFingerprint(oldWidget.histories) !=
        _workspaceMembershipFingerprint(widget.histories)) {
      unawaited(_loadWorkspaces());
    }
    _maybeOrganizeUngroupedChats();
  }

  String _workspaceMembershipFingerprint(
    List<core_proxy.ChatHistoryListItem> histories,
  ) => histories
      .map(
        (history) =>
            '${history.id}:${history.workspaceId ?? ''}:${history.workspaceName ?? ''}',
      )
      .join('|');

  Future<void> _loadWorkspaces() async {
    final generation = ++_workspaceLoadGeneration;
    try {
      final workspaces = await _clients.application
          .workspaceService()
          .listWorkspaces();
      if (!mounted || generation != _workspaceLoadGeneration) return;
      setState(() {
        _workspaces = List<core_proxy.Workspace>.unmodifiable(workspaces);
      });
    } catch (error, stackTrace) {
      debugPrint('Failed to load workspaces: $error\n$stackTrace');
      if (!mounted || generation != _workspaceLoadGeneration) return;
      setState(() => _errorMessage = error.toString());
    }
  }

  /// Releases native controllers without modifying persisted plugin tab selection.
  @override
  void dispose() {
    unawaited(_workspacesSubscription?.cancel());
    unawaited(_directoryPinsSubscription?.cancel());
    _historyScrollController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  Future<void> _showBindWorkspaceDialog(
    core_proxy.ChatHistoryListItem history,
  ) async {
    final chatId = history.id;
    if (chatId.trim().isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('对话 ID 无效')));
      return;
    }
    final choice = await showOperitDialog<_WorkspaceBindingChoice>(
      context: context,
      builder: (context) => OperitDialogScaffold(
        title: '绑定对话到项目',
        maxWidth: 340,
        showCloseButton: true,
        contentPadding: const EdgeInsets.fromLTRB(22, 2, 22, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (_workspaces.any(
              (workspace) =>
                  workspace.id.isNotEmpty &&
                  workspace.id != history.workspaceId,
            ))
              _BindChoiceRow(
                icon: OperitIcons.folder_special_outlined,
                title: '选择已有项目',
                subtitle: '把当前对话移动到已有项目',
                onTap: () =>
                    Navigator.of(context).pop(_WorkspaceBindingChoice.existing),
              ),
            _BindChoiceRow(
              icon: OperitIcons.folder_open_outlined,
              title: '绑定本地文件夹',
              subtitle: '无项目时创建项目，有项目时追加文件夹',
              onTap: () =>
                  Navigator.of(context).pop(_WorkspaceBindingChoice.folder),
            ),
            _BindChoiceRow(
              icon: OperitIcons.create_new_folder_outlined,
              title: '新建空白项目',
              subtitle: '创建内部项目并移动当前对话',
              onTap: () =>
                  Navigator.of(context).pop(_WorkspaceBindingChoice.create),
            ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;

    switch (choice) {
      case _WorkspaceBindingChoice.existing:
        await _showMoveConversationToWorkspaceDialog(history);
      case _WorkspaceBindingChoice.folder:
        final source = await OperitFolderAccess.pickWorkspaceDirectory();
        if (!mounted || source == null) return;
        await _runGroupMutation(
          () => _chatCoreProxy.bindChatToWorkspace(
            chatId: chatId,
            workspace: source.encode(),
          ),
        );
      case _WorkspaceBindingChoice.create:
        final name = await _groupNameDialog('新建项目', '', labelText: '项目名称');
        if (!mounted || name == null) return;
        await _runGroupMutation(() async {
          await _chatCoreProxy.createAndBindWorkspace(
            chatId: chatId,
            name: name,
          );
        });
    }
  }

  /// Opens an existing navigation entry using its exact registered host identity.
  void _openNavigation(String id) {
    final matches = widget.navigationEntries.where(
      (entry) => entry.entryId == id,
    );
    if (matches.length != 1) {
      throw StateError('Unknown or ambiguous navigation entry: $id');
    }
    widget.onNavigationEntrySelected(matches.single);
  }

  /// Runs the original switch, navigation and drawer-close chain after tab validation.
  Future<void> _activateChat(String chatId) async {
    final switchStartedAt = Stopwatch()..start();
    if (mounted) setState(() => _errorMessage = null);
    try {
      if (chatId != widget.currentChatId) ChatSelectionTransition.begin(chatId);
      widget.onConversationActivated();
      await _chatCoreProxy.switchChat(chatId: chatId);
      ClientLogger.v(
        'chat_switch.command_completed chatId=$chatId elapsedMs=${switchStartedAt.elapsedMilliseconds}',
        tag: 'ChatSwitchTrace',
        verboseLevel: VerboseLevel.level2,
      );
    } catch (error, stackTrace) {
      ChatSelectionTransition.complete(chatId);
      debugPrint('Failed to switch chat: $error\n$stackTrace');
      if (mounted) setState(() => _errorMessage = error.toString());
      rethrow;
    }
  }

  /// Creates in an explicit workspace or inherits the native tab's selected binding.
  Future<void> _createConversation({
    String? workspaceId,
    bool inheritWorkspace = false,
  }) async {
    final chatCore = _chatCoreProxy;
    final onActivated = widget.onConversationActivated;
    newChatIntroArmed.value = true;
    if (mounted) setState(() => _errorMessage = null);
    try {
      if (inheritWorkspace) {
        workspaceId = await sidebarNewChatWorkspaceId(
          clients: _clients,
          histories: widget.histories,
          currentChatId: widget.currentChatId,
        );
      }
      await chatCore.createNewChat(
        setAsCurrentChat: true,
        sourceChatId: null,
        parentChatId: null,
        workspaceId: workspaceId,
        input: null,
      );
      onActivated();
    } catch (error) {
      newChatIntroArmed.value = false;
      if (mounted) {
        setState(() => _errorMessage = error.toString());
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    }
  }

  /// Reports native row failures while keeping the selected registered tab intact.
  Future<void> _switchConversation(
    core_proxy.ChatHistoryListItem history,
  ) async {
    try {
      await _activateChat(history.id);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    }
  }

  /// Presents the retained generic conversation-title editor.
  Future<void> _showRenameConversationDialog(
    core_proxy.ChatHistoryListItem history,
  ) async {
    final title = await showOperitDialog<String>(
      context: context,
      useRootNavigator: true,
      builder: (context) {
        return RenameConversationDialog(history: history);
      },
    );
    if (!mounted || title == null) {
      return;
    }
    await _updateConversationTitle(history, title);
  }

  /// Confirms a swipe deletion before calling the canonical conversation API.
  Future<void> _showDeleteConversationDialog(
    core_proxy.ChatHistoryListItem history,
  ) async {
    final confirmed = await showOperitDialog<bool>(
      context: context,
      useRootNavigator: true,
      builder: (context) {
        return DeleteConversationDialog(history: history);
      },
    );
    if (!mounted || confirmed != true) {
      return;
    }
    await _deleteConversation(history);
  }

  /// Shares the host's current theme and desktop launcher with all sidebar tabs.
  Future<void> _openConversationInWindow(
    core_proxy.ChatHistoryListItem history,
  ) => DetachedChatWindowLauncher.openChat(
    chatId: history.id,
    title: history.title,
    themePreferenceSnapshot: OperitTheme.of(context).themePreferenceSnapshot,
  );

  /// Presents native workspace actions for a canonical conversation row.
  Future<void> _showConversationActionDialog(
    core_proxy.ChatHistoryListItem history,
  ) async {
    final canMoveUp = _canMoveConversationRelative(history, -1);
    final canMoveDown = _canMoveConversationRelative(history, 1);
    final action = await showOperitDialog<ConversationAction>(
      context: context,
      useRootNavigator: true,
      builder: (context) {
        return ConversationActionDialog(
          history: history,
          canOpenInWindow: operitSupportsDesktopMultiWindow,
          canMoveUp: canMoveUp,
          canMoveDown: canMoveDown,
          canMoveToWorkspace: _workspaces.any(
            (workspace) => workspace.id != history.workspaceId,
          ),
        );
      },
    );
    if (!mounted || action == null) {
      return;
    }
    switch (action) {
      case ConversationAction.searchMessages:
        await _openMessageLookup(history);
      case ConversationAction.viewFavorites:
        await _openMessageLookup(history, favoritesOnly: true);
      case ConversationAction.openInWindow:
        await _openConversationInWindow(history);
      case ConversationAction.rename:
        await _showRenameConversationDialog(history);
      case ConversationAction.moveUp:
        await _moveConversationRelative(history, -1);
      case ConversationAction.moveDown:
        await _moveConversationRelative(history, 1);
      case ConversationAction.bindWorkspace:
        await _showBindWorkspaceDialog(history);
      case ConversationAction.moveToWorkspace:
        await _showMoveConversationToWorkspaceDialog(history);
      case ConversationAction.togglePinned:
        await _updateConversationPinned(history);
      case ConversationAction.toggleLocked:
        await _updateConversationLocked(history);
      case ConversationAction.promoteToRoot:
        await _runGroupMutation(
          () => _chatCoreProxy.promoteChatToRoot(chatId: history.id),
        );
      case ConversationAction.unbindWorkspace:
        await _showUnbindConversationWorkspaceDialog(history);
      case ConversationAction.delete:
        await _deleteConversation(history);
    }
  }

  Future<void> _openMessageLookup(
    core_proxy.ChatHistoryListItem history, {
    bool favoritesOnly = false,
  }) async {
    try {
      await _activateChat(history.id);
    } catch (_) {
      // Activation already exposes its failure in the sidebar.
      return;
    }
    ChatMessageLookupRequests.open(history.id, favoritesOnly: favoritesOnly);
  }

  Future<void> _showMoveConversationToWorkspaceDialog(
    core_proxy.ChatHistoryListItem history,
  ) async {
    final workspaceId = await showOperitDialog<String>(
      context: context,
      useRootNavigator: true,
      builder: (context) => WorkspacePickerDialog(
        workspaces: _workspaces,
        currentWorkspaceId: history.workspaceId,
      ),
    );
    if (!mounted || workspaceId == null) return;
    await _moveConversationToWorkspace(history, workspaceId);
  }

  /// Persists the workspace selected by the picker or a sidebar drop.
  Future<void> _moveConversationToWorkspace(
    core_proxy.ChatHistoryListItem history,
    String workspaceId,
  ) {
    return _runGroupMutation(
      () => _chatCoreProxy.moveChatToWorkspace(
        chatId: history.id,
        workspaceId: workspaceId,
      ),
    );
  }

  Future<void> _deleteWorkspace(_WorkspaceSection section) async {
    final workspaceId = section.workspaceId;
    if (workspaceId == null || _groupMutationPending) return;
    final confirmed = await showOperitDialog<bool>(
      context: context,
      builder: (context) => DeleteWorkspaceDialog(
        name: section.label,
        recordMissing: !section.canCreate,
      ),
    );
    if (!mounted || confirmed != true) return;
    await _runGroupMutation(() async {
      await _chatCoreProxy.deleteWorkspace(workspaceId: workspaceId);
      await _directoryPreferences.setDirectoryPinned(
        SidebarDirectory.workspace(workspaceId),
        false,
      );
      if (!mounted) return;
      setState(() {
        _collapsedWorkspaces.remove(section.key);
        _rememberedCollapsedWorkspaces.remove(section.key);
        _expandedWorkspaces.remove(section.key);
      });
      await _loadWorkspaces();
    });
  }

  /// Lets a conversation detach an exact workspace binding even when its record is missing.
  Future<void> _showUnbindConversationWorkspaceDialog(
    core_proxy.ChatHistoryListItem history,
  ) async {
    await showOperitDialog<void>(
      context: context,
      useRootNavigator: true,
      builder: (dialogContext) => WorkspaceUnbindDialog(
        onUnbindWorkspace: () async {
          final currentHistory = widget.histories
              .where((chat) => chat.id == history.id)
              .single;
          if (currentHistory.workspaceId != history.workspaceId) {
            throw StateError(
              AppLocalizations.of(dialogContext)!.workspaceUnbindChanged,
            );
          }
          await _chatCoreProxy.unbindChatFromWorkspace(chatId: history.id);
        },
      ),
    );
  }

  /// Deletes a conversation and reports a policy refusal in the drawer.
  Future<void> _deleteConversation(
    core_proxy.ChatHistoryListItem history,
  ) async {
    setState(() {
      _errorMessage = null;
    });
    try {
      final deleted = await _chatCoreProxy.deleteChatHistory(
        chatId: history.id,
      );
      if (deleted || !mounted) {
        return;
      }
      final l10n = AppLocalizations.of(context)!;
      setState(() {
        _errorMessage = l10n.chatLockedCannotDelete;
      });
    } catch (error, stackTrace) {
      debugPrint('Failed to delete chat history: $error\n$stackTrace');
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = error.toString();
      });
    }
  }

  /// Commits only the native conversation title through its existing runtime operation.
  Future<void> _updateConversationTitle(
    core_proxy.ChatHistoryListItem history,
    String title,
  ) async {
    final normalizedTitle = title.trim();
    if (normalizedTitle.isEmpty || normalizedTitle == history.title) {
      return;
    }
    setState(() {
      _errorMessage = null;
    });
    try {
      await _chatCoreProxy.updateChatTitle(
        chatId: history.id,
        title: normalizedTitle,
      );
    } catch (error, stackTrace) {
      debugPrint('Failed to update chat title: $error\n$stackTrace');
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = error.toString();
      });
    }
  }

  Future<void> _updateConversationPinned(
    core_proxy.ChatHistoryListItem history,
  ) async {
    setState(() {
      _errorMessage = null;
    });
    try {
      await _chatCoreProxy.updateChatPinned(
        chatId: history.id,
        pinned: !history.pinned,
      );
    } catch (error, stackTrace) {
      debugPrint('Failed to update chat pinned state: $error\n$stackTrace');
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = error.toString();
      });
    }
  }

  Future<void> _updateConversationLocked(
    core_proxy.ChatHistoryListItem history,
  ) async {
    setState(() {
      _errorMessage = null;
    });
    try {
      await _chatCoreProxy.updateChatLocked(
        chatId: history.id,
        locked: !history.locked,
      );
    } catch (error, stackTrace) {
      debugPrint('Failed to update chat locked state: $error\n$stackTrace');
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = error.toString();
      });
    }
  }

  /// Groups unbound conversations together and preserves bound workspace identities.
  String _workspaceKey(core_proxy.ChatHistoryListItem history) {
    final id = history.workspaceId?.trim();
    return id == null || id.isEmpty ? 'workspace:unbound' : 'workspace:$id';
  }

  /// Distinguishes missing workspace records from conversations without a binding.
  String _workspaceLabel(core_proxy.ChatHistoryListItem history) {
    final id = history.workspaceId?.trim();
    if (id == null || id.isEmpty) {
      return '未关联项目';
    }
    final name = history.workspaceName?.trim();
    if (name == null || name.isEmpty) {
      return '项目记录缺失';
    }
    return name;
  }

  /// Formats the native update stamp as the short right-aligned row label.
  String _timeLabelFor(core_proxy.ChatHistoryListItem history) {
    final parsed = DateTime.tryParse(history.updatedAt.trim());
    if (parsed == null) return '';
    final local = parsed.toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(local.year, local.month, local.day);
    final diff = today.difference(day).inDays;
    String pad(int value) => value.toString().padLeft(2, '0');
    if (diff <= 0) return '${pad(local.hour)}:${pad(local.minute)}';
    if (diff == 1) return '昨天';
    if (diff < 7) {
      const weekdays = <String>['一', '二', '三', '四', '五', '六', '日'];
      return '周${weekdays[local.weekday - 1]}';
    }
    if (diff < 14) return '上周';
    return '${local.month}月${local.day}日';
  }

  bool _matchesSearch(core_proxy.ChatHistoryListItem history) {
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return true;
    return history.title.toLowerCase().contains(query);
  }

  /// Projects persisted workspaces first, then places canonical chats inside them.
  List<_WorkspaceSection> _workspaceSections() {
    final filtering = _searchQuery.trim().isNotEmpty;
    final historiesByWorkspace =
        <String?, List<core_proxy.ChatHistoryListItem>>{};
    for (final history in widget.histories) {
      if (filtering && !_matchesSearch(history)) continue;
      final workspaceId = history.workspaceId?.trim();
      historiesByWorkspace
          .putIfAbsent(
            workspaceId == null || workspaceId.isEmpty ? null : workspaceId,
            () => <core_proxy.ChatHistoryListItem>[],
          )
          .add(history);
    }

    final matchingIds = <String>{
      for (final histories in historiesByWorkspace.values)
        for (final history in histories) history.id,
    };
    final sections = <_WorkspaceSection>[];
    final unbound =
        historiesByWorkspace[null] ?? const <core_proxy.ChatHistoryListItem>[];
    if (unbound.any((history) => matchingIds.contains(history.id))) {
      final section = _WorkspaceSection(
        key: 'workspace:unbound',
        label: '未关联项目',
        canCreate: true,
      );
      section.histories.addAll(
        unbound.where((history) => matchingIds.contains(history.id)),
      );
      sections.add(section);
    }

    final knownWorkspaceIds = <String>{};
    for (final workspace in _workspaces) {
      final workspaceId = workspace.id.trim();
      if (workspaceId.isEmpty) continue;
      knownWorkspaceIds.add(workspaceId);
      final histories =
          historiesByWorkspace[workspaceId] ??
          const <core_proxy.ChatHistoryListItem>[];
      if (filtering && histories.isEmpty) continue;
      final section = _WorkspaceSection(
        key: 'workspace:$workspaceId',
        label: workspace.name,
        workspaceId: workspaceId,
        workspace: workspace,
        subtitle: workspace.folders.isEmpty
            ? null
            : workspace.folders.first.path,
        canCreate: true,
      );
      section.histories.addAll(histories);
      sections.add(section);
    }

    for (final entry in historiesByWorkspace.entries) {
      final workspaceId = entry.key;
      if (workspaceId == null || knownWorkspaceIds.contains(workspaceId)) {
        continue;
      }
      final visibleHistories = entry.value.where(
        (history) => matchingIds.contains(history.id),
      );
      if (visibleHistories.isEmpty) continue;
      final first = entry.value.first;
      final section = _WorkspaceSection(
        key: _workspaceKey(first),
        label: _workspaceLabel(first),
        workspaceId: workspaceId,
        canCreate: false,
      );
      section.histories.addAll(visibleHistories);
      sections.add(section);
    }
    return [
      ...sections.where(
        (section) => _pinnedDirectories.contains(
          SidebarDirectory.workspace(section.workspaceId),
        ),
      ),
      ...sections.where(
        (section) => !_pinnedDirectories.contains(
          SidebarDirectory.workspace(section.workspaceId),
        ),
      ),
    ];
  }

  void _showGroupError(Object error) =>
      setState(() => _errorMessage = error.toString());

  /// Remembers workspace expansion without retaining deleted domain grouping state.
  void _toggleWorkspace(String key) => setState(() {
    if (!_collapsedWorkspaces.remove(key)) _collapsedWorkspaces.add(key);
    if (!widget.conversationsOnly) {
      _rememberedCollapsedWorkspaces
        ..clear()
        ..addAll(_collapsedWorkspaces);
    }
  });

  /// Expands the native preview independently of its workspace header collapse state.
  void _togglePreview(String key) => setState(() {
    if (!_expandedWorkspaces.remove(key)) _expandedWorkspaces.add(key);
  });

  /// Stores group expansion outside the recycled row widgets.
  void _toggleGroup(String key) => setState(() {
    if (!_collapsedGroups.remove(key)) _collapsedGroups.add(key);
  });

  void _toggleRecentHistory() => setState(() {
    _recentHistoryCollapsed = !_recentHistoryCollapsed;
  });

  void _toggleRecentPreview() => setState(() {
    _recentHistoryExpanded = !_recentHistoryExpanded;
  });

  /// Limits native reordering to conversations within the same workspace.
  bool _canMoveConversationRelative(
    core_proxy.ChatHistoryListItem history,
    int delta,
  ) {
    final index = widget.histories.indexWhere((item) => item.id == history.id);
    final target = index + delta;
    return index >= 0 &&
        target >= 0 &&
        target < widget.histories.length &&
        _workspaceKey(history) == _workspaceKey(widget.histories[target]);
  }

  /// Moves a native workspace row without reading a role or plugin selection field.
  Future<void> _moveConversationRelative(
    core_proxy.ChatHistoryListItem history,
    int delta,
  ) async {
    if (!_canMoveConversationRelative(history, delta)) return;
    final index = widget.histories.indexWhere((item) => item.id == history.id);
    final reordered = List<core_proxy.ChatHistoryListItem>.of(widget.histories);
    reordered.insert(index + delta, reordered.removeAt(index));
    await _saveOrder(reordered, history);
  }

  /// Reorders within a workspace or changes the binding across workspaces.
  Future<void> _moveConversationTo(
    core_proxy.ChatHistoryListItem moved,
    core_proxy.ChatHistoryListItem target,
  ) async {
    if (moved.id == target.id) {
      return;
    }
    if (_workspaceKey(moved) != _workspaceKey(target)) {
      final targetWorkspaceId = target.workspaceId?.trim();
      if (targetWorkspaceId != null && targetWorkspaceId.isNotEmpty) {
        return _moveConversationToWorkspace(moved, targetWorkspaceId);
      }
      return;
    }
    final from = widget.histories.indexWhere((item) => item.id == moved.id);
    final to = widget.histories.indexWhere((item) => item.id == target.id);
    if (from < 0 || to < 0) {
      throw StateError('The reordered conversation is no longer present.');
    }
    final reordered = List<core_proxy.ChatHistoryListItem>.of(widget.histories);
    reordered.insert(to, reordered.removeAt(from));
    await _runGroupMutation(() => _saveOrder(reordered, moved));
  }

  /// Persists native ordering through the generic canonical conversation operation.
  Future<void> _saveOrder(
    List<core_proxy.ChatHistoryListItem> reordered,
    core_proxy.ChatHistoryListItem moved,
  ) async {
    try {
      await _chatCoreProxy.updateChatOrder(
        reorderedHistories: reordered,
        movedItem: moved,
      );
    } catch (error) {
      if (mounted) setState(() => _errorMessage = error.toString());
    }
  }

  bool get _isChatRouteSelected =>
      widget.selectedRouteId ==
      ScreenRouteRegistry.routeIdOf(ScreenRouteRegistry.aiChat);

  /// Builds a native row with the original pin, lock, title, delete and detached-window actions.
  Widget _historyRow(
    core_proxy.ChatHistoryListItem history, {
    bool recent = false,
    int childCount = 0,
    bool childrenExpanded = false,
    String? timeLabel,
  }) => ConversationDrawerItem(
    key: ValueKey('${recent ? 'recent' : 'workspace'}-chat:${history.id}'),
    history: history,
    title: history.title,
    selected: _isChatRouteSelected && widget.currentChatId == history.id,
    isRunning: widget.activeStreamingChatIds.contains(history.id),
    appearance: widget.appearance,
    nested: false,
    childToggle: childCount == 0
        ? null
        : Tooltip(
            message: childrenExpanded ? '收起子会话' : '展开子会话（$childCount）',
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(5),
              child: InkWell(
                key: ValueKey('chat-children:${history.id}'),
                borderRadius: BorderRadius.circular(5),
                onTap: () => setState(() {
                  if (!_expandedChatBranches.remove(history.id)) {
                    _expandedChatBranches.add(history.id);
                  }
                }),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1,
                  ),
                  child: Text(
                    childrenExpanded ? '−$childCount' : '+$childCount',
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.3,
                      letterSpacing: 0,
                      color: widget.appearance.itemColor.withValues(
                        alpha: 0.70,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
    timeLabel: timeLabel ?? _timeLabelFor(history),
    workspaceStyle: true,
    onClick: () => unawaited(_switchConversation(history)),
    onSearchMessages: () => unawaited(_openMessageLookup(history)),
    onViewFavorites: () =>
        unawaited(_openMessageLookup(history, favoritesOnly: true)),
    onRename: () => unawaited(_showRenameConversationDialog(history)),
    onBindWorkspace: () => unawaited(_showBindWorkspaceDialog(history)),
    onTogglePinned: () => unawaited(_updateConversationPinned(history)),
    onToggleLocked: () => unawaited(_updateConversationLocked(history)),
    onDelete: () => unawaited(_deleteConversation(history)),
    onSwipeDelete: () => unawaited(_showDeleteConversationDialog(history)),
    onLongPress: () => unawaited(_showConversationActionDialog(history)),
    canDetach: operitSupportsDesktopMultiWindow,
    onDetach: () => unawaited(
      DetachedChatWindowLauncher.openChat(
        chatId: history.id,
        title: history.title,
        themePreferenceSnapshot: OperitTheme.of(
          context,
        ).themePreferenceSnapshot,
      ).catchError((Object error, StackTrace stackTrace) {
        if (mounted) setState(() => _errorMessage = error.toString());
      }),
    ),
    onMoveTo: (moved) {
      if (recent) return;
      unawaited(_moveConversationTo(moved, history));
    },
    canAcceptDrop: (moved) =>
        !recent &&
        !_groupMutationPending &&
        (_workspaceKey(moved) == _workspaceKey(history) ||
            _workspaces.any(
              (workspace) => workspace.id.trim() == history.workspaceId?.trim(),
            )),
  );

  void _openSearch() {
    setState(() => _searchExpanded = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocusNode.requestFocus();
    });
  }

  void _closeSearch() {
    _searchController.clear();
    _searchFocusNode.unfocus();
    setState(() {
      _searchExpanded = false;
      _searchQuery = '';
    });
  }

  Widget _sidebarHeader(Widget tabs) {
    final onCollapse = widget.onCollapseSidebar;
    final desktopHeader = useTabletLayoutForContext(context);
    final topPadding = MediaQuery.paddingOf(context).top;
    final appearance = widget.appearance;
    final header = Padding(
      padding: EdgeInsetsDirectional.only(
        start: 14,
        end: 10,
        top: desktopHeader ? topPadding : topPadding + 6,
      ),
      child: SizedBox(
        height: 54,
        child: _searchExpanded
            ? Center(
                child: Container(
                  height: 36,
                  decoration: BoxDecoration(
                    color: appearance.selectedContainerColor.withValues(
                      alpha: 0.72,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  padding: const EdgeInsetsDirectional.only(start: 10, end: 4),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        OperitIcons.search_rounded,
                        size: 15,
                        color: appearance.itemColor.withValues(alpha: 0.56),
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: TextField(
                          key: const ValueKey('sidebar-search-input'),
                          controller: _searchController,
                          focusNode: _searchFocusNode,
                          onChanged: (value) =>
                              setState(() => _searchQuery = value),
                          style: TextStyle(
                            fontSize: 13,
                            color: appearance.titleColor,
                          ),
                          decoration: InputDecoration(
                            isDense: true,
                            filled: false,
                            contentPadding: EdgeInsets.zero,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            hintText: '搜索会话...',
                            hintStyle: TextStyle(
                              fontSize: 13,
                              color: appearance.itemColor.withValues(
                                alpha: 0.45,
                              ),
                            ),
                          ),
                        ),
                      ),
                      _DrawerHeaderButton(
                        icon: OperitIcons.close_rounded,
                        tooltip: '关闭搜索',
                        appearance: appearance,
                        onClick: _closeSearch,
                      ),
                    ],
                  ),
                ),
              )
            : Row(
                children: <Widget>[
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: tabs,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  _DrawerHeaderButton(
                    icon: OperitIcons.search_rounded,
                    tooltip: '搜索会话',
                    appearance: appearance,
                    onClick: _openSearch,
                  ),
                  _DrawerHeaderButton(
                    icon: OperitIcons.add_rounded,
                    tooltip: '新建对话',
                    appearance: appearance,
                    onClick: () =>
                        unawaited(_createConversation(inheritWorkspace: true)),
                  ),
                  if (onCollapse != null)
                    _DrawerHeaderButton(
                      icon: OperitIcons.chevron_left_rounded,
                      tooltip: widget.conversationsOnly ? '收起会话列表' : '收起侧边栏',
                      appearance: appearance,
                      onClick: onCollapse,
                    ),
                ],
              ),
      ),
    );
    return desktopHeader
        ? SizedBox(height: topPadding + 54, child: header)
        : header;
  }

  /// Adds plugin navigation to the native workspace's existing scrolling surface.
  List<Widget> _pluginNavigationSlivers() => <Widget>[
    if (!widget.conversationsOnly && widget.pluginEntries.isNotEmpty)
      SliverToBoxAdapter(child: _pluginNavigationContent()),
  ];

  /// Sizes plugin navigation to its content for the owning sidebar scroll.
  Widget _pluginNavigationContent() => Column(
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      const SizedBox(height: 10),
      for (final entry in widget.pluginEntries)
        PluginNavigationDrawerItem(
          key: ValueKey(entry.entryId),
          entry: entry,
          selected: widget.selectedRouteId == entry.routeId,
          appearance: widget.appearance,
          onClick: () => widget.onNavigationEntrySelected(entry),
          onDockDragChanged: widget.onPluginDockDragChanged,
        ),
      SidebarDockEndDropTarget(
        controller: SidebarDockScope.maybeOf(context),
        location: SidebarDockLocation.primary,
        height: 18,
      ),
    ],
  );

  /// Uses the original native sliver layout, with no plugin UI route or loading substitution.
  Widget _workspaceContent(BuildContext context, {Widget? tabs}) {
    if (widget.conversationsOnly) {
      return _desktopWorkspaceContent(context, tabs: tabs);
    }
    final sections = _workspaceSections();
    final error = _errorMessage ?? widget.errorMessage;
    return Stack(
      children: <Widget>[
        CustomScrollView(
          controller: _historyScrollController,
          key: const PageStorageKey<String>('drawer-history-scroll'),
          primary: false,
          slivers: <Widget>[
            if (tabs != null) SliverToBoxAdapter(child: _sidebarHeader(tabs)),
            if (error != null)
              SliverToBoxAdapter(
                child: SidebarStatusText(
                  text: error,
                  appearance: widget.appearance,
                ),
              ),
            _workspaceHistorySliver(sections),
            if (sections.isEmpty && !widget.loading)
              SliverToBoxAdapter(
                child: SidebarStatusText(
                  text: _searchQuery.trim().isNotEmpty ? '未找到匹配的会话' : '暂无会话',
                  appearance: widget.appearance,
                ),
              ),
            ..._pluginNavigationSlivers(),
            const SliverToBoxAdapter(child: SizedBox(height: 16)),
          ],
        ),
        if (widget.loading && widget.histories.isEmpty && error == null)
          Positioned.fill(
            child: IgnorePointer(
              child: Center(
                child: M3LoadingIndicator(
                  color: widget.appearance.statusAvailableColor,
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// Keeps global navigation outside plugin content while embedding the real tab host.
  @override
  Widget build(BuildContext context) {
    final theme = OperitTheme.of(context);
    return Column(
      children: <Widget>[
        Expanded(
          child: ChatSidebarTabHost(
            clients: _clients,
            chats: widget.histories,
            currentChatId: _isChatRouteSelected ? widget.currentChatId : null,
            activeStreamingChatIds: widget.activeStreamingChatIds,
            headerBuilder: (context, tabs) => Column(
              children: <Widget>[
                _sidebarHeader(tabs),
                const SizedBox(height: 12),
              ],
            ),
            workspaceBuilder: _workspaceContent,
            workspaceWithTabsBuilder: (context, tabs) =>
                _workspaceContent(context, tabs: tabs),
            pluginFooter:
                widget.conversationsOnly || widget.pluginEntries.isEmpty
                ? null
                : _pluginNavigationContent(),
            onActivateChat: _activateChat,
            onOpenChatInWindow: operitSupportsDesktopMultiWindow
                ? _openConversationInWindow
                : null,
          ),
        ),
        if (!widget.conversationsOnly)
          _DrawerFooter(
            appearance: widget.appearance,
            settingsSelected:
                widget.selectedRouteId ==
                ScreenRouteRegistry.routeIdOf(ScreenRouteRegistry.settings),
            packagesSelected:
                widget.selectedRouteId ==
                ScreenRouteRegistry.routeIdOf(
                  ScreenRouteRegistry.packageManager,
                ),
            darkThemeActive: theme.isDark(context),
            onOpenSettings: () => _openNavigation('main.settings'),
            onOpenPackages: () => _openNavigation('main.package_manager'),
            onToggleTheme: () => theme.toggle(context),
          ),
      ],
    );
  }
}

/// Quiet 34dp header action used by the drawer chrome.
class _DrawerHeaderButton extends StatelessWidget {
  const _DrawerHeaderButton({
    required this.icon,
    required this.tooltip,
    required this.appearance,
    required this.onClick,
  });

  final IconData icon;
  final String tooltip;
  final NavigationDrawerAppearance appearance;
  final VoidCallback onClick;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: SizedBox(
        width: 34,
        height: 34,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onClick,
            child: Center(
              child: Icon(
                icon,
                size: 17,
                color: appearance.itemColor.withValues(alpha: 0.78),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Single-row footer: the settings entry plus the secondary utility actions.
class _DrawerFooter extends StatelessWidget {
  const _DrawerFooter({
    required this.appearance,
    required this.settingsSelected,
    required this.packagesSelected,
    required this.darkThemeActive,
    required this.onOpenSettings,
    required this.onOpenPackages,
    required this.onToggleTheme,
  });

  final NavigationDrawerAppearance appearance;
  final bool settingsSelected;
  final bool packagesSelected;
  final bool darkThemeActive;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenPackages;
  final VoidCallback onToggleTheme;

  @override
  Widget build(BuildContext context) {
    final color = appearance.itemColor.withValues(
      alpha: settingsSelected ? 0.95 : 0.78,
    );
    return SizedBox(
      height: 52,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 8, end: 6),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: onOpenSettings,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(start: 8),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          OperitIcons.settings_outlined,
                          size: 16,
                          color: color,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '设置',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.2,
                              fontWeight: FontWeight.w500,
                              color: color,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            _DrawerFooterIcon(
              icon: OperitIcons.extension_outlined,
              tooltip: '包管理',
              appearance: appearance,
              active: packagesSelected,
              onClick: onOpenPackages,
            ),
            _DrawerFooterIcon(
              icon: darkThemeActive
                  ? OperitIcons.light_mode_outlined
                  : OperitIcons.dark_mode_outlined,
              tooltip: darkThemeActive ? '切换白天模式' : '切换黑夜模式',
              appearance: appearance,
              onClick: onToggleTheme,
            ),
          ],
        ),
      ),
    );
  }
}

class _DrawerFooterIcon extends StatelessWidget {
  const _DrawerFooterIcon({
    required this.icon,
    required this.tooltip,
    required this.appearance,
    required this.onClick,
    this.active = false,
  });

  final IconData icon;
  final String tooltip;
  final NavigationDrawerAppearance appearance;
  final VoidCallback onClick;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: SizedBox(
        width: 34,
        height: 34,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onClick,
            child: Center(
              child: Icon(
                icon,
                size: 16,
                color: appearance.itemColor.withValues(
                  alpha: active ? 0.95 : 0.66,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WorkspaceSection {
  /// Retains complete native conversation rows for grouping, preview and search.
  _WorkspaceSection({
    required this.key,
    required this.label,
    this.workspaceId,
    this.workspace,
    this.subtitle,
    required this.canCreate,
  });
  final String key;
  final String label;
  final String? workspaceId;
  final core_proxy.Workspace? workspace;
  final String? subtitle;
  final bool canCreate;
  final List<core_proxy.ChatHistoryListItem> histories =
      <core_proxy.ChatHistoryListItem>[];
}

enum _WorkspaceQuickAction { createChat, createGroup, settings, togglePinned, delete }

class _WorkspaceHeader extends StatelessWidget {
  const _WorkspaceHeader({
    super.key,
    required this.label,
    this.subtitle,
    this.unbound = false,
    this.flat = false,
    this.count = 0,
    required this.pinned,
    required this.expanded,
    required this.appearance,
    required this.canCreate,
    required this.onToggleExpanded,
    required this.onCreateConversation,
    required this.onCreateGroup,
    required this.onTogglePinned,
    this.onSettings,
    this.onDelete,
  });

  final String label;
  final String? subtitle;
  final bool unbound;
  final bool flat;
  final int count;
  final bool pinned;
  final bool expanded;
  final NavigationDrawerAppearance appearance;
  final bool canCreate;
  final VoidCallback onToggleExpanded;
  final VoidCallback onCreateConversation;
  final VoidCallback onCreateGroup;
  final VoidCallback onTogglePinned;
  final VoidCallback? onSettings;
  final VoidCallback? onDelete;

  void _select(_WorkspaceQuickAction action) {
    switch (action) {
      case _WorkspaceQuickAction.createChat:
        onCreateConversation();
      case _WorkspaceQuickAction.createGroup:
        onCreateGroup();
      case _WorkspaceQuickAction.settings:
        onSettings?.call();
      case _WorkspaceQuickAction.togglePinned:
        onTogglePinned();
      case _WorkspaceQuickAction.delete:
        onDelete?.call();
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsetsDirectional.only(start: 8, end: 8, top: flat ? 0 : 4),
    child: SizedBox(
      height: flat ? 28 : 30,
      child: Row(
        children: <Widget>[
          Expanded(
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(7),
              child: InkWell(
                borderRadius: BorderRadius.circular(7),
                onTap: onToggleExpanded,
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(start: 8, end: 4),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        expanded
                            ? OperitIcons.keyboard_arrow_down_rounded
                            : OperitIcons.chevron_right_rounded,
                        size: flat ? 13 : 14,
                        color: appearance.itemColor.withValues(alpha: 0.52),
                      ),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Tooltip(
                          message: subtitle?.trim().isNotEmpty == true
                              ? subtitle!
                              : unbound
                              ? '未关联项目的会话'
                              : label,
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: flat ? 11.5 : 12.5,
                              height: 1.2,
                              letterSpacing: 0.1,
                              fontWeight: FontWeight.w600,
                              color: appearance.itemColor.withValues(
                                alpha: flat ? 0.62 : 0.72,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (pinned) ...<Widget>[
                        const SizedBox(width: 4),
                        Icon(
                          OperitIcons.push_pin_rounded,
                          size: 11,
                          color: appearance.itemColor.withValues(alpha: 0.55),
                        ),
                      ],
                      if (count > 0) ...<Widget>[
                        const SizedBox(width: 6),
                        Text(
                          '$count',
                          style: TextStyle(
                            fontSize: 11.5,
                            height: 1.2,
                            letterSpacing: 0,
                            fontWeight: FontWeight.w400,
                            fontFeatures: const <FontFeature>[
                              FontFeature.tabularFigures(),
                            ],
                            color: appearance.itemColor.withValues(
                              alpha: flat ? 0.42 : 0.52,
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
          _HoverMenuReveal(
            appearance: appearance,
            child: _WorkspaceActionsMenu(
              appearance: appearance,
              pinned: pinned,
              canCreate: canCreate,
              onSelected: _select,
              canSettings: onSettings != null,
              canDelete: onDelete != null,
            ),
          ),
        ],
      ),
    ),
  );
}

/// Fades a section menu in on pointer hover while keeping it reachable on touch.
class _HoverMenuReveal extends StatefulWidget {
  const _HoverMenuReveal({required this.appearance, required this.child});

  final NavigationDrawerAppearance appearance;
  final Widget child;

  @override
  State<_HoverMenuReveal> createState() => _HoverMenuRevealState();
}

class _HoverMenuRevealState extends State<_HoverMenuReveal> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final platform = Theme.of(context).platform;
    final touchPlatform =
        platform == TargetPlatform.android || platform == TargetPlatform.iOS;
    final show = _hovered || touchPlatform;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 140),
        opacity: show ? 1 : 0,
        child: IgnorePointer(ignoring: !show, child: widget.child),
      ),
    );
  }
}

class _HistoryLimitButton extends StatelessWidget {
  /// Creates the inline control for a group's conversation preview.
  const _HistoryLimitButton({
    super.key,
    required this.icon,
    required this.label,
    required this.workspaceStyle,
    this.flat = false,
    required this.appearance,
    required this.onClick,
  });

  final IconData icon;
  final String label;
  final bool workspaceStyle;
  final bool flat;
  final NavigationDrawerAppearance appearance;
  final VoidCallback onClick;

  /// Renders the reversible preview toggle inline with its conversation group.
  @override
  Widget build(BuildContext context) {
    if (flat) {
      return Padding(
        padding: const EdgeInsetsDirectional.only(start: 28.5, end: 12),
        child: TextButton(
          onPressed: onClick,
          style: TextButton.styleFrom(
            padding: EdgeInsets.zero,
            alignment: AlignmentDirectional.centerStart,
            minimumSize: const Size(0, 26),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            foregroundColor: appearance.itemColor.withValues(alpha: 0.6),
            textStyle: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w400,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 3),
              Icon(icon, size: 14),
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: EdgeInsetsDirectional.only(
        start: workspaceStyle ? 28 : 56,
        end: 12,
        top: 2,
      ),
      child: TextButton.icon(
        onPressed: onClick,
        icon: Icon(
          icon,
          size: 13,
          color: appearance.itemColor.withValues(alpha: 0.50),
        ),
        iconAlignment: IconAlignment.end,
        label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        style: TextButton.styleFrom(
          padding: EdgeInsets.zero,
          alignment: Alignment.centerLeft,
          minimumSize: const Size(0, 26),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          foregroundColor: appearance.itemColor.withValues(alpha: 0.50),
          textStyle: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w400,
            letterSpacing: 0,
          ),
        ),
      ),
    );
  }
}

class _WorkspaceActionsMenu extends StatelessWidget {
  const _WorkspaceActionsMenu({
    required this.appearance,
    required this.pinned,
    required this.canCreate,
    required this.canSettings,
    required this.canDelete,
    required this.onSelected,
  });

  final NavigationDrawerAppearance appearance;
  final bool pinned;
  final bool canCreate;
  final bool canSettings;
  final bool canDelete;
  final ValueChanged<_WorkspaceQuickAction> onSelected;

  @override
  Widget build(BuildContext context) =>
      SidebarMoreMenuButton<_WorkspaceQuickAction>(
        compact: true,
        tooltip: '项目操作',
        color: appearance.itemColor.withValues(alpha: 0.78),
        onSelected: onSelected,
        actions: <SidebarMenuAction<_WorkspaceQuickAction>>[
          SidebarMenuAction(
            value: _WorkspaceQuickAction.createChat,
            icon: OperitIcons.edit_note_rounded,
            label: '新建对话',
            enabled: canCreate,
          ),
          SidebarMenuAction(
            value: _WorkspaceQuickAction.createGroup,
            icon: OperitIcons.create_new_folder_outlined,
            label: '新建分组',
            enabled: canCreate,
          ),
          if (canSettings)
            const SidebarMenuAction(
              value: _WorkspaceQuickAction.settings,
              icon: OperitIcons.settings_outlined,
              label: '文件夹挂载设置',
            ),
          SidebarMenuAction(
            value: _WorkspaceQuickAction.togglePinned,
            icon: pinned
                ? OperitIcons.push_pin_outlined
                : OperitIcons.push_pin_rounded,
            label: pinned ? '取消置顶' : '置顶',
          ),
          if (canDelete)
            const SidebarMenuAction(
              value: _WorkspaceQuickAction.delete,
              icon: OperitIcons.delete_outline_rounded,
              label: '删除工作区',
              dividerBefore: true,
              danger: true,
            ),
        ],
      );
}

/// One flat choice row for the "bind conversation" dialog.
class _BindChoiceRow extends StatelessWidget {
  const _BindChoiceRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 18, color: palette.ink3),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.35,
                      color: palette.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.45,
                      color: palette.ink3,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
