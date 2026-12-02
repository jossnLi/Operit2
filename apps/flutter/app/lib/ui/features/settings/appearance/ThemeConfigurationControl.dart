// ignore_for_file: file_names

import 'package:flutter/material.dart';
import '../../../theme/OperitTheme.dart';
import '../../../theme/OperitThemeAssets.dart';

import 'ChatAppearancePreview.dart';
import 'ThemeAppearancePreview.dart';
import 'ThemeCreationDialog.dart';
import '../components/SettingsControlStyles.dart';

import '../../../../core/bridge/ProxyCoreRuntimeBridge.dart';
import '../../../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../../../core/proxy/generated/CoreProxyModels.g.dart' as core;
import '../../../../data/preferences/UserPreferencesManager.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../common/components/OperitDialog.dart';
import '../../../components/forms/OperitFieldRow.dart';
import '../../../theme/OperitInputDecoration.dart';
import '../../../theme/ThemeTemplateService.dart';

import 'package:operit2/ui/common/icons/operit_icons.dart';

/// Height the theme library spends on everything except the cover: the 10 top
/// inset, the 14 gap before the strip, the 118 strip itself, the 18 gap before
/// the actions, the 44 button row and the 28 bottom inset.
const double _themeLibraryChromeHeight = 232;

/// Floor for the cover so a short viewport scrolls instead of squeezing it flat.
const double _themeStageMinHeight = 240;

/// Ceiling so tablets do not turn the cover into a pointless letterbox.
const double _themeStageMaxHeight = 620;

class ThemeConfigurationControl extends StatefulWidget {
  /// Creates the visual theme library using the synchronized appearance owner.
  const ThemeConfigurationControl({
    super.key,
    this.clients = const GeneratedCoreProxyClients(ProxyCoreRuntimeBridge()),
    this.onEdit,
    this.onAppearanceChanged,
  });

  final GeneratedCoreProxyClients clients;
  final Future<void> Function(String name)? onEdit;
  final Future<void> Function()? onAppearanceChanged;

  /// Creates the catalog observer and explicit configuration action state.
  @override
  State<ThemeConfigurationControl> createState() =>
      _ThemeConfigurationControlState();
}

class _ThemeConfigurationControlState extends State<ThemeConfigurationControl> {
  late GeneratedApplicationThemeConfigManagerCoreProxy _manager;
  late UserPreferencesManager _preferences;
  late ThemeAssetStore _assets;
  late Stream<core.ThemeConfigState> _catalog;
  bool _busy = false;
  String? _error;

  /// Connects the actual catalog without constructing local theme records.
  @override
  void initState() {
    super.initState();
    _connect();
  }

