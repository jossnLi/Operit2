// ignore_for_file: file_names

import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../../../../core/application/PluginHotReload.dart';
import '../../../../../../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../../../../../../core/proxy/generated/CoreProxyModels.g.dart'
    as core_proxy;
import '../../../../../../../l10n/generated/app_localizations.dart';
import '../../../../../../common/contributions/EmbeddedContributionDialog.dart';
import '../../../../../../common/contributions/ContributionPresentationResult.dart';
import '../../../../../../common/icons/MaterialIconNameResolver.dart';
import '../../../../../../main/navigation/ToolPkgCatalogChangeBus.dart';

import 'package:operit2/ui/common/icons/operit_icons.dart';
import 'package:operit_ui/operit_ui.dart' show OperitPalette;

/// Delivers a generic attachment completion to the chat that requested it.
typedef ChatAttachmentCompletion =
    Future<void> Function(Object? value, String? expectedChatId);

/// Renders native and registered attachment actions for every composer style.
class ChatAttachmentMenuPopup extends StatefulWidget {
  /// Creates the shared plus-menu without retaining any plugin business fields.
  const ChatAttachmentMenuPopup({
    super.key,
    required this.clients,
    required this.chatId,
    required this.onDismiss,
    required this.onAttachmentResult,
    required this.onAttachImage,
    required this.onTakePhoto,
    required this.onAttachFile,
    required this.onAttachScreenContent,
    required this.onAttachNotifications,
    required this.onAttachLocation,
    required this.onAttachPackage,
  });

  final GeneratedCoreProxyClients clients;
  final String? chatId;
  final VoidCallback onDismiss;
  final ChatAttachmentCompletion? onAttachmentResult;
  final VoidCallback? onAttachImage;
  final VoidCallback? onTakePhoto;
  final VoidCallback? onAttachFile;
  final VoidCallback? onAttachScreenContent;
  final VoidCallback? onAttachNotifications;
  final VoidCallback? onAttachLocation;
  final VoidCallback onAttachPackage;

  /// Creates the state that discovers registered navigation contributions.
  @override
  State<ChatAttachmentMenuPopup> createState() =>
      _ChatAttachmentMenuPopupState();
}

class _ChatAttachmentMenuPopupState extends State<ChatAttachmentMenuPopup> {
  Future<List<core_proxy.ToolPkgNavigationEntry>>? _entriesFuture;
  List<core_proxy.ToolPkgUiRoute> _registeredRoutes = const [];
  String? _languageCode;
  StreamSubscription<void>? _catalogSubscription;
  bool _opening = false;

  /// Loads actual chat-attachments entries and observes catalog mutations.
  @override
  void initState() {
    super.initState();
    _catalogSubscription = ToolPkgCatalogChangeBus.listen(_reloadEntries);
    PluginHotReload.revision.addListener(_reloadEntries);
  }

