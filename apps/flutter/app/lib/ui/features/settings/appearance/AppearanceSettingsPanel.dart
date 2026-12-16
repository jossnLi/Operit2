// ignore_for_file: file_names

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:operit_ui/operit_ui.dart'
    show OperitPalette, ThemeGlassSurfaceGroup;

import '../../../../core/bridge/ProxyCoreRuntimeBridge.dart';
import '../../../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../../../data/preferences/UserPreferencesManager.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../common/icons/operit_icons.dart';
import '../../../theme/OperitTheme.dart';
import '../../../theme/OperitThemeAssets.dart';
import '../../chat/components/style/bubble/AiTypingIndicator.dart';
import '../../chat/components/style/bubble/BubbleSurface.dart';
import 'AppearanceColorsSheet.dart';
import 'AppearanceMetaSheet.dart';
import 'BubbleImageAdjustEditor.dart';
import 'ChatAppearancePreview.dart';
import 'DeviceFontPicker.dart';
import 'ThemeConfigurationControl.dart';

enum _AppearanceTab { theme, bubbles, interaction }

class AppearanceSettingsPanel extends StatelessWidget {
  const AppearanceSettingsPanel({
    super.key,
    this.clients = const GeneratedCoreProxyClients(ProxyCoreRuntimeBridge()),
  });

  final GeneratedCoreProxyClients clients;

  @override
  Widget build(BuildContext context) {
    return ThemeConfigurationControl(
      clients: clients,
      onAppearanceChanged: OperitTheme.of(context).reloadTheme,
      onEdit: (name) => Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (context) => Scaffold(
            appBar: AppBar(
              leading: IconButton(
                icon: const Icon(OperitIcons.chevron_left_rounded, size: 22),
                onPressed: () => Navigator.of(context).pop(),
              ),
              title: Text(
                AppLocalizations.of(context)!.settingsAppearanceEditorTitle,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.3,
                ),
              ),
              centerTitle: true,
            ),
            body: ThemeGlassSurfaceGroup(
              child: _AppearanceThemeEditor(clients: clients),
            ),
          ),
        ),
      ),
    );
  }
}

class _AppearanceThemeEditor extends StatefulWidget {
  const _AppearanceThemeEditor({required this.clients});

  final GeneratedCoreProxyClients clients;

  @override
  State<_AppearanceThemeEditor> createState() => _AppearanceThemeEditorState();
}

class _AppearanceThemeEditorState extends State<_AppearanceThemeEditor> {
  static const List<int> _quickThemeColors = <int>[
    0xFF2563EB,
    0xFFD97757,
    0xFF6366F1,
    0xFF10A37F,
    0xFF18181B,
  ];

  bool _busyBackground = false;

  Future<void> _pickBackgroundImage(OperitThemeController controller) async {
    if (_busyBackground) {
      return;
    }
    setState(() => _busyBackground = true);
    try {
      const group = XTypeGroup(
        label: 'images',
        extensions: <String>['png', 'jpg', 'jpeg', 'webp'],
      );
      final file = await openFile(
        acceptedTypeGroups: const <XTypeGroup>[group],
      );
      if (file == null || !mounted) {
        return;
      }
      final imported = await ThemeAssetStore(
        runtimeStorage: widget.clients.repositoryRuntimeStorageRepository,
      ).importFile(file);
      await controller.saveThemeSettings(
        useBackgroundImage: true,
        backgroundImageUri: imported.storagePath,
        backgroundMediaType: UserPreferencesManager.MEDIA_TYPE_IMAGE,
      );
    } finally {
      if (mounted) {
        setState(() => _busyBackground = false);
      }
    }
  }

  Future<void> _pickBackgroundVideo(OperitThemeController controller) async {
    if (_busyBackground) {
      return;
    }
    setState(() => _busyBackground = true);
    try {
      const group = XTypeGroup(
        label: 'videos',
        extensions: <String>['mp4', 'mov', 'webm'],
      );
      final file = await openFile(
        acceptedTypeGroups: const <XTypeGroup>[group],
      );
      if (file == null || !mounted) {
        return;
      }
      final imported = await ThemeAssetStore(
        runtimeStorage: widget.clients.repositoryRuntimeStorageRepository,
      ).importFile(file);
      await controller.saveThemeSettings(
        useBackgroundImage: true,
        backgroundImageUri: imported.storagePath,
        backgroundMediaType: UserPreferencesManager.MEDIA_TYPE_VIDEO,
      );
    } finally {
      if (mounted) {
        setState(() => _busyBackground = false);
      }
    }
  }