  /// Reconnects the observer when the owning runtime client changes.
  @override
  void didUpdateWidget(covariant ThemeConfigurationControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.clients != widget.clients) _connect();
  }

  /// Opens the existing theme manager and the same ordinary preference reader.
  void _connect() {
    _manager = widget.clients.application.themeConfigManager();
    _preferences = UserPreferencesManager(clients: widget.clients);
    _assets = ThemeAssetStore(
      runtimeStorage: widget.clients.repositoryRuntimeStorageRepository,
    );
    _catalog = _manager.watch();
    _error = null;
  }

  /// Displays committed named themes and reports unavailable or failed operations.
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return StreamBuilder<core.ThemeConfigState>(
      stream: _catalog,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              l10n.settingsAppearanceThemeConfigFailed('${snapshot.error}'),
            ),
          );
        }
        final state = snapshot.data;
        if (state == null) {
          return const Align(
            alignment: Alignment.topCenter,
            child: LinearProgressIndicator(),
          );
        }
        final activeConfig = state.configs
            .where((config) => config.id == state.activeThemeConfigId)
            .firstOrNull;
        final activeSnapshot = activeConfig == null
            ? null
            : ThemePreferenceSnapshot.fromJson(activeConfig.snapshot);
        final others = <core.CoreDataPreferencesThemeConfigManagerThemeConfig>[
          for (final config in state.configs)
            if (config.id != state.activeThemeConfigId) config,
        ];
        return LayoutBuilder(
          builder: (context, constraints) {
            // The cover takes whatever the strip and the actions leave behind,
            // so the library ends exactly at the bottom edge instead of pooling
            // the leftover height under the buttons — the taller the phone, the
            // taller the sheet of wallpaper, never a hole.
            final viewport = constraints.maxHeight;
            final stageHeight = viewport.isFinite
                ? (viewport - _themeLibraryChromeHeight).clamp(
                    _themeStageMinHeight,
                    _themeStageMaxHeight,
                  )
                : null;
            return CustomScrollView(
              key: const PageStorageKey('theme-library-scroll'),
              slivers: [
                if (activeConfig != null && activeSnapshot != null)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    sliver: SliverToBoxAdapter(
                      child: KeyedSubtree(
                        key: ValueKey('theme-card:${activeConfig.id}'),
                        child: _ActiveThemeStage(
                          config: activeConfig,
                          snapshot: activeSnapshot,
                          assets: _assets,
                          busy: _busy,
                          height: stageHeight,
                          modeLabel: _modeLabel(activeSnapshot.themeMode),
                          onEdit: () => _edit(activeConfig, active: true),
                          onPreview: () => _preview(activeConfig),
                          onRename: () => _rename(activeConfig),
                          onDuplicate: () => _create(
                            initialSource: 'config:${activeConfig.id}',
                          ),
                          onPickMode: () => _pickMode(activeSnapshot),
                        ),
                      ),
                    ),
                  ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(0, 14, 0, 0),
                  sliver: SliverToBoxAdapter(
                    child: _ThemeStrip(
                      configs: others,
                      assets: _assets,
                      busy: _busy,
                      onCreate: _create,
                      onApply: (config) =>
                          _run(() => _manager.apply(id: config.id)),
                      onLongPress: _showStripMenu,
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
                  sliver: SliverToBoxAdapter(
                    child: _ThemeActions(
                      busy: _busy,
                      error: _error,
                      onEdit: activeConfig == null
                          ? null
                          : () => _edit(activeConfig, active: true),
                      onPreview: activeConfig == null
                          ? null
                          : () => _preview(activeConfig),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// Preserves the original operation failure and exposes it without changing selections.
  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = AppLocalizations.of(
            context,
          )!.settingsAppearanceThemeConfigFailed('$error'),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Opens the active configuration directly and applies only a different selection.
  Future<void> _edit(
    core.CoreDataPreferencesThemeConfigManagerThemeConfig config, {
    required bool active,
  }) async {
    if (active) {
      await widget.onEdit?.call(config.name);
      return;
    }
    var applied = false;
    await _run(() async {
      await _manager.apply(id: config.id);
      applied = true;
    });
    if (applied && mounted) await widget.onEdit?.call(config.name);
  }

  Future<void> _preview(
    core.CoreDataPreferencesThemeConfigManagerThemeConfig config,
  ) async {
    final accepted = await showOperitDialog<bool>(
      context: context,
      builder: (context) => OperitDialogScaffold(
        title: config.name,
        maxWidth: 580,
        maxHeight: 700,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppLocalizations.of(context)!.close),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              AppLocalizations.of(context)!.settingsAppearanceThemeApply,
            ),
          ),
        ],
        child: ThemeAppearancePreview(
          snapshot: ThemePreferenceSnapshot.fromJson(config.snapshot),
          thumbnail: false,
          assets: _assets,
        ),
      ),
    );
    if (accepted == true && mounted) {
      await _run(() async {
        await _manager.apply(id: config.id);
      });
    }
  }

  Future<void> _delete(
    core.CoreDataPreferencesThemeConfigManagerThemeConfig config,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final accepted = await showOperitDialog<bool>(
      context: context,
      builder: (context) => OperitDialogScaffold(
        title: l10n.settingsAppearanceThemeDeleteTitle,
        expandContent: false,
        actions: [
          OperitDialogButton(
            label: l10n.cancel,
            onTap: () => Navigator.pop(context, false),
          ),
          OperitDialogButton(
            label: l10n.delete,
            primary: true,
            destructive: true,
            onTap: () => Navigator.pop(context, true),
          ),
        ],
        child: Text(l10n.settingsAppearanceThemeDeleteConfirm(config.name)),
      ),
    );
    if (accepted == true && mounted) {
      await _run(() => _manager.delete(id: config.id));
    }
  }

  /// Creates from a visual source picker, then opens the new theme's editor.
  Future<void> _create({String initialSource = 'defaults'}) async {
    final service = ThemeTemplateService(widget.clients);
    List<ThemeTemplateSource>? templates;
    List<core.CoreDataPreferencesThemeConfigManagerThemeConfig>? configs;
    ThemePreferenceSnapshot? current;
    await _run(() async {
      configs = await _manager.list();
      templates = await service.listTemplates();
      current = await _preferences.resolveThemePreferenceSnapshot();
    });
    if (!mounted || templates == null || configs == null || current == null) {
      return;
    }
    final choice = await showOperitDialog<ThemeCreationChoice>(
      context: context,
      builder: (_) => ThemeCreationDialog(
        configs: configs!,
        templates: templates!,
        current: current!,
        service: service,
        assets: _assets,
        initialSource: initialSource,
      ),
    );
    if (choice == null || !mounted) return;
    String? createdName;
    await _run(() async {
      final Map<String, Object?> snapshot;
      if (choice.source == 'defaults') {
        snapshot = UserPreferencesManager.defaultThemePreferenceSnapshot
            .toJson();
      } else if (choice.source == 'current') {
        snapshot = current!.toJson();
      } else if (choice.source.startsWith('config:')) {
        snapshot = (await _manager.getValue(
          id: choice.source.substring(7),
        )).snapshot;
      } else {
        final template = templates!.singleWhere(
          (source) =>
              choice.source ==
              'template:${source.packageName}:${source.templateId}',
        );
        snapshot = (await service.createSnapshot(template)).toJson();
      }
      final config = await _manager.create(
        name: choice.name,
        snapshot: snapshot,
      );
      await _manager.apply(id: config.id);
      createdName = config.name;
    });
    if (createdName != null && mounted) await widget.onEdit?.call(createdName!);
  }

  /// Renames the selected configuration while retaining its current persisted appearance.
  Future<void> _rename(
    core.CoreDataPreferencesThemeConfigManagerThemeConfig config,
  ) async {
    final name = await _readName(
      AppLocalizations.of(context)!.settingsAppearanceThemeConfigRename,
      config.name,
      AppLocalizations.of(context)!.save,
    );
    if (name == null || !mounted) return;
    await _run(() async {
      await _manager.rename(id: config.id, name: name);
    });
  }

  /// Names the stored mode without inventing a preference.
  String _modeLabel(ThemeMode mode) {
    final l10n = AppLocalizations.of(context)!;
    return switch (mode) {
      ThemeMode.light => l10n.settingsAppearanceThemeLight,
      ThemeMode.dark => l10n.settingsAppearanceThemeDark,
      ThemeMode.system => l10n.settingsAppearanceThemeSystem,
    };
  }

  /// Changes the stored mode from inside the cover's quiet menu.
  Future<void> _pickMode(ThemePreferenceSnapshot snapshot) async {
    final l10n = AppLocalizations.of(context)!;
    final mode = await showOperitDialog<ThemeMode>(
      context: context,
      builder: (dialogContext) => OperitDialogScaffold(
        title: l10n.settingsAppearanceThemeModeTitle,
        expandContent: false,
        actions: [
          OperitDialogButton(
            label: l10n.close,
            onTap: () => Navigator.of(dialogContext).pop(),
          ),
        ],
        child: _ThemeModeQuickControls(
          value: snapshot.themeMode,
          onChanged: (value) => Navigator.of(dialogContext).pop(value),
        ),
      ),
    );
    if (mode == null || mode == snapshot.themeMode || _busy) return;
    await _run(() async {
      await _manager.patchAppearance(
        initialSnapshot: snapshot.toJson(),
        values: {'theme_mode': mode.name},
        removeKeys: const [],
      );
      await widget.onAppearanceChanged?.call();
    });
  }

  /// Keeps the secondary actions reachable from a strip tile.
  Future<void> _showStripMenu(
    core.CoreDataPreferencesThemeConfigManagerThemeConfig config,
    Offset globalPosition,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final overlay =
        Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
    final action = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        globalPosition & Size.zero,
        Offset.zero & overlay.size,
      ),
      items: [
        PopupMenuItem(
          value: 'preview',
          child: Text(l10n.settingsAppearanceLivePreviewTitle),
        ),
        PopupMenuItem(
          value: 'rename',
          child: Text(l10n.settingsAppearanceThemeConfigRename),
        ),
        PopupMenuItem(
          value: 'duplicate',
          child: Text(l10n.settingsAppearanceThemeDuplicate),
        ),
        PopupMenuItem(
          value: 'delete',
          child: Text(
            l10n.delete,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      ],
    );
    switch (action) {
      case 'preview':
        await _preview(config);
      case 'rename':
        await _rename(config);
      case 'duplicate':
        await _create(initialSource: 'config:${config.id}');
      case 'delete':
        await _delete(config);
    }
  }

  /// Requires an explicit nonblank name before creating or renaming a saved theme.
  Future<String?> _readName(
    String title,
    String initial,
    String actionLabel,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    var selectedName = initial;
    final form = GlobalKey<FormState>();
    return showOperitDialog<String>(
      context: context,
      builder: (dialogContext) => OperitDialogScaffold(
        title: title,
        expandContent: false,
        actions: [
          OperitDialogButton(
            label: l10n.cancel,
            onTap: () => Navigator.of(dialogContext).pop(),
          ),
          OperitDialogButton(
            label: actionLabel,
            primary: true,
            onTap: () {
              if (form.currentState!.validate()) {
                form.currentState!.save();
                Navigator.of(dialogContext).pop(selectedName);
              }
            },
          ),
        ],
        child: Form(
          key: form,
          child: OperitFieldRow(
            label: l10n.settingsAppearanceThemeConfigName,
            child: TextFormField(
              initialValue: initial,
              onSaved: (value) {
                selectedName = value!.trim();
              },
              autofocus: true,
              decoration: operitSettingsFieldDecoration(
                hint: l10n.settingsAppearanceThemeConfigName,
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? l10n.settingsAppearanceThemeConfigNameRequired
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}

/// Puts the live theme on stage as a real cover and keeps the quiet actions on it.
class _ActiveThemeStage extends StatelessWidget {
  const _ActiveThemeStage({
    required this.config,
    required this.snapshot,
    required this.assets,
    required this.busy,
    required this.modeLabel,
    required this.onEdit,
    required this.onPreview,
    required this.onRename,
    required this.onDuplicate,
    required this.onPickMode,
    this.height,
  });

  final core.CoreDataPreferencesThemeConfigManagerThemeConfig config;
  final ThemePreferenceSnapshot snapshot;
  final ThemeAssetStore assets;
  final bool busy;
  final String modeLabel;

  /// Explicit cover height, already net of the strip and the action row; `null`
  /// falls back to the 0.95 width ratio for callers without a viewport.
  final double? height;
  final VoidCallback onEdit;
  final VoidCallback onPreview;
  final VoidCallback onRename;
  final VoidCallback onDuplicate;
  final VoidCallback onPickMode;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final darkCover = switch (snapshot.themeMode) {
      ThemeMode.dark => true,
      ThemeMode.light => false,
      ThemeMode.system => Theme.of(context).brightness == Brightness.dark,
    };
    final ink = darkCover ? Colors.white : const Color(0xFF17171C);
    final veil = darkCover ? Colors.black : Colors.white;
    return LayoutBuilder(
      builder: (context, constraints) {
        final height =
            this.height ?? (constraints.maxWidth * 0.95).clamp(230.0, 400.0);
        return ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: SizedBox(
            height: height,
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      ExcludeSemantics(
                        child: IgnorePointer(
                          child: OperitThemePreview(
                            snapshot: snapshot,
                            assets: assets,
                            child: OverflowBox(
                              alignment: Alignment.bottomCenter,
                              minHeight: 0,
                              maxHeight: height + 320,
                              child: const ChatAppearancePreview(
                                showInputPreview: true,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            key: ValueKey('theme-edit:${config.id}'),
                            onTap: busy ? null : onEdit,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.fromLTRB(15, 9, 10, 9),
                  decoration: BoxDecoration(
                    color: veil,
                    border: Border(
                      top: BorderSide(color: ink.withValues(alpha: 0.09)),
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: busy ? null : onEdit,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  Flexible(
                                    child: Text(
                                      config.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 14,
                                        height: 1.2,
                                        fontWeight: FontWeight.w600,
                                        color: ink,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 7),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: ink.withValues(alpha: 0.08),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      l10n.settingsAppearanceThemeActive,
                                      style: TextStyle(
                                        fontSize: 10,
                                        height: 1.3,
                                        color: ink.withValues(alpha: 0.72),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                modeLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  height: 1.3,
                                  color: ink.withValues(alpha: 0.52),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      ClipOval(
                        child: Material(
                          color: scheme.surface.withValues(alpha: 0.62),
                          child: PopupMenuButton<String>(
                            key: ValueKey('theme-menu:${config.id}'),
                            tooltip: l10n.settingsAppearanceThemeMore,
                            enabled: !busy,
                            icon: Icon(
                              OperitIcons.more_horiz_rounded,
                              size: 20,
                              color: scheme.onSurface,
                            ),
                            itemBuilder: (_) => [
                              PopupMenuItem(
                                key: ValueKey('theme-preview:${config.id}'),
                                value: 'preview',
                                child: Text(
                                  l10n.settingsAppearanceLivePreviewTitle,
                                ),
                              ),
                              PopupMenuItem(
                                value: 'mode',
                                child: Text(
                                  l10n.settingsAppearanceThemeModeTitle,
                                ),
                              ),
                              PopupMenuItem(
                                value: 'rename',
                                child: Text(
                                  l10n.settingsAppearanceThemeConfigRename,
                                ),
                              ),
                              PopupMenuItem(
                                value: 'duplicate',
                                child: Text(
                                  l10n.settingsAppearanceThemeDuplicate,
                                ),
                              ),
                            ],
                            onSelected: (action) {
                              switch (action) {
                                case 'preview':
                                  onPreview();
                                case 'mode':
                                  onPickMode();
                                case 'rename':
                                  onRename();
                                case 'duplicate':
                                  onDuplicate();
                              }
                            },
                          ),
                        ),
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

/// Lays the remaining themes on one quiet rail that ends with the new-theme tile.
class _ThemeStrip extends StatelessWidget {
  const _ThemeStrip({
    required this.configs,
    required this.assets,
    required this.busy,
    required this.onCreate,
    required this.onApply,
    required this.onLongPress,
  });

  final List<core.CoreDataPreferencesThemeConfigManagerThemeConfig> configs;
  final ThemeAssetStore assets;
  final bool busy;
  final VoidCallback onCreate;
  final ValueChanged<core.CoreDataPreferencesThemeConfigManagerThemeConfig>
  onApply;
  final void Function(
    core.CoreDataPreferencesThemeConfigManagerThemeConfig,
    Offset,
  )
  onLongPress;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return SizedBox(
      height: 118,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: configs.length + 1,
        separatorBuilder: (context, index) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          if (index == configs.length) {
            return _NewThemeTile(
              busy: busy,
              label: l10n.settingsAppearanceThemeNew,
              onTap: onCreate,
            );
          }
          final config = configs[index];
          return KeyedSubtree(
            key: ValueKey('theme-card:${config.id}'),
            child: _ThemeStripTile(
              config: config,
              snapshot: ThemePreferenceSnapshot.fromJson(config.snapshot),
              assets: assets,
              busy: busy,
              onApply: () => onApply(config),
              onLongPress: (position) => onLongPress(config, position),
            ),
          );
        },
      ),
    );
  }
}

/// Shows one inactive theme as a cover swatch that applies on tap.
class _ThemeStripTile extends StatelessWidget {
  const _ThemeStripTile({
    required this.config,
    required this.snapshot,
    required this.assets,
    required this.busy,
    required this.onApply,
    required this.onLongPress,
  });

  final core.CoreDataPreferencesThemeConfigManagerThemeConfig config;
  final ThemePreferenceSnapshot snapshot;
  final ThemeAssetStore assets;
  final bool busy;
  final VoidCallback onApply;
  final ValueChanged<Offset> onLongPress;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 74,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: ValueKey('theme-apply:${config.id}'),
            borderRadius: BorderRadius.circular(12),
            onTap: busy ? null : onApply,
            onLongPress: busy
                ? null
                : () {
                    final box = context.findRenderObject() as RenderBox?;
                    onLongPress(
                      box == null
                          ? Offset.zero
                          : box.localToGlobal(box.size.center(Offset.zero)),
                    );
                  },
            child: Container(
              height: 88,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.5),
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: ThemeAppearancePreview(
                key: ValueKey('theme-thumbnail:${config.id}'),
                snapshot: snapshot,
                assets: assets,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            config.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10.5,
              height: 1.2,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// Closes the rail with the only additive action on the page.
class _NewThemeTile extends StatelessWidget {
  const _NewThemeTile({
    required this.busy,
    required this.label,
    required this.onTap,
  });

  final bool busy;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 74,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: const ValueKey('theme-config-create'),
            borderRadius: BorderRadius.circular(12),
            onTap: busy ? null : onTap,
            child: Container(
              height: 88,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.55),
                ),
              ),
              child: Icon(
                OperitIcons.add_rounded,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10.5,
              height: 1.2,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// Keeps the two primary actions under the thumb and the failure beside them.
class _ThemeActions extends StatelessWidget {
  const _ThemeActions({
    required this.busy,
    required this.error,
    this.onEdit,
    this.onPreview,
  });

  final bool busy;
  final String? error;
  final VoidCallback? onEdit;
  final VoidCallback? onPreview;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(22),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: FilledButton(
                key: const ValueKey('theme-edit-active'),
                onPressed: busy ? null : onEdit,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(44),
                  shape: shape,
                ),
                child: Text(l10n.edit),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton(
                key: const ValueKey('theme-preview-active'),
                onPressed: busy ? null : onPreview,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(44),
                  shape: shape,
                  side: BorderSide(
                    color: scheme.outlineVariant.withValues(alpha: 0.9),
                  ),
                ),
                child: Text(l10n.settingsAppearanceLivePreviewTitle),
              ),
            ),
          ],
        ),
        if (busy) ...[
          const SizedBox(height: 14),
          const LinearProgressIndicator(),
        ],
        if (error != null) ...[
          const SizedBox(height: 12),
          Text(error!, style: TextStyle(color: scheme.error)),
        ],
      ],
    );
  }
}

/// Keeps every shortcut reachable when a sidebar, zoom or large text narrows the pane.
class _ThemeModeQuickControls extends StatelessWidget {
  const _ThemeModeQuickControls({required this.value, required this.onChanged})
    : dense = false;
  final ThemeMode value;
  final ValueChanged<ThemeMode> onChanged;

  /// Drops icons and tightening so the row fits beside another action.
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final segments = [
      ButtonSegment(
        value: ThemeMode.system,
        icon: dense
            ? null
            : const Icon(OperitIcons.brightness_auto_outlined, size: 18),
        label: Text(l10n.settingsAppearanceThemeSystem),
      ),
      ButtonSegment(
        value: ThemeMode.light,
        icon: dense
            ? null
            : const Icon(OperitIcons.light_mode_outlined, size: 18),
        label: Text(l10n.settingsAppearanceThemeLight),
      ),
      ButtonSegment(
        value: ThemeMode.dark,
        icon: dense
            ? null
            : const Icon(OperitIcons.dark_mode_outlined, size: 18),
        label: Text(l10n.settingsAppearanceThemeDark),
      ),
    ];
    return SettingsSegmentedSelector<ThemeMode>(
      value: value,
      expand: true,
      onChanged: onChanged,
      dense: dense,
      segments: segments,
    );
  }
}