  /// Loads localized registry entries when the host locale becomes available.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final languageCode = Localizations.localeOf(context).languageCode;
    if (_languageCode != languageCode) {
      _languageCode = languageCode;
      _entriesFuture = _loadEntries(languageCode);
    }
  }

  /// Keeps discovery scoped to the receiving runtime rather than a package ID.
  @override
  void didUpdateWidget(covariant ChatAttachmentMenuPopup oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.clients != widget.clients) _reloadEntries();
  }

  /// Releases registry observers without cancelling a presented plugin route.
  @override
  void dispose() {
    unawaited(_catalogSubscription?.cancel());
    PluginHotReload.revision.removeListener(_reloadEntries);
    super.dispose();
  }

  /// Reads only the navigation registry's chat_attachments surface.
  Future<List<core_proxy.ToolPkgNavigationEntry>> _loadEntries(
    String languageCode,
  ) async {
    final manager = widget.clients.application.packageManager();
    final results = await Future.wait<Object>(<Future<Object>>[
      manager.getToolPkgNavigationEntries(useEnglish: languageCode == 'en'),
      manager.getToolPkgUiRoutes(
        runtime: 'compose_dsl',
        useEnglish: languageCode == 'en',
      ),
    ]);
    final entries = results[0] as List<core_proxy.ToolPkgNavigationEntry>;
    final routes = results[1] as List<core_proxy.ToolPkgUiRoute>;
    _registeredRoutes = routes;
    return List<core_proxy.ToolPkgNavigationEntry>.unmodifiable(
      <core_proxy.ToolPkgNavigationEntry>[
        for (final entry in entries)
          if (entry.surface == 'chat_attachments')
            _registeredEntry(entry, routes),
      ],
    );
  }

  /// Resolves an entry only against the exact owning package's registered route.
  core_proxy.ToolPkgNavigationEntry _registeredEntry(
    core_proxy.ToolPkgNavigationEntry entry,
    List<core_proxy.ToolPkgUiRoute> routes,
  ) {
    final matches = routes.where(
      (route) =>
          route.containerPackageName == entry.containerPackageName &&
          route.routeId == entry.routeId,
    );
    if (matches.length != 1 || entry.action != null) {
      throw StateError(
        'An attachment entry requires exactly one registered UI route: '
        '${entry.containerPackageName}/${entry.entryId}',
      );
    }
    return entry;
  }

  /// Re-reads registration metadata after an explicit catalog change.
  void _reloadEntries() {
    if (!mounted) return;
    final languageCode = _languageCode;
    if (languageCode == null) return;
    setState(() => _entriesFuture = _loadEntries(languageCode));
  }

  /// Opens the exact registered route and forwards only explicit V1 completion.
  Future<void> _presentEntry(core_proxy.ToolPkgNavigationEntry entry) async {
    final receiver = widget.onAttachmentResult;
    if (_opening || receiver == null) return;
    final chatId = widget.chatId;
    final clients = widget.clients;
    final navigator = Navigator.of(context, rootNavigator: true);
    final presentationContext = navigator.overlay!.context;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _opening = true);
    widget.onDismiss();
    try {
      final route = _registeredRoutes.singleWhere(
        (route) =>
            route.containerPackageName == entry.containerPackageName &&
            route.routeId == entry.routeId,
      );
      if (!presentationContext.mounted) return;
      final result = await showEmbeddedContributionDialog(
        route: route,
        input: entry.params,
        context: presentationContext,
        clients: clients,
        hostState: <String, Object?>{'chatId': chatId},
      );
      if (result?.status == ContributionPresentationStatus.completed) {
        await receiver(result!.value, chatId);
      }
    } catch (error) {
      if (messenger.mounted) {
        messenger.showSnackBar(SnackBar(content: Text('附件操作失败：$error')));
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  /// Draws a compact tile for the top quick-attach row.
  Widget _quickTile({
    required IconData icon,
    required String title,
    required VoidCallback? action,
  }) {
    final palette = OperitPalette.of(context);
    final enabled = action != null;
    return Expanded(
      child: Material(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(9),
        child: InkWell(
          onTap: action,
          borderRadius: BorderRadius.circular(9),
          child: Opacity(
            opacity: enabled ? 1.0 : 0.45,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(icon, size: 17, color: palette.ink2),
                  const SizedBox(height: 4),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: palette.ink,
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

  /// Draws a compact native attachment row using an explicitly supplied icon.
  Widget _nativeItem(
    IconData icon,
    String title,
    VoidCallback? action, {
    bool showChevron = false,
  }) => _menuRow(
    icon: icon,
    title: title,
    action: action,
    showChevron: showChevron,
  );

  /// Draws registered display metadata without interpreting its opaque input.
  Widget _menuRow({
    required IconData? icon,
    required String title,
    required VoidCallback? action,
    Key? key,
    bool showChevron = false,
  }) {
    final palette = OperitPalette.of(context);
    final enabled = action != null;
    final color = enabled ? palette.ink : palette.ink3;
    return InkWell(
      key: key,
      onTap: action,
      child: SizedBox(
        height: 35,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: <Widget>[
              if (icon != null) ...<Widget>[
                Icon(icon, size: 16, color: palette.ink3),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: color),
                ),
              ),
              if (showChevron)
                Icon(
                  Icons.chevron_right_rounded,
                  size: 15,
                  color: palette.ink3.withValues(alpha: 0.75),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Builds the compact plus-menu with a 3-tile quick strip and grouped rows.
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final palette = OperitPalette.of(context);
    return Material(
      color: palette.surface,
      elevation: 0,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: palette.line),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: <Widget>[
                  _quickTile(
                    icon: OperitIcons.image_outlined,
                    title: l10n.attachmentPhoto,
                    action: widget.onAttachImage,
                  ),
                  const SizedBox(width: 6),
                  _quickTile(
                    icon: OperitIcons.photo_camera_outlined,
                    title: l10n.attachmentCamera,
                    action: widget.onTakePhoto,
                  ),
                  const SizedBox(width: 6),
                  _quickTile(
                    icon: OperitIcons.description_outlined,
                    title: l10n.attachmentFile,
                    action: widget.onAttachFile,
                  ),
                ],
              ),
            ),
            Container(height: 1, color: palette.lineSoft),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  _nativeItem(
                    OperitIcons.desktop_windows_outlined,
                    l10n.attachmentScreenContent,
                    widget.onAttachScreenContent,
                  ),
                  _nativeItem(
                    OperitIcons.notifications_none_rounded,
                    l10n.attachmentNotifications,
                    widget.onAttachNotifications,
                  ),
                  _nativeItem(
                    OperitIcons.location_on_outlined,
                    l10n.attachmentLocation,
                    widget.onAttachLocation,
                  ),
                ],
              ),
            ),
            Container(height: 1, color: palette.lineSoft),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  _nativeItem(
                    OperitIcons.extension_outlined,
                    l10n.attachmentPackage,
                    widget.onAttachPackage,
                    showChevron: true,
                  ),
                  FutureBuilder<List<core_proxy.ToolPkgNavigationEntry>>(
                    future: _entriesFuture,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  '扩展加载失败',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: palette.ink3,
                                  ),
                                ),
                              ),
                              InkWell(
                                onTap: _reloadEntries,
                                child: Text(
                                  '重试',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: palette.accentInk,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }
                      final entries = snapshot.data;
                      if (entries == null) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          child: Row(
                            children: <Widget>[
                              SizedBox(
                                width: 12,
                                height: 12,
                                child: CircularProgressIndicator(
                                  strokeWidth: 1.5,
                                  color: palette.ink3,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '正在加载扩展…',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: palette.ink3,
                                ),
                              ),
                            ],
                          ),
                        );
                      }
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          for (final entry in entries)
                            _menuRow(
                              key: ValueKey(
                                '${entry.containerPackageName}::${entry.entryId}',
                              ),
                              icon: entry.icon == null
                                  ? null
                                  : MaterialIconNameResolver.resolve(
                                      entry.icon!,
                                    ),
                              title: entry.title,
                              showChevron: true,
                              action:
                                  _opening || widget.onAttachmentResult == null
                                  ? null
                                  : () => _presentEntry(entry),
                            ),
                        ],
                      );
                    },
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