  Future<void> _showBackgroundPicker(
    BuildContext context,
    OperitThemeController controller,
    ThemePreferenceSnapshot snap,
  ) async {
    final scheme = Theme.of(context).colorScheme;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => Container(
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          16 + MediaQuery.of(sheetCtx).viewPadding.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              '自定义背景',
              style: Theme.of(
                sheetCtx,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            ListTile(
              leading: const Icon(Icons.image_outlined),
              title: const Text('选择静态图片'),
              onTap: () {
                Navigator.of(sheetCtx).pop();
                _pickBackgroundImage(controller);
              },
            ),
            ListTile(
              leading: const Icon(Icons.videocam_outlined),
              title: const Text('选择动态视频'),
              onTap: () {
                Navigator.of(sheetCtx).pop();
                _pickBackgroundVideo(controller);
              },
            ),
            if (snap.useBackgroundImage)
              ListTile(
                leading: Icon(Icons.hide_image_outlined, color: scheme.error),
                title: Text('关闭背景壁纸', style: TextStyle(color: scheme.error)),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  controller.saveThemeSettings(useBackgroundImage: false);
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _showFontPicker(
    BuildContext context,
    OperitThemeController controller,
    ThemePreferenceSnapshot snap,
  ) async {
    final scheme = Theme.of(context).colorScheme;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => Container(
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          16 + MediaQuery.of(sheetCtx).viewPadding.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              '全局字体',
              style: Theme.of(
                sheetCtx,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            ListTile(
              title: const Text('系统默认'),
              trailing: snap.fontType == UserPreferencesManager.FONT_TYPE_SYSTEM
                  ? Icon(
                      OperitIcons.check_circle_outline_rounded,
                      color: scheme.primary,
                    )
                  : null,
              onTap: () {
                Navigator.of(sheetCtx).pop();
                controller.saveThemeSettings(
                  useCustomFont: false,
                  fontType: UserPreferencesManager.FONT_TYPE_SYSTEM,
                );
              },
            ),
            ListTile(
              title: const Text('选择设备已安装字体'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () async {
                Navigator.of(sheetCtx).pop();
                final picked = await showDeviceFontPicker(
                  context,
                  selectedName: snap.systemFontName,
                );
                if (picked != null && mounted) {
                  await controller.saveThemeSettings(
                    useCustomFont: true,
                    fontType: UserPreferencesManager.FONT_TYPE_DEVICE,
                    systemFontName: picked.family,
                  );
                }
              },
            ),
            ListTile(
              title: const Text('导入字体文件 (.ttf / .otf)'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () async {
                Navigator.of(sheetCtx).pop();
                const group = XTypeGroup(
                  label: 'fonts',
                  extensions: <String>['ttf', 'otf'],
                );
                final file = await openFile(
                  acceptedTypeGroups: const <XTypeGroup>[group],
                );
                if (file != null && mounted) {
                  final imported = await ThemeAssetStore(
                    runtimeStorage:
                        widget.clients.repositoryRuntimeStorageRepository,
                  ).importFontFile(file);
                  await controller.saveThemeSettings(
                    useCustomFont: true,
                    fontType: UserPreferencesManager.FONT_TYPE_FILE,
                    customFontPath: imported.storagePath,
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showBubbleAdvancedSheet(
    BuildContext context,
    OperitThemeController controller,
    ThemePreferenceSnapshot snap,
  ) async {
    final scheme = Theme.of(context).colorScheme;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => Container(
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          16 + MediaQuery.of(sheetCtx).viewPadding.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              '气泡背景图与独立字体',
              style: Theme.of(
                sheetCtx,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.wallpaper_rounded),
              title: const Text('设置用户气泡背景图'),
              subtitle: Text(snap.bubbleUserUseImage ? '已启用自定义背景图' : '未启用'),
              onTap: () async {
                Navigator.of(sheetCtx).pop();
                const group = XTypeGroup(
                  label: 'images',
                  extensions: <String>['png', 'jpg', 'jpeg', 'webp'],
                );
                final file = await openFile(
                  acceptedTypeGroups: const <XTypeGroup>[group],
                );
                if (file == null || !mounted) {
                  return;
                }
                final imported = await ThemeAssetStore(
                  runtimeStorage:
                      widget.clients.repositoryRuntimeStorageRepository,
                ).importFile(file);
                await controller.saveAppearanceFields(<String, Object?>{
                  'bubbleUserUseImage': true,
                  'bubbleUserImageUri': imported.storagePath,
                });
              },
            ),
            if (snap.bubbleUserUseImage &&
                (snap.bubbleUserImageUri?.isNotEmpty ?? false))
              ListTile(
                leading: const Icon(Icons.crop_rounded),
                title: const Text('调整用户气泡图片裁剪'),
                onTap: () async {
                  Navigator.of(sheetCtx).pop();
                  await Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) => Scaffold(
                        appBar: AppBar(title: const Text('用户气泡图片裁剪')),
                        body: BubbleImageAdjustEditor(
                          initialStyle: BubbleImageStyle(
                            imagePath: snap.bubbleUserImageUri!,
                            renderMode: snap.bubbleUserImageRenderMode,
                            cropLeftRatio: snap.bubbleUserImageCropLeft,
                            cropTopRatio: snap.bubbleUserImageCropTop,
                            cropRightRatio: snap.bubbleUserImageCropRight,
                            cropBottomRatio: snap.bubbleUserImageCropBottom,
                            repeatXStartRatio: snap.bubbleUserImageRepeatStart,
                            repeatXEndRatio: snap.bubbleUserImageRepeatEnd,
                            repeatYStartRatio: snap.bubbleUserImageRepeatYStart,
                            repeatYEndRatio: snap.bubbleUserImageRepeatYEnd,
                            imageScale: snap.bubbleUserImageScale,
                          ),
                          onChanged: (result) =>
                              controller.saveAppearanceFields(<String, Object?>{
                                'bubbleUserImageCropLeft': result.cropLeftRatio,
                                'bubbleUserImageCropTop': result.cropTopRatio,
                                'bubbleUserImageCropRight':
                                    result.cropRightRatio,
                                'bubbleUserImageCropBottom':
                                    result.cropBottomRatio,
                                'bubbleUserImageRepeatStart':
                                    result.repeatXStartRatio,
                                'bubbleUserImageRepeatEnd':
                                    result.repeatXEndRatio,
                                'bubbleUserImageRepeatYStart':
                                    result.repeatYStartRatio,
                                'bubbleUserImageRepeatYEnd':
                                    result.repeatYEndRatio,
                                'bubbleUserImageScale': result.imageScale,
                                'bubbleUserImageRenderMode': result.renderMode,
                              }),
                          previewBuilder: (ctx, style) => Container(
                            padding: const EdgeInsets.all(16),
                            alignment: Alignment.center,
                            child: BubbleSurface(
                              imageStyle: style,
                              color: Theme.of(ctx).colorScheme.primary,
                              borderRadius: BorderRadius.circular(16),
                              child: const Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                child: Text(
                                  '气泡图片实时裁剪预览',
                                  style: TextStyle(color: Colors.white),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ListTile(
              leading: const Icon(Icons.font_download_outlined),
              title: const Text('重置气泡独立字体为跟随全局'),
              onTap: () {
                Navigator.of(sheetCtx).pop();
                controller.saveAppearanceFields(<String, Object?>{
                  'bubbleUserUseCustomFont': false,
                  'bubbleAiUseCustomFont': false,
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showTypingStyleSheet(
    BuildContext context,
    OperitThemeController controller,
    ThemePreferenceSnapshot snap,
  ) async {
    final scheme = Theme.of(context).colorScheme;
    final options = <(String, String)>[
      (AiTypingStyle.dots.name, '跳动圆点 (默认)'),
      (AiTypingStyle.sparkle.name, '星芒闪烁'),
      (AiTypingStyle.orbit.name, '星环旋转'),
      (AiTypingStyle.waveform.name, '声波律动'),
      (AiTypingStyle.none.name, '关闭动画'),
    ];
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => Container(
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          16 + MediaQuery.of(sheetCtx).viewPadding.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              '生成指示动画',
              style: Theme.of(
                sheetCtx,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            for (final opt in options)
              ListTile(
                title: Text(opt.$2),
                trailing: snap.aiTypingStyle == opt.$1
                    ? Icon(
                        OperitIcons.check_circle_outline_rounded,
                        color: scheme.primary,
                      )
                    : null,
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  controller.saveAppearanceFields(<String, Object?>{
                    'aiTypingStyle': opt.$1,
                  });
                },
              ),
            SwitchListTile.adaptive(
              title: const Text('附带状态文本'),
              value: snap.aiTypingShowText,
              onChanged: (v) {
                controller.saveAppearanceFields(<String, Object?>{
                  'aiTypingShowText': v,
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  String _fontLabel(ThemePreferenceSnapshot snap) {
    if (!snap.useCustomFont ||
        snap.fontType == UserPreferencesManager.FONT_TYPE_SYSTEM) {
      return '系统默认';
    }
    if (snap.fontType == UserPreferencesManager.FONT_TYPE_DEVICE) {
      return snap.systemFontName?.isNotEmpty == true
          ? snap.systemFontName!
          : '设备字体';
    }
    return '自定义字体';
  }

  String _metaSummary(ThemePreferenceSnapshot snap) {
    final items = <String>[
      if (snap.showModelName) '模型名',
      if (snap.showModelProvider) '供应商',
      if (snap.showMessageTimingStats) '耗时',
      if (snap.showMessageTokenStats) 'Token',
    ];
    return items.isEmpty ? '未开启' : items.join(' · ');
  }

  String _typingStyleName(String style) {
    if (style == AiTypingStyle.sparkle.name) return '星芒闪烁';
    if (style == AiTypingStyle.orbit.name) return '星环旋转';
    if (style == AiTypingStyle.waveform.name) return '声波律动';
    if (style == AiTypingStyle.none.name) return '已关闭';
    return '标准';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;

    return DefaultTabController(
      length: _AppearanceTab.values.length,
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Container(
                  height: 38,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: TabBar(
                    dividerColor: Colors.transparent,
                    indicatorSize: TabBarIndicatorSize.tab,
                    indicator: BoxDecoration(
                      color: dark ? scheme.surfaceContainerHigh : Colors.white,
                      borderRadius: BorderRadius.circular(9),
                      boxShadow: dark
                          ? null
                          : <BoxShadow>[
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.06),
                                blurRadius: 2,
                                offset: const Offset(0, 1),
                              ),
                            ],
                    ),
                    labelColor: scheme.onSurface,
                    unselectedLabelColor: scheme.onSurfaceVariant,
                    labelStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                    unselectedLabelStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                    tabs: const <Widget>[
                      Tab(text: '主题'),
                      Tab(text: '对话'),
                      Tab(text: '交互'),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: TabBarView(
              children: <Widget>[
                _buildThemeTab(context),
                _buildBubblesTab(context),
                _buildInteractionTab(context),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildThemeTab(BuildContext context) {
    final controller = OperitTheme.of(context);
    final snap = controller.themePreferenceSnapshot;
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = dark ? scheme.surfaceContainerHigh : const Color(0xFFF8F9FB);

    final activeColor = snap.useCustomColors
        ? (snap.customPrimaryColor ?? 0xFF2563EB)
        : 0xFF2563EB;

    return ListView(
      key: const PageStorageKey<String>('appearance-settings-list:theme'),
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 28),
      children: <Widget>[
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // 实时主题预览窗（包含 ChatAppearancePreview 保障兼容与实时渲染）
                Container(
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: scheme.primary.withValues(alpha: 0.16),
                    ),
                  ),
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.surface.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '实时预览',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: scheme.primary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 168),
                          child: const SingleChildScrollView(
                            physics: NeverScrollableScrollPhysics(),
                            child: ChatAppearancePreview(
                              showInputPreview: false,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _SectionHeader(title: '外观模式'),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _ThemeModeCard(
                        label: '跟随系统',
                        selected: snap.themeMode == ThemeMode.system,
                        mode: ThemeMode.system,
                        onTap: () => controller.setThemeMode(ThemeMode.system),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _ThemeModeCard(
                        label: '浅色',
                        selected: snap.themeMode == ThemeMode.light,
                        mode: ThemeMode.light,
                        onTap: () => controller.setThemeMode(ThemeMode.light),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _ThemeModeCard(
                        label: '深色',
                        selected: snap.themeMode == ThemeMode.dark,
                        mode: ThemeMode.dark,
                        onTap: () => controller.setThemeMode(ThemeMode.dark),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _SectionHeader(
                  title: '色彩与表面材质',
                  actionLabel: '自定义配色 ›',
                  onAction: () => showAppearanceColorsSheet(
                    context: context,
                    initialTab: 0,
                  ),
                ),
                _GroupedCard(
                  color: cardBg,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          const Text(
                            '主题强调色',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Row(
                            children: <Widget>[
                              for (final hex in _quickThemeColors) ...<Widget>[
                                GestureDetector(
                                  onTap: () => controller.saveThemeSettings(
                                    useCustomColors: hex != 0xFF2563EB,
                                    customPrimaryColor: hex,
                                  ),
                                  child: Container(
                                    width: 24,
                                    height: 24,
                                    margin: const EdgeInsets.only(left: 8),
                                    decoration: BoxDecoration(
                                      color: Color(hex),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: activeColor == hex
                                            ? scheme.primary
                                            : Colors.transparent,
                                        width: 2,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                    _hairline(scheme),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                const Text(
                                  '消息表面质感',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '磨砂玻璃可透出背景层次',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: OperitPalette.of(context).ink3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          _MiniSegment(
                            options: const <String>['纯色', '磨砂'],
                            selectedIndex: snap.transparentSurfaceEnabled
                                ? 1
                                : 0,
                            onSelected: (idx) => controller.saveThemeSettings(
                              transparentSurfaceEnabled: idx == 1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _SectionHeader(title: '背景壁纸'),
                _GroupedCard(
                  color: cardBg,
                  children: <Widget>[
                    InkWell(
                      onTap: () =>
                          _showBackgroundPicker(context, controller, snap),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  const Text(
                                    '自定义背景',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    snap.useBackgroundImage
                                        ? '已启用${snap.backgroundMediaType == UserPreferencesManager.MEDIA_TYPE_VIDEO ? "动态视频" : "静态壁纸"}'
                                        : '当前未开启 · 默认纯净底色',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: OperitPalette.of(context).ink3,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              snap.useBackgroundImage ? '更换' : '选择图片/视频',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: OperitPalette.of(context).ink3,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (snap.useBackgroundImage) ...<Widget>[
                      _hairline(scheme),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            const Text(
                              '背景不透明度',
                              style: TextStyle(fontSize: 13),
                            ),
                            Text(
                              '${(snap.backgroundImageOpacity * 100).round()}%',
                              style: TextStyle(
                                fontSize: 12,
                                color: scheme.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Slider(
                        value: snap.backgroundImageOpacity.clamp(0.1, 1.0),
                        min: 0.1,
                        max: 1.0,
                        onChanged: (v) => controller.previewThemeSettings(
                          backgroundImageOpacity: v,
                        ),
                        onChangeEnd: (v) => controller.saveThemeSettings(
                          backgroundImageOpacity: v,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 16),
                _SectionHeader(title: '字体与缩放'),
                _GroupedCard(
                  color: cardBg,
                  children: <Widget>[
                    InkWell(
                      onTap: () => _showFontPicker(context, controller, snap),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: <Widget>[
                            const Text(
                              '全局字体',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              _fontLabel(snap),
                              style: TextStyle(
                                fontSize: 12.5,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: OperitPalette.of(context).ink3,
                            ),
                          ],
                        ),
                      ),
                    ),
                    _hairline(scheme),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          const Text(
                            '文字大小',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Row(
                            children: <Widget>[
                              for (final opt in const <(String, double)>[
                                ('小', 0.9),
                                ('标准', 1.0),
                                ('大', 1.12),
                                ('特大', 1.25),
                              ]) ...<Widget>[
                                GestureDetector(
                                  onTap: () => controller.saveThemeSettings(
                                    fontScale: opt.$2,
                                  ),
                                  child: Container(
                                    margin: const EdgeInsets.only(left: 6),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          (snap.fontScale - opt.$2).abs() < 0.05
                                          ? scheme.onSurface
                                          : scheme.surface,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color:
                                            (snap.fontScale - opt.$2).abs() <
                                                0.05
                                            ? scheme.onSurface
                                            : scheme.outlineVariant,
                                      ),
                                    ),
                                    child: Text(
                                      opt.$1,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color:
                                            (snap.fontScale - opt.$2).abs() <
                                                0.05
                                            ? scheme.surface
                                            : scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBubblesTab(BuildContext context) {
    final controller = OperitTheme.of(context);
    final snap = controller.themePreferenceSnapshot;
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = dark ? scheme.surfaceContainerHigh : const Color(0xFFF8F9FB);
    final isStream =
        snap.aiChatStyle == UserPreferencesManager.CHAT_STYLE_CURSOR;

    final currentPadding = snap.bubbleAiContentPaddingLeft;
    final densityIndex = currentPadding <= 10
        ? 0
        : (currentPadding >= 18 ? 2 : 1);

    return ListView(
      key: const PageStorageKey<String>('appearance-settings-list:bubbles'),
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 28),
      children: <Widget>[
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: scheme.outlineVariant.withValues(alpha: 0.75),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Align(
                        alignment: Alignment.centerRight,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Text(
                            '对比一下流式阅读和气泡模式',
                            style: TextStyle(fontSize: 11.5),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          if (snap.bubbleShowAvatar) ...<Widget>[
                            CircleAvatar(
                              radius: 11,
                              backgroundColor: scheme.primary.withValues(
                                alpha: 0.14,
                              ),
                              child: Text(
                                'AI',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  color: scheme.primary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'gemini-2.5-pro · 1.2s',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: OperitPalette.of(context).ink3,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Container(
                                  padding: isStream
                                      ? EdgeInsets.zero
                                      : const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
                                  decoration: isStream
                                      ? null
                                      : BoxDecoration(
                                          color: scheme.surface,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          border: Border.all(
                                            color: scheme.outlineVariant,
                                          ),
                                        ),
                                  child: const Text(
                                    '无框流式更适合长文与代码阅读，减少视觉边框干扰。',
                                    style: TextStyle(
                                      fontSize: 12,
                                      height: 1.45,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _SectionHeader(title: '消息呈现方式'),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _StyleOptionCard(
                        title: '无框流式',
                        description: 'ChatGPT / Claude 风格，全宽排版适合长文阅读',
                        selected: isStream,
                        onTap: () => controller
                            .saveAppearanceFields(const <String, Object?>{
                              'aiChatStyle':
                                  UserPreferencesManager.CHAT_STYLE_CURSOR,
                              'userChatStyle':
                                  UserPreferencesManager.CHAT_STYLE_CURSOR,
                            }),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _StyleOptionCard(
                        title: '经典气泡',
                        description: '左右对话气泡，支持独立配色与贴纸背景',
                        selected: !isStream,
                        onTap: () => controller
                            .saveAppearanceFields(const <String, Object?>{
                              'aiChatStyle':
                                  UserPreferencesManager.CHAT_STYLE_BUBBLE,
                              'userChatStyle':
                                  UserPreferencesManager.CHAT_STYLE_BUBBLE,
                            }),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _SectionHeader(title: '排版与头像'),
                _GroupedCard(
                  color: cardBg,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          const Text(
                            '消息间距密度',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          _MiniSegment(
                            options: const <String>['紧凑', '标准', '舒展'],
                            selectedIndex: densityIndex,
                            onSelected: (idx) {
                              final pad = switch (idx) {
                                0 => 8.0,
                                2 => 20.0,
                                _ => 14.0,
                              };
                              controller.saveAppearanceFields(<String, Object?>{
                                'bubbleUserContentPaddingLeft': pad,
                                'bubbleUserContentPaddingRight': pad,
                                'bubbleAiContentPaddingLeft': pad,
                                'bubbleAiContentPaddingRight': pad,
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                    _hairline(scheme),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                const Text(
                                  '显示角色头像',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '圆形头像 · 简洁对齐气泡边栏',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: OperitPalette.of(context).ink3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch.adaptive(
                            value: snap.bubbleShowAvatar,
                            onChanged: (v) => controller.saveAppearanceFields(
                              <String, Object?>{'bubbleShowAvatar': v},
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _SectionHeader(title: '细节定制'),
                _GroupedCard(
                  color: cardBg,
                  children: <Widget>[
                    InkWell(
                      onTap: () => showAppearanceMetaSheet(context),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: <Widget>[
                            const Text(
                              '消息元信息展示',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              _metaSummary(snap),
                              style: TextStyle(
                                fontSize: 12.5,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: OperitPalette.of(context).ink3,
                            ),
                          ],
                        ),
                      ),
                    ),
                    _hairline(scheme),
                    InkWell(
                      onTap: () => showAppearanceColorsSheet(
                        context: context,
                        initialTab: 1,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: <Widget>[
                            const Text(
                              '消息配色定制',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const Spacer(),
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: Color(
                                  snap.bubbleUserBubbleColor ?? 0xFF2563EB,
                                ),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: scheme.outlineVariant,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: Color(
                                  snap.bubbleAiBubbleColor ?? 0xFFF1F4F9,
                                ),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: scheme.outlineVariant,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: OperitPalette.of(context).ink3,
                            ),
                          ],
                        ),
                      ),
                    ),
                    _hairline(scheme),
                    InkWell(
                      onTap: () =>
                          _showBubbleAdvancedSheet(context, controller, snap),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: <Widget>[
                            const Text(
                              '气泡背景图与独立字体',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              snap.bubbleUserUseImage ? '已定制' : '跟随全局',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: OperitPalette.of(context).ink3,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInteractionTab(BuildContext context) {
    final controller = OperitTheme.of(context);
    final snap = controller.themePreferenceSnapshot;
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = dark ? scheme.surfaceContainerHigh : const Color(0xFFF8F9FB);
    final isAgentInput =
        snap.inputStyle == UserPreferencesManager.INPUT_STYLE_AGENT;

    return ListView(
      key: const PageStorageKey<String>('appearance-settings-list:interaction'),
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 28),
      children: <Widget>[
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: scheme.outlineVariant.withValues(alpha: 0.75),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.surface,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: scheme.outlineVariant),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: scheme.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '已思考 2.4 秒 · 正在生成回复...',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: scheme.outlineVariant),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Text(
                              '问点什么...',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: OperitPalette.of(context).ink3,
                              ),
                            ),
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: scheme.onSurface,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.arrow_upward_rounded,
                                size: 14,
                                color: scheme.surface,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _SectionHeader(title: '输入栏布局'),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _StyleOptionCard(
                        title: 'Agent 悬浮胶囊',
                        description: '集成模型席位与思考滑块，前沿工作台体验',
                        selected: isAgentInput,
                        onTap: () => controller.saveAppearanceFields(
                          const <String, Object?>{
                            'inputStyle':
                                UserPreferencesManager.INPUT_STYLE_AGENT,
                          },
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _StyleOptionCard(
                        title: '经典底栏',
                        description: '贴底工具栏，适合单手快速发送消息',
                        selected: !isAgentInput,
                        onTap: () => controller
                            .saveAppearanceFields(const <String, Object?>{
                              'inputStyle':
                                  UserPreferencesManager.INPUT_STYLE_CLASSIC,
                            }),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _SectionHeader(title: 'AI 响应与动态反馈'),
                _GroupedCard(
                  color: cardBg,
                  children: <Widget>[
                    _SwitchRow(
                      title: '展示思考过程',
                      subtitle: '在回复上方折叠展示模型的推理步骤',
                      value: snap.showThinkingProcess,
                      onChanged: (v) => controller.saveAppearanceFields(
                        <String, Object?>{'showThinkingProcess': v},
                      ),
                    ),
                    _hairline(scheme),
                    _SwitchRow(
                      title: '输入处理状态指示',
                      subtitle: '读取附件或调用工具时展示实时状态',
                      value: snap.showInputProcessingStatus,
                      onChanged: (v) => controller.saveAppearanceFields(
                        <String, Object?>{'showInputProcessingStatus': v},
                      ),
                    ),
                    _hairline(scheme),
                    InkWell(
                      onTap: () =>
                          _showTypingStyleSheet(context, controller, snap),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  const Text(
                                    '生成指示动画',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '脉冲光点 · 附带状态文本',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: OperitPalette.of(context).ink3,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              _typingStyleName(snap.aiTypingStyle),
                              style: TextStyle(
                                fontSize: 12.5,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: OperitPalette.of(context).ink3,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _SectionHeader(title: '快捷行为'),
                _GroupedCard(
                  color: cardBg,
                  children: <Widget>[
                    _SwitchRow(
                      title: '悬浮输入栏',
                      subtitle: '底部留白悬浮，增强视野通透感',
                      value: snap.chatInputFloating,
                      onChanged: (v) => controller.saveAppearanceFields(
                        <String, Object?>{'chatInputFloating': v},
                      ),
                    ),
                    _hairline(scheme),
                    _SwitchRow(
                      title: '减弱动效',
                      subtitle: '减少打字指示与界面过渡动画',
                      value: snap.aiTypingRespectReduceMotion,
                      onChanged: (v) => controller.saveAppearanceFields(
                        <String, Object?>{'aiTypingRespectReduceMotion': v},
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _hairline(ColorScheme scheme) => Divider(
    height: 1,
    indent: 14,
    endIndent: 14,
    color: scheme.outlineVariant.withValues(alpha: 0.45),
  );
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.actionLabel, this.onAction});

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 0, 2, 7),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: scheme.onSurfaceVariant,
            ),
          ),
          if (actionLabel != null && onAction != null)
            GestureDetector(
              onTap: onAction,
              child: Text(
                actionLabel!,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: scheme.primary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _GroupedCard extends StatelessWidget {
  const _GroupedCard({required this.color, required this.children});

  final Color color;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.75),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}

class _ThemeModeCard extends StatelessWidget {
  const _ThemeModeCard({
    required this.label,
    required this.selected,
    required this.mode,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final ThemeMode mode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg = selected
        ? scheme.primary.withValues(alpha: 0.08)
        : (dark ? scheme.surfaceContainerHigh : const Color(0xFFF8F9FB));

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected
                ? scheme.primary
                : scheme.outlineVariant.withValues(alpha: 0.75),
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          children: <Widget>[
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Container(
                height: 36,
                decoration: BoxDecoration(
                  border: Border.all(
                    color: Colors.black.withValues(alpha: 0.08),
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    if (mode != ThemeMode.dark)
                      Expanded(child: _miniPreviewHalf(light: true)),
                    if (mode != ThemeMode.light)
                      Expanded(child: _miniPreviewHalf(light: false)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: selected ? scheme.primary : scheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniPreviewHalf({required bool light}) {
    return Container(
      color: light ? Colors.white : const Color(0xFF181A20),
      padding: const EdgeInsets.all(5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Container(
            height: 4,
            width: 24,
            decoration: BoxDecoration(
              color: light ? const Color(0xFFE5E7EB) : const Color(0xFF2E323D),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerRight,
            child: Container(
              height: 4,
              width: 18,
              decoration: BoxDecoration(
                color: light
                    ? const Color(0xFF2563EB)
                    : const Color(0xFF3B82F6),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StyleOptionCard extends StatelessWidget {
  const _StyleOptionCard({
    required this.title,
    required this.description,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String description;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? scheme.primary.withValues(alpha: 0.08)
              : (dark ? scheme.surfaceContainerHigh : const Color(0xFFF8F9FB)),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected
                ? scheme.primary
                : scheme.outlineVariant.withValues(alpha: 0.75),
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: selected ? scheme.primary : scheme.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                height: 1.35,
                color: OperitPalette.of(context).ink3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniSegment extends StatelessWidget {
  const _MiniSegment({
    required this.options,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<String> options;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (var i = 0; i < options.length; i++)
            GestureDetector(
              onTap: () => onSelected(i),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: selectedIndex == i
                      ? (dark ? scheme.surfaceContainerHigh : Colors.white)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(
                  options[i],
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: selectedIndex == i
                        ? FontWeight.w600
                        : FontWeight.w500,
                    color: selectedIndex == i
                        ? scheme.onSurface
                        : scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: OperitPalette.of(context).ink3,
                  ),
                ),
              ],
            ),
          ),
          Switch.adaptive(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
