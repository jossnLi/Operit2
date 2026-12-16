// ignore_for_file: file_names

import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';
import 'package:operit2/ui/common/icons/operit_icons.dart';

import '../../../../core/bridge/ProxyCoreRuntimeBridge.dart';
import '../../../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../../../core/proxy/generated/CoreProxyModels.g.dart' as core;
import '../../../../data/preferences/UserPreferencesManager.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../common/components/OperitDialog.dart';
import '../../../components/forms/OperitFieldRow.dart';
import '../../../theme/OperitInputDecoration.dart';
import '../../../theme/OperitTheme.dart';
import '../../../theme/OperitThemeAssets.dart';
import '../../../theme/ThemeTemplateService.dart';
import 'ChatAppearancePreview.dart';
import 'ThemeAppearancePreview.dart';
import 'ThemeCreationDialog.dart';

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

  @override
  State<ThemeConfigurationControl> createState() =>
      _ThemeConfigurationControlState();
}

class _ThemeConfigurationControlState extends State<ThemeConfigurationControl> {
  late final _manager = widget.clients.application.themeConfigManager();
  late final UserPreferencesManager _preferences = UserPreferencesManager(
    clients: widget.clients,
  );
  late final ThemeAssetStore _assets = ThemeAssetStore(
    runtimeStorage: widget.clients.repositoryRuntimeStorageRepository,
  );
  late final Stream<core.ThemeConfigState> _catalog = _manager.watch();
  bool _busy = false;
  String? _error;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    return StreamBuilder<core.ThemeConfigState>(
      stream: _catalog,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                l10n.settingsAppearanceThemeConfigFailed('${snapshot.error}'),
                style: TextStyle(color: scheme.error),
              ),
            ),
          );
        }
        final state = snapshot.data;
        if (state == null) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(),
            ),
          );
        }
        final activeConfig = state.configs
            .where((config) => config.id == state.activeThemeConfigId)
            .firstOrNull;
        final activeSnapshot = activeConfig == null
            ? null
            : ThemePreferenceSnapshot.fromJson(activeConfig.snapshot);

        if (activeConfig == null || activeSnapshot == null) {
          return _EmptyThemeHub(
            busy: _busy,
            error: _error,
            onCreate: () => _create(),
          );
        }

        return SingleChildScrollView(
          key: const PageStorageKey('theme-library-scroll'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (_error != null) ...[
                _ErrorBanner(message: _error!),
                const SizedBox(height: 12),
              ],
              _ThemeStagePreviewCard(
                snapshot: activeSnapshot,
                assets: _assets,
                busy: _busy,
                onTap: () => _preview(activeConfig),
              ),
              const SizedBox(height: 14),
              _ActiveThemeInfoRow(
                config: activeConfig,
                subtitle: _snapshotSummary(activeSnapshot, l10n),
                busy: _busy,
                onEdit: () => _edit(activeConfig, active: true),
                onMore: () => _showActionsSheet(
                  activeConfig,
                  activeSnapshot,
                  state.configs.length,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                '我的主题 (${state.configs.length})',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 104,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: state.configs.length + 1,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    if (index == state.configs.length) {
                      return _NewThemeGalleryCard(
                        busy: _busy,
                        onTap: () => _create(),
                      );
                    }
                    final config = state.configs[index];
                    final isActive = config.id == state.activeThemeConfigId;
                    return _ThemeGalleryCard(
                      key: ValueKey('theme-card:${config.id}'),
                      config: config,
                      snapshot: ThemePreferenceSnapshot.fromJson(
                        config.snapshot,
                      ),
                      active: isActive,
                      busy: _busy,
                      onTap: () {
                        if (isActive) {
                          _showActionsSheet(
                            config,
                            ThemePreferenceSnapshot.fromJson(config.snapshot),
                            state.configs.length,
                          );
                        } else {
                          _run(() => _manager.apply(id: config.id));
                        }
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 20),
              Text(
                '快捷外观',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 10),
              _QuickAppearanceCard(
                snapshot: activeSnapshot,
                busy: _busy,
                onModeChanged: (mode) => _patchMode(activeSnapshot, mode),
                onTransparentSurfaceChanged: (value) =>
                    _patchTransparentSurface(activeSnapshot, value),
                onOpenDetails: () => _edit(activeConfig, active: true),
              ),
            ],
          ),
        );
      },
    );
  }

  String _snapshotSummary(
    ThemePreferenceSnapshot snapshot,
    AppLocalizations l10n,
  ) {
    final modeText = switch (snapshot.themeMode) {
      ThemeMode.light => l10n.settingsAppearanceThemeLight,
      ThemeMode.dark => l10n.settingsAppearanceThemeDark,
      ThemeMode.system => l10n.settingsAppearanceThemeSystem,
    };
    final styleText =
        snapshot.aiChatStyle == 'cursor' && snapshot.userChatStyle == 'cursor'
        ? '无框流式'
        : '气泡对话';
    final glassText = snapshot.transparentSurfaceEnabled ? '磨砂玻璃' : '实色表面';
    return '$modeText · $styleText · $glassText';
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit(
    core.CoreDataPreferencesThemeConfigManagerThemeConfig config, {
    required bool active,
  }) async {
    if (!active) {
      await _run(() => _manager.apply(id: config.id));
    }
    if (mounted) await widget.onEdit?.call(config.name);
  }

  Future<void> _preview(
    core.CoreDataPreferencesThemeConfigManagerThemeConfig config,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final accepted = await showOperitDialog<bool>(
      context: context,
      builder: (dialogContext) => OperitDialogScaffold(
        title: config.name,
        actions: [
          OperitDialogButton(
            label: l10n.close,
            onTap: () => Navigator.of(dialogContext).pop(false),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.settingsAppearanceThemeApply),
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
      await _run(() => _manager.apply(id: config.id));
    }
  }

  Future<void> _delete(
    core.CoreDataPreferencesThemeConfigManagerThemeConfig config,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final accepted = await showOperitDialog<bool>(
      context: context,
      builder: (dialogContext) => OperitDialogScaffold(
        title: l10n.settingsAppearanceThemeDeleteTitle,
        expandContent: false,
        actions: [
          OperitDialogButton(
            label: l10n.cancel,
            onTap: () => Navigator.pop(dialogContext, false),
          ),
          OperitDialogButton(
            label: l10n.delete,
            primary: true,
            destructive: true,
            onTap: () => Navigator.pop(dialogContext, true),
          ),
        ],
        child: Text(l10n.settingsAppearanceThemeDeleteConfirm(config.name)),
      ),
    );
    if (accepted == true && mounted) {
      await _run(() => _manager.delete(id: config.id));
    }
  }

  Future<void> _resetToDefaults(
    core.CoreDataPreferencesThemeConfigManagerThemeConfig config,
    ThemePreferenceSnapshot currentSnapshot,
  ) async {
    final defaults = UserPreferencesManager.defaultThemePreferenceSnapshot
        .toJson();
    await _run(() async {
      await _manager.patchAppearance(
        initialSnapshot: currentSnapshot.toJson(),
        values: defaults,
        removeKeys: const [],
      );
      await widget.onAppearanceChanged?.call();
    });
  }

  Future<void> _create({String initialSource = 'current'}) async {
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

    final activeName =
        configs!
            .where((c) => c.snapshot['theme_mode'] != null)
            .firstOrNull
            ?.name ??
        '当前主题';

    final choice = await showModalBottomSheet<ThemeCreationChoice>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _ThemeCreateSheet(
        configs: configs!,
        templates: templates!,
        activeName: activeName,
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

  Future<void> _rename(
    core.CoreDataPreferencesThemeConfigManagerThemeConfig config,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final name = await _readName(
      l10n.settingsAppearanceThemeConfigRename,
      config.name,
      l10n.save,
    );
    if (name == null || !mounted) return;
    await _run(() => _manager.rename(id: config.id, name: name));
  }

  Future<void> _patchMode(
    ThemePreferenceSnapshot snapshot,
    ThemeMode mode,
  ) async {
    if (mode == snapshot.themeMode || _busy) return;
    await _run(() async {
      await _manager.patchAppearance(
        initialSnapshot: snapshot.toJson(),
        values: {'theme_mode': mode.name},
        removeKeys: const [],
      );
      await widget.onAppearanceChanged?.call();
    });
  }

  Future<void> _patchTransparentSurface(
    ThemePreferenceSnapshot snapshot,
    bool enabled,
  ) async {
    if (enabled == snapshot.transparentSurfaceEnabled || _busy) return;
    await _run(() async {
      await _manager.patchAppearance(
        initialSnapshot: snapshot.toJson(),
        values: {'transparent_surface_enabled': enabled},
        removeKeys: const [],
      );
      await widget.onAppearanceChanged?.call();
    });
  }

  Future<void> _showActionsSheet(
    core.CoreDataPreferencesThemeConfigManagerThemeConfig config,
    ThemePreferenceSnapshot snapshot,
    int totalCount,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _ThemeActionsSheet(
        configName: config.name,
        canDelete: totalCount > 1,
        previewLabel: l10n.settingsAppearanceLivePreviewTitle,
        renameLabel: l10n.settingsAppearanceThemeConfigRename,
        duplicateLabel: l10n.settingsAppearanceThemeDuplicate,
        deleteLabel: totalCount > 1 ? l10n.delete : '恢复出厂默认外观',
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'preview':
        await _preview(config);
      case 'rename':
        await _rename(config);
      case 'duplicate':
        await _create(initialSource: 'config:${config.id}');
      case 'delete':
        if (totalCount > 1) {
          await _delete(config);
        } else {
          await _resetToDefaults(config, snapshot);
        }
    }
  }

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

class _ThemeStagePreviewCard extends StatelessWidget {
  const _ThemeStagePreviewCard({
    required this.snapshot,
    required this.assets,
    required this.busy,
    required this.onTap,
  });

  final ThemePreferenceSnapshot snapshot;
  final ThemeAssetStore assets;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: 186,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.45),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(19),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            ExcludeSemantics(
              child: IgnorePointer(
                child: OperitThemePreview(
                  snapshot: snapshot,
                  assets: assets,
                  child: const OverflowBox(
                    alignment: Alignment.bottomCenter,
                    minHeight: 0,
                    maxHeight: 340,
                    child: ChatAppearancePreview(showInputPreview: true),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: Material(
                color: Colors.transparent,
                child: InkWell(onTap: busy ? null : onTap),
              ),
            ),
            Positioned(
              top: 10,
              left: 12,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: (isDark ? Colors.black : Colors.white).withValues(
                      alpha: 0.85,
                    ),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: scheme.outlineVariant.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    '当前主题效果',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: scheme.primary,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 10,
              right: 12,
              child: Material(
                color: (isDark ? Colors.black : Colors.white).withValues(
                  alpha: 0.88,
                ),
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: busy ? null : onTap,
                  child: Container(
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: scheme.outlineVariant.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Icon(
                      OperitIcons.open_in_full_rounded,
                      size: 15,
                      color: scheme.onSurface,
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

class _ActiveThemeInfoRow extends StatelessWidget {
  const _ActiveThemeInfoRow({
    required this.config,
    required this.subtitle,
    required this.busy,
    required this.onEdit,
    required this.onMore,
  });

  final core.CoreDataPreferencesThemeConfigManagerThemeConfig config;
  final String subtitle;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Flexible(
                    child: Text(
                      config.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF14532D).withValues(alpha: 0.6)
                          : const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '使用中',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? const Color(0xFF86EFAC)
                            : const Color(0xFF15803D),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Material(
          color: scheme.primary,
          borderRadius: BorderRadius.circular(999),
          child: InkWell(
            key: ValueKey('theme-edit:${config.id}'),
            borderRadius: BorderRadius.circular(999),
            onTap: busy ? null : onEdit,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
              child: Text(
                '编辑主题',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: scheme.onPrimary,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Material(
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.7),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: busy ? null : onMore,
            child: SizedBox(
              width: 36,
              height: 36,
              child: Icon(
                OperitIcons.more_horiz_rounded,
                size: 18,
                color: scheme.onSurface,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ThemeGalleryCard extends StatelessWidget {
  const _ThemeGalleryCard({
    super.key,
    required this.config,
    required this.snapshot,
    required this.active,
    required this.busy,
    required this.onTap,
  });

  final core.CoreDataPreferencesThemeConfigManagerThemeConfig config;
  final ThemePreferenceSnapshot snapshot;
  final bool active;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final darkCard = snapshot.themeMode == ThemeMode.dark;
    final bgColor = darkCard
        ? const Color(0xFF14161D)
        : const Color(0xFFF6F7FB);
    final accentColor =
        snapshot.useCustomColors && snapshot.customPrimaryColor != null
        ? Color(snapshot.customPrimaryColor!)
        : (darkCard ? const Color(0xFF5B6DF8) : scheme.primary);
    final replyBarColor = darkCard
        ? Colors.white.withValues(alpha: 0.14)
        : Colors.black.withValues(alpha: 0.09);

    return Material(
      color: active ? scheme.primary.withValues(alpha: 0.06) : scheme.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: busy ? null : onTap,
        child: Container(
          width: 88,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: active
                  ? scheme.primary
                  : scheme.outlineVariant.withValues(alpha: 0.5),
              width: active ? 1.8 : 1,
            ),
          ),
          child: Column(
            children: <Widget>[
              Expanded(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: (darkCard ? Colors.white : Colors.black)
                          .withValues(alpha: 0.06),
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Align(
                        alignment: Alignment.centerRight,
                        child: Container(
                          width: 34,
                          height: 8,
                          decoration: BoxDecoration(
                            color: accentColor,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          width: 42,
                          height: 8,
                          decoration: BoxDecoration(
                            color: replyBarColor,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                    ],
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
                  fontSize: 12,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                  color: active ? scheme.primary : scheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NewThemeGalleryCard extends StatelessWidget {
  const _NewThemeGalleryCard({required this.busy, required this.onTap});

  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: busy ? null : onTap,
        child: CustomPaint(
          painter: _DashedRRectPainter(
            color: scheme.outlineVariant.withValues(alpha: 0.8),
            radius: 16,
          ),
          child: SizedBox(
            width: 88,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest.withValues(
                      alpha: 0.65,
                    ),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    OperitIcons.add_rounded,
                    size: 18,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '新建主题',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: scheme.onSurfaceVariant,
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

class _DashedRRectPainter extends CustomPainter {
  const _DashedRRectPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      );
    for (final PathMetric metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = (distance + 4.5).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += 8.5;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRRectPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}

class _QuickAppearanceCard extends StatelessWidget {
  const _QuickAppearanceCard({
    required this.snapshot,
    required this.busy,
    required this.onModeChanged,
    required this.onTransparentSurfaceChanged,
    required this.onOpenDetails,
  });

  final ThemePreferenceSnapshot snapshot;
  final bool busy;
  final ValueChanged<ThemeMode> onModeChanged;
  final ValueChanged<bool> onTransparentSurfaceChanged;
  final VoidCallback onOpenDetails;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final divider = Divider(
      height: 1,
      thickness: 1,
      indent: 16,
      endIndent: 16,
      color: scheme.outlineVariant.withValues(alpha: 0.35),
    );

    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    '外观模式',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
                _CompactModeSegmentedPill(
                  value: snapshot.themeMode,
                  busy: busy,
                  labels: (
                    l10n.settingsAppearanceThemeSystem,
                    l10n.settingsAppearanceThemeLight,
                    l10n.settingsAppearanceThemeDark,
                  ),
                  onChanged: onModeChanged,
                ),
              ],
            ),
          ),
          divider,
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    '磨砂表面质感',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
                Switch.adaptive(
                  value: snapshot.transparentSurfaceEnabled,
                  onChanged: busy ? null : onTransparentSurfaceChanged,
                ),
              ],
            ),
          ),
          divider,
          InkWell(
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(18),
            ),
            onTap: busy ? null : onOpenDetails,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '字体、壁纸与对话细节',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                  Text(
                    '前往编辑',
                    style: TextStyle(
                      fontSize: 13,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    OperitIcons.chevron_right_rounded,
                    size: 18,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactModeSegmentedPill extends StatelessWidget {
  const _CompactModeSegmentedPill({
    required this.value,
    required this.busy,
    required this.labels,
    required this.onChanged,
  });

  final ThemeMode value;
  final bool busy;
  final (String system, String light, String dark) labels;
  final ValueChanged<ThemeMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final options = <(ThemeMode, String)>[
      (ThemeMode.system, labels.$1),
      (ThemeMode.light, labels.$2),
      (ThemeMode.dark, labels.$3),
    ];

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: options
            .map((entry) {
              final selected = entry.$1 == value;
              return GestureDetector(
                onTap: busy || selected ? null : () => onChanged(entry.$1),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: selected ? scheme.surface : Colors.transparent,
                    borderRadius: BorderRadius.circular(7),
                    boxShadow: selected
                        ? [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.06),
                              blurRadius: 4,
                              offset: const Offset(0, 1),
                            ),
                          ]
                        : null,
                  ),
                  child: Text(
                    entry.$2,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected
                          ? scheme.onSurface
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              );
            })
            .toList(growable: false),
      ),
    );
  }
}

class _ThemeActionsSheet extends StatelessWidget {
  const _ThemeActionsSheet({
    required this.configName,
    required this.canDelete,
    required this.previewLabel,
    required this.renameLabel,
    required this.duplicateLabel,
    required this.deleteLabel,
  });

  final String configName;
  final bool canDelete;
  final String previewLabel;
  final String renameLabel;
  final String duplicateLabel;
  final String deleteLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final divider = Divider(
      height: 1,
      thickness: 1,
      indent: 16,
      endIndent: 16,
      color: scheme.outlineVariant.withValues(alpha: 0.35),
    );

    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: scheme.outlineVariant.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '$configName操作',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                  _SheetCloseButton(onTap: () => Navigator.of(context).pop()),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                decoration: BoxDecoration(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: scheme.outlineVariant.withValues(alpha: 0.45),
                  ),
                ),
                child: Column(
                  children: <Widget>[
                    _SheetActionTile(
                      icon: OperitIcons.open_in_full_rounded,
                      label: previewLabel,
                      onTap: () => Navigator.of(context).pop('preview'),
                    ),
                    divider,
                    _SheetActionTile(
                      icon: OperitIcons.edit_outlined,
                      label: renameLabel,
                      onTap: () => Navigator.of(context).pop('rename'),
                    ),
                    divider,
                    _SheetActionTile(
                      icon: OperitIcons.content_copy_rounded,
                      label: duplicateLabel,
                      onTap: () => Navigator.of(context).pop('duplicate'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Container(
                decoration: BoxDecoration(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: scheme.outlineVariant.withValues(alpha: 0.45),
                  ),
                ),
                child: _SheetActionTile(
                  icon: OperitIcons.delete_outline_rounded,
                  label: deleteLabel,
                  color: scheme.error,
                  onTap: () => Navigator.of(context).pop('delete'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SheetActionTile extends StatelessWidget {
  const _SheetActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final foreground = color ?? scheme.onSurface;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 19, color: foreground),
            const SizedBox(width: 12),
            Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: foreground,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ThemeCreateSheet extends StatefulWidget {
  const _ThemeCreateSheet({
    required this.configs,
    required this.templates,
    required this.activeName,
    required this.initialSource,
  });

  final List<core.CoreDataPreferencesThemeConfigManagerThemeConfig> configs;
  final List<ThemeTemplateSource> templates;
  final String activeName;
  final String initialSource;

  @override
  State<_ThemeCreateSheet> createState() => _ThemeCreateSheetState();
}

class _ThemeCreateSheetState extends State<_ThemeCreateSheet> {
  final _form = GlobalKey<FormState>();
  final _controller = TextEditingController();
  late String _source = widget.initialSource;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    final copiedConfig = widget.initialSource.startsWith('config:')
        ? widget.configs
              .where((c) => c.id == widget.initialSource.substring(7))
              .firstOrNull
        : null;

    final options =
        <({String id, IconData icon, String title, String subtitle})>[
          if (copiedConfig != null)
            (
              id: 'config:${copiedConfig.id}',
              icon: OperitIcons.content_copy_rounded,
              title: '复制「${copiedConfig.name}」配置',
              subtitle: '保留该主题的字体、配色与交互偏好',
            ),
          (
            id: 'current',
            icon: OperitIcons.content_copy_rounded,
            title: '复制当前主题配置',
            subtitle: '保留「${widget.activeName}」的字体、配色与交互偏好',
          ),
          (
            id: 'defaults',
            icon: OperitIcons.brightness_auto_outlined,
            title: '从出厂默认开始',
            subtitle: '干净纯白纸感与标准流式布局',
          ),
          for (final tpl in widget.templates)
            (
              id: 'template:${tpl.packageName}:${tpl.templateId}',
              icon: OperitIcons.download_outlined,
              title: tpl.label,
              subtitle: tpl.packageName,
            ),
        ];

    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 10, 16, 20 + bottomInset),
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: scheme.outlineVariant.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        '新建主题',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                    _SheetCloseButton(onTap: () => Navigator.of(context).pop()),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: scheme.outlineVariant.withValues(alpha: 0.55),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        l10n.settingsAppearanceThemeConfigName,
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 4),
                      TextFormField(
                        controller: _controller,
                        autofocus: true,
                        decoration: InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          hintText: '输入新主题名称，例如：极简清晨',
                          hintStyle: TextStyle(
                            color: scheme.onSurfaceVariant.withValues(
                              alpha: 0.6,
                            ),
                          ),
                          contentPadding: EdgeInsets.zero,
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? l10n.settingsAppearanceThemeConfigNameRequired
                            : null,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  '选择起始模板',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 240),
                  child: SingleChildScrollView(
                    child: Column(
                      children: options
                          .map((opt) {
                            final selected = _source == opt.id;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () => setState(() => _source = opt.id),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 11,
                                  ),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? scheme.primary.withValues(alpha: 0.05)
                                        : scheme.surface,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: selected
                                          ? scheme.primary
                                          : scheme.outlineVariant.withValues(
                                              alpha: 0.5,
                                            ),
                                      width: selected ? 1.6 : 1,
                                    ),
                                  ),
                                  child: Row(
                                    children: <Widget>[
                                      Container(
                                        width: 34,
                                        height: 34,
                                        decoration: BoxDecoration(
                                          color: scheme.surfaceContainerHighest
                                              .withValues(alpha: 0.65),
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        child: Icon(
                                          opt.icon,
                                          size: 18,
                                          color: selected
                                              ? scheme.primary
                                              : scheme.onSurfaceVariant,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: <Widget>[
                                            Text(
                                              opt.title,
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                                color: scheme.onSurface,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              opt.subtitle,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: scheme.onSurfaceVariant,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Icon(
                                        selected
                                            ? OperitIcons.check_rounded
                                            : Icons.radio_button_unchecked,
                                        size: 20,
                                        color: selected
                                            ? scheme.primary
                                            : scheme.outlineVariant,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          })
                          .toList(growable: false),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 46,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () {
                      if (_form.currentState!.validate()) {
                        Navigator.of(context).pop(
                          ThemeCreationChoice(_controller.text.trim(), _source),
                        );
                      }
                    },
                    child: const Text(
                      '创建并进入编辑',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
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

class _SheetCloseButton extends StatelessWidget {
  const _SheetCloseButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerHighest.withValues(alpha: 0.7),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 32,
          height: 32,
          child: Icon(
            OperitIcons.close_rounded,
            size: 16,
            color: scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        message,
        style: TextStyle(fontSize: 13, color: scheme.onErrorContainer),
      ),
    );
  }
}

class _EmptyThemeHub extends StatelessWidget {
  const _EmptyThemeHub({
    required this.busy,
    required this.error,
    required this.onCreate,
  });

  final bool busy;
  final String? error;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (error != null) ...[
              _ErrorBanner(message: error!),
              const SizedBox(height: 16),
            ],
            const Text('暂无已保存的主题配置'),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: busy ? null : onCreate,
              child: const Text('新建主题'),
            ),
          ],
        ),
      ),
    );
  }
}
