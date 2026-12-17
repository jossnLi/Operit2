// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:operit2/ui/common/icons/operit_icons.dart';
import 'package:operit_ui/operit_ui.dart' show OperitPalette;

import '../../../../core/bridge/ProxyCoreRuntimeBridge.dart';
import '../../../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../../../core/proxy/generated/CoreProxyModels.g.dart' as core_proxy;
import '../../../../l10n/generated/app_localizations.dart';
import '../../../common/components/M3LoadingIndicator.dart';
import '../../../theme/OperitGlassSurface.dart';

class ToolSettingsPanel extends StatefulWidget {
  const ToolSettingsPanel({super.key, GeneratedCoreProxyClients? clients})
    : clients =
          clients ?? const GeneratedCoreProxyClients(ProxyCoreRuntimeBridge());

  final GeneratedCoreProxyClients clients;

  @override
  State<ToolSettingsPanel> createState() => _ToolSettingsPanelState();
}

class _ToolSettingsPanelState extends State<ToolSettingsPanel>
    with WidgetsBindingObserver {
  Future<_ToolSettingsData>? _future;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _future = _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _reload();
    }
  }

  Future<_ToolSettingsData> _load() async {
    final host = await widget.clients.servicesRuntimeHostInfoService
        .runtimeHostDescriptor();
    return _ToolSettingsData(
      permissionMode: await widget.clients.permissionsToolPermissionSystem
          .getAiPermissionMode(),
      host: host,
      hostRequirements: await _HostAuthorizationBridge.requirements(host),
      mcpStartupTimeoutSeconds: await widget.clients.preferencesApiPreferences
          .getMcpStartupTimeoutSeconds(),
      toolPkgPreHookTimeoutSeconds: await widget
          .clients
          .preferencesApiPreferences
          .getToolPkgPreHookTimeoutSeconds(),
    );
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  Future<void> _setPermissionMode(_PermissionMode mode) async {
    await widget.clients.permissionsToolPermissionSystem.saveAiPermissionMode(
      mode: mode.permissionMode,
    );
    if (mounted) {
      _reload();
    }
  }

  Future<void> _requestHostAuthorization(_HostRequirement requirement) async {
    try {
      final data = await _future!;
      await _HostAuthorizationBridge.request(data.host.id, requirement.id);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('授权失败：$error')));
      }
    } finally {
      if (mounted) {
        _reload();
      }
    }
  }

  Future<void> _editMcpStartupTimeout(_ToolSettingsData data) async {
    final l10n = AppLocalizations.of(context)!;
    final seconds = await _TimeoutEditorSheet.show(
      context: context,
      title: l10n.settingsToolsMcpStartupTimeout,
      description: '单次启动外部 MCP 工具进程的最长等待时间，超时后将自动中断。',
      unitLabel: '秒',
      initialValue: data.mcpStartupTimeoutSeconds,
    );
    if (seconds == null) {
      return;
    }
    await widget.clients.preferencesApiPreferences.saveMcpStartupTimeoutSeconds(
      seconds: seconds,
    );
    if (mounted) {
      _reload();
    }
  }

  /// Edits the total deadline shared by one ToolPkg pre-hook chain.
  Future<void> _editToolPkgPreHookTimeout(_ToolSettingsData data) async {
    final l10n = AppLocalizations.of(context)!;
    final seconds = await _TimeoutEditorSheet.show(
      context: context,
      title: l10n.settingsToolsToolPkgPreHookTimeout,
      description: '工具前置钩子链单次执行共享的截止时间，超时将跳过后续钩子。',
      unitLabel: '秒',
      initialValue: data.toolPkgPreHookTimeoutSeconds,
    );
    if (seconds == null) {
      return;
    }
    await widget.clients.preferencesApiPreferences
        .saveToolPkgPreHookTimeoutSeconds(seconds: seconds);
    if (mounted) {
      _reload();
    }
  }

  void _openEnvironmentDiagnostics(_ToolSettingsData data) {
    _EnvironmentDiagnosticsSheet.show(context: context, data: data);
  }

  List<_Capability> _capabilitiesFor(core_proxy.AiPermissionMode mode) {
    final canWrite = mode != core_proxy.AiPermissionMode.readOnly;
    final canCommand = mode == core_proxy.AiPermissionMode.full;
    final sandboxed = mode != core_proxy.AiPermissionMode.full;
    return <_Capability>[
      const _Capability(label: '读取文件', allowed: true, stateText: '允许'),
      _Capability(
        label: '写入文件',
        allowed: canWrite,
        stateText: canWrite ? '允许' : '禁用',
      ),
      _Capability(
        label: '执行命令',
        allowed: canCommand,
        warn: mode == core_proxy.AiPermissionMode.workspaceWrite,
        stateText: switch (mode) {
          core_proxy.AiPermissionMode.readOnly => '禁用',
          core_proxy.AiPermissionMode.workspaceWrite => '确认',
          core_proxy.AiPermissionMode.full => '允许',
        },
      ),
      _Capability(
        label: '沙盒隔离',
        allowed: sandboxed,
        stateText: sandboxed ? '开启' : '关闭',
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return FutureBuilder<_ToolSettingsData>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          Error.throwWithStackTrace(snapshot.error!, snapshot.stackTrace!);
        }
        final data = snapshot.data;
        if (data == null) {
          return const M3LoadingPane();
        }
        final modes = _PermissionMode.values;
        final capabilities = _capabilitiesFor(data.permissionMode);
        final isolationBrief =
            data.host.isolation == core_proxy.HostIsolation.none
            ? '未启用沙盒'
            : '应用沙盒';
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
          children: <Widget>[
            const _ToolsSectionHeader(label: '权限模式'),
            _ToolsCard(
              children: <Widget>[
                for (var i = 0; i < modes.length; i++)
                  _PermissionModeRow(
                    mode: modes[i],
                    selected: modes[i].permissionMode == data.permissionMode,
                    showTopDivider: i > 0,
                    onTap: () => _setPermissionMode(modes[i]),
                  ),
                _CapabilityMatrix(capabilities: capabilities),
              ],
            ),
            const SizedBox(height: 18),
            _ToolsSectionHeader(
              label: '系统授权',
              actionLabel: '重新检测',
              onAction: _reload,
            ),
            _ToolsCard(children: _authorizationRows(data)),
            const SizedBox(height: 18),
            const _ToolsSectionHeader(label: '工具运行'),
            _ToolsCard(
              children: <Widget>[
                _ToolActionRow(
                  icon: OperitIcons.schedule_rounded,
                  title: l10n.settingsToolsMcpStartupTimeout,
                  subtitle: '单次启动外部 MCP 服务的最大等待时间',
                  trailingText: '${data.mcpStartupTimeoutSeconds} 秒',
                  onTap: () => _editMcpStartupTimeout(data),
                ),
                _ToolActionRow(
                  icon: OperitIcons.schedule_rounded,
                  title: l10n.settingsToolsToolPkgPreHookTimeout,
                  subtitle: '工具前置钩子链共享截止时间',
                  trailingText: '${data.toolPkgPreHookTimeoutSeconds} 秒',
                  showTopDivider: true,
                  onTap: () => _editToolPkgPreHookTimeout(data),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const _ToolsSectionHeader(label: '环境诊断'),
            _ToolsCard(
              children: <Widget>[
                _ToolActionRow(
                  icon: OperitIcons.security_outlined,
                  title: '运行环境与权限链路',
                  subtitle:
                      '${data.host.displayName} · $isolationBrief · ${data.host.structuredCapabilities.length} 项宿主能力',
                  onTap: () => _openEnvironmentDiagnostics(data),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  List<Widget> _authorizationRows(_ToolSettingsData data) {
    final palette = OperitPalette.of(context);
    if (data.hostRequirements.isEmpty) {
      return <Widget>[
        _ToolRowShell(
          leading: Icon(
            OperitIcons.check_circle_outline_rounded,
            size: 18,
            color: palette.ok,
          ),
          title: '没有需要处理的授权项',
          subtitle: '存储与通知均已就绪',
          trailing: Text(
            '就绪',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: palette.ok,
            ),
          ),
        ),
      ];
    }
    return <Widget>[
      for (var i = 0; i < data.hostRequirements.length; i++)
        _buildAuthorizationRow(data.hostRequirements[i], showTopDivider: i > 0),
    ];
  }

  Widget _buildAuthorizationRow(
    _HostRequirement requirement, {
    required bool showTopDivider,
  }) {
    final palette = OperitPalette.of(context);
    final satisfied = requirement.status == 'Satisfied';
    return _ToolRowShell(
      showTopDivider: showTopDivider,
      onTap: satisfied || !requirement.canRequest
          ? null
          : () => _requestHostAuthorization(requirement),
      leading: Icon(
        satisfied
            ? OperitIcons.check_circle_outline_rounded
            : OperitIcons.error_outline_rounded,
        size: 18,
        color: satisfied ? palette.ok : const Color(0xFFB45309),
      ),
      title: requirement.title,
      subtitle: requirement.isRequired
          ? requirement.description
          : '${requirement.description}（可选）',
      trailing: satisfied
          ? Text(
              '已授予',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: palette.ok,
              ),
            )
          : _PillActionButton(
              label: _actionLabel(requirement),
              onTap: requirement.canRequest
                  ? () => _requestHostAuthorization(requirement)
                  : null,
            ),
    );
  }
}

class _ToolsSectionHeader extends StatelessWidget {
  const _ToolsSectionHeader({
    required this.label,
    this.actionLabel,
    this.onAction,
  });

  final String label;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 0, 6, 7),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: palette.ink3,
              ),
            ),
          ),
          if (actionLabel != null && onAction != null)
            GestureDetector(
              onTap: onAction,
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
                child: Text(
                  actionLabel!,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: palette.ink,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ToolsCard extends StatelessWidget {
  const _ToolsCard({required this.children, this.backgroundColor});

  final List<Widget> children;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return OperitGlassSurface(
      color: backgroundColor ?? palette.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: palette.line),
      layer: OperitGlassSurfaceLayer.card,
      clip: true,
      material: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

class _PermissionModeRow extends StatelessWidget {
  const _PermissionModeRow({
    required this.mode,
    required this.selected,
    required this.showTopDivider,
    required this.onTap,
  });

  final _PermissionMode mode;
  final bool selected;
  final bool showTopDivider;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return _ToolRowShell(
      showTopDivider: showTopDivider,
      onTap: selected ? null : onTap,
      leading: selected
          ? Icon(
              OperitIcons.check_circle_outline_rounded,
              size: 18,
              color: palette.ink,
            )
          : Container(
              width: 17,
              height: 17,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: palette.ink3.withValues(alpha: 0.45),
                  width: 1.5,
                ),
              ),
            ),
      title: mode.label,
      badgeText: selected ? '当前' : null,
      subtitle: mode.description,
    );
  }
}

class _CapabilityMatrix extends StatelessWidget {
  const _CapabilityMatrix({required this.capabilities});

  final List<_Capability> capabilities;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark
            ? palette.surfaceAlt.withValues(alpha: 0.45)
            : const Color(0xFFFAFAFA),
        border: Border(top: BorderSide(color: palette.lineSoft)),
      ),
      child: Column(
        children: <Widget>[
          for (var i = 0; i < capabilities.length; i += 2) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: palette.lineSoft),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 15,
                        vertical: 10,
                      ),
                      child: _CapabilityCell(item: capabilities[i]),
                    ),
                  ),
                  Container(width: 1, color: palette.lineSoft),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 15,
                        vertical: 10,
                      ),
                      child: i + 1 < capabilities.length
                          ? _CapabilityCell(item: capabilities[i + 1])
                          : const SizedBox.shrink(),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CapabilityCell extends StatelessWidget {
  const _CapabilityCell({required this.item});

  final _Capability item;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final warnColor = const Color(0xFFB45309);
    final iconColor = item.warn
        ? warnColor
        : (item.allowed ? palette.ok : palette.ink3);
    final icon = item.warn
        ? OperitIcons.error_outline_rounded
        : (item.allowed
              ? OperitIcons.check_circle_outline_rounded
              : OperitIcons.cancel_outlined);
    return Row(
      children: <Widget>[
        Icon(icon, size: 15, color: iconColor),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            item.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: palette.ink,
            ),
          ),
        ),
        Text(
          item.stateText,
          style: TextStyle(
            fontSize: 11.5,
            color: item.warn ? warnColor : palette.ink3,
          ),
        ),
      ],
    );
  }
}

class _ToolActionRow extends StatelessWidget {
  const _ToolActionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailingText,
    this.showTopDivider = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final String? trailingText;
  final bool showTopDivider;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return _ToolRowShell(
      showTopDivider: showTopDivider,
      onTap: onTap,
      leading: Icon(icon, size: 18, color: palette.ink3),
      title: title,
      subtitle: subtitle,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (trailingText != null) ...[
            Text(
              trailingText!,
              style: TextStyle(fontSize: 12.5, color: palette.ink3),
            ),
            const SizedBox(width: 4),
          ],
          Icon(
            OperitIcons.chevron_right_rounded,
            size: 16,
            color: palette.ink3,
          ),
        ],
      ),
    );
  }
}

class _ToolRowShell extends StatelessWidget {
  const _ToolRowShell({
    required this.leading,
    required this.title,
    this.badgeText,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.showTopDivider = false,
  });

  final Widget leading;
  final String title;
  final String? badgeText;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool showTopDivider;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Container(
      decoration: showTopDivider
          ? BoxDecoration(
              border: Border(top: BorderSide(color: palette.lineSoft)),
            )
          : null,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
            child: Row(
              children: <Widget>[
                leading,
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: palette.ink,
                              ),
                            ),
                          ),
                          if (badgeText != null) ...[
                            const SizedBox(width: 7),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: palette.surfaceAlt,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                badgeText!,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: palette.ink2,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (subtitle != null && subtitle!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.4,
                            color: palette.ink3,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: 10),
                  trailing!,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PillActionButton extends StatelessWidget {
  const _PillActionButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final enabled = onTap != null;
    return Material(
      color: enabled ? palette.ink : palette.surfaceAlt,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: enabled ? palette.surface : palette.ink3,
            ),
          ),
        ),
      ),
    );
  }
}

class _TimeoutEditorSheet extends StatefulWidget {
  const _TimeoutEditorSheet({
    required this.title,
    required this.description,
    required this.unitLabel,
    required this.initialValue,
  });

  final String title;
  final String description;
  final String unitLabel;
  final int initialValue;

  static Future<int?> show({
    required BuildContext context,
    required String title,
    required String description,
    required String unitLabel,
    required int initialValue,
  }) {
    return showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _TimeoutEditorSheet(
        title: title,
        description: description,
        unitLabel: unitLabel,
        initialValue: initialValue,
      ),
    );
  }

  @override
  State<_TimeoutEditorSheet> createState() => _TimeoutEditorSheetState();
}

class _TimeoutEditorSheetState extends State<_TimeoutEditorSheet> {
  static const List<int> _presets = <int>[10, 30, 60, 120];
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialValue.toString(),
  );
  int? _currentValue;

  @override
  void initState() {
    super.initState();
    _currentValue = widget.initialValue;
    _controller.addListener(() {
      setState(() {
        _currentValue = int.tryParse(_controller.text.trim());
      });
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _selectPreset(int seconds) {
    _controller.text = seconds.toString();
    _controller.selection = TextSelection.collapsed(
      offset: _controller.text.length,
    );
  }

  void _submit() {
    final parsed = int.tryParse(_controller.text.trim());
    if (parsed == null || parsed <= 0) {
      return;
    }
    Navigator.of(context).pop(parsed);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final palette = OperitPalette.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final valid = _currentValue != null && _currentValue! > 0;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const SizedBox(height: 10),
              Center(
                child: Container(
                  width: 34,
                  height: 4,
                  decoration: BoxDecoration(
                    color: palette.line,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 8, 4),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        widget.title,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: palette.ink,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(
                        OperitIcons.close_rounded,
                        size: 20,
                        color: palette.ink3,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                child: Text(
                  widget.description,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: palette.ink3,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final preset in _presets)
                      _PresetChip(
                        label: '$preset ${widget.unitLabel}',
                        selected: _currentValue == preset,
                        onTap: () => _selectPreset(preset),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: TextField(
                  controller: _controller,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: palette.ink,
                  ),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: palette.surfaceAlt.withValues(alpha: 0.45),
                    suffixText: widget.unitLabel,
                    suffixStyle: TextStyle(fontSize: 13, color: palette.ink3),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: palette.line),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: palette.line),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: palette.ink, width: 1.2),
                    ),
                  ),
                  onSubmitted: (_) => _submit(),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: SizedBox(
                        height: 44,
                        child: TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          style: TextButton.styleFrom(
                            backgroundColor: palette.surfaceAlt,
                            foregroundColor: palette.ink,
                            shape: const StadiumBorder(),
                          ),
                          child: Text(
                            l10n.cancel,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 44,
                        child: TextButton(
                          onPressed: valid ? _submit : null,
                          style: TextButton.styleFrom(
                            backgroundColor: valid
                                ? palette.ink
                                : palette.surfaceAlt,
                            foregroundColor: valid
                                ? palette.surface
                                : palette.ink3,
                            shape: const StadiumBorder(),
                          ),
                          child: Text(
                            l10n.save,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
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

class _PresetChip extends StatelessWidget {
  const _PresetChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Material(
      color: selected ? palette.ink : palette.surfaceAlt,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: selected ? palette.surface : palette.ink2,
            ),
          ),
        ),
      ),
    );
  }
}

class _EnvironmentDiagnosticsSheet extends StatelessWidget {
  const _EnvironmentDiagnosticsSheet({required this.data});

  final _ToolSettingsData data;

  static Future<void> show({
    required BuildContext context,
    required _ToolSettingsData data,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _EnvironmentDiagnosticsSheet(data: data),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final mode = _modeFor(data.permissionMode);
    final host = data.host;
    final subCardColor = Theme.of(context).brightness == Brightness.dark
        ? palette.surfaceAlt.withValues(alpha: 0.45)
        : const Color(0xFFFAFAFA);
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.82,
      ),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const SizedBox(height: 10),
            Center(
              child: Container(
                width: 34,
                height: 4,
                decoration: BoxDecoration(
                  color: palette.line,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 8, 6),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '运行环境与权限链路',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: palette.ink,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(
                      OperitIcons.close_rounded,
                      size: 20,
                      color: palette.ink3,
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(18, 2, 18, 22),
                children: <Widget>[
                  const _ToolsSectionHeader(label: '4 步权限链路'),
                  _ToolsCard(
                    backgroundColor: subCardColor,
                    children: <Widget>[
                      _ChainStepRow(
                        index: '1',
                        title: '应用运行隔离',
                        subtitle: _hostIsolationDescription(host),
                      ),
                      _ChainStepRow(
                        index: '2',
                        title: '系统授权',
                        subtitle: '${host.displayName} / ${host.platform}',
                        showTopDivider: true,
                      ),
                      _ChainStepRow(
                        index: '3',
                        title: 'AI 能力限制',
                        subtitle: '${mode.label}：${mode.description}',
                        showTopDivider: true,
                      ),
                      const _ChainStepRow(
                        index: '4',
                        title: '工具调用确认',
                        subtitle: '按 AI 直接调用的工具执行审批',
                        showTopDivider: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const _ToolsSectionHeader(label: '宿主环境明细'),
                  _ToolsCard(
                    backgroundColor: subCardColor,
                    children: <Widget>[
                      _DiagnosticKvRow(
                        label: '宿主平台',
                        value: '${host.displayName} · ${host.platform}',
                      ),
                      _DiagnosticKvRow(
                        label: '文件能力',
                        value: host.fileSystemHost ? '工作区读写' : '未注册',
                        emphasized: host.fileSystemHost,
                        showTopDivider: true,
                      ),
                      _DiagnosticKvRow(
                        label: '终端能力',
                        value: host.terminalHost ? '已注册 · sh' : '未注册',
                        emphasized: host.terminalHost,
                        showTopDivider: true,
                      ),
                      _DiagnosticKvRow(
                        label: '结构化能力',
                        value: '${host.structuredCapabilities.length} 项',
                        showTopDivider: true,
                      ),
                    ],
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

class _ChainStepRow extends StatelessWidget {
  const _ChainStepRow({
    required this.index,
    required this.title,
    required this.subtitle,
    this.showTopDivider = false,
  });

  final String index;
  final String title;
  final String subtitle;
  final bool showTopDivider;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Container(
      decoration: showTopDivider
          ? BoxDecoration(
              border: Border(top: BorderSide(color: palette.lineSoft)),
            )
          : null,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 20,
            height: 20,
            margin: const EdgeInsets.only(top: 1),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: palette.line),
            ),
            alignment: Alignment.center,
            child: Text(
              index,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: palette.ink2,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: palette.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: palette.ink3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DiagnosticKvRow extends StatelessWidget {
  const _DiagnosticKvRow({
    required this.label,
    required this.value,
    this.emphasized = false,
    this.showTopDivider = false,
  });

  final String label;
  final String value;
  final bool emphasized;
  final bool showTopDivider;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Container(
      decoration: showTopDivider
          ? BoxDecoration(
              border: Border(top: BorderSide(color: palette.lineSoft)),
            )
          : null,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: palette.ink,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: emphasized ? FontWeight.w500 : FontWeight.w400,
              color: emphasized ? palette.ok : palette.ink3,
            ),
          ),
        ],
      ),
    );
  }
}

class _ToolSettingsData {
  const _ToolSettingsData({
    required this.permissionMode,
    required this.host,
    required this.hostRequirements,
    required this.mcpStartupTimeoutSeconds,
    required this.toolPkgPreHookTimeoutSeconds,
  });

  final core_proxy.AiPermissionMode permissionMode;
  final core_proxy.RuntimeHostDescriptor host;
  final List<_HostRequirement> hostRequirements;
  final int mcpStartupTimeoutSeconds;
  final int toolPkgPreHookTimeoutSeconds;
}

class _Capability {
  const _Capability({
    required this.label,
    required this.allowed,
    required this.stateText,
    this.warn = false,
  });

  final String label;
  final bool allowed;
  final String stateText;
  final bool warn;
}

enum _PermissionMode {
  readOnly(core_proxy.AiPermissionMode.readOnly),
  workspaceWrite(core_proxy.AiPermissionMode.workspaceWrite),
  full(core_proxy.AiPermissionMode.full);

  const _PermissionMode(this.permissionMode);

  final core_proxy.AiPermissionMode permissionMode;

  String get label {
    return switch (this) {
      _PermissionMode.readOnly => '只读',
      _PermissionMode.workspaceWrite => '读写',
      _PermissionMode.full => '完整权限',
    };
  }

  String get description {
    return switch (this) {
      _PermissionMode.readOnly => '仅允许读取工作区文件，禁止写入与命令执行',
      _PermissionMode.workspaceWrite => '允许读写工作区并保持沙盒，执行命令需确认',
      _PermissionMode.full => '关闭应用内沙盒限制，高危操作仍需审批',
    };
  }
}

class _HostRequirement {
  const _HostRequirement({
    required this.id,
    required this.title,
    required this.description,
    required this.isRequired,
    required this.status,
    required this.action,
  });

  factory _HostRequirement.fromHostRequirement(
    core_proxy.HostOnboardingRequirement requirement,
  ) {
    return _HostRequirement(
      id: requirement.id,
      title: requirement.title,
      description: requirement.description,
      isRequired: requirement.isRequired,
      status: requirement.status.value,
      action: requirement.action.value,
    );
  }

  final String id;
  final String title;
  final String description;
  final bool isRequired;
  final String status;
  final String action;

  bool get canRequest =>
      status != 'Satisfied' &&
      status != 'Unavailable' &&
      (action == 'RuntimePermission' ||
          action == 'OpenSystemSettings' ||
          action == 'HostManaged');

  _HostRequirement withStatus(String status) {
    return _HostRequirement(
      id: id,
      title: title,
      description: description,
      isRequired: isRequired,
      status: status,
      action: action,
    );
  }
}

String _hostIsolationDescription(core_proxy.RuntimeHostDescriptor host) {
  if (host.platform == core_proxy.HostPlatform.macos) {
    return switch (host.isolation) {
      core_proxy.HostIsolation.osAppSandbox => 'sandbox（已启用 macOS App Sandbox）',
      core_proxy.HostIsolation.none => 'unsandbox（未启用 macOS App Sandbox）',
      _ => host.isolation.value,
    };
  }
  return host.isolation.value;
}

class _HostAuthorizationBridge {
  static const MethodChannel _channel = MethodChannel('operit/runtime');

  static Future<List<_HostRequirement>> requirements(
    core_proxy.RuntimeHostDescriptor host,
  ) async {
    if (host.onboardingRequirements.isEmpty) {
      return const <_HostRequirement>[];
    }
    final statusById = await _requirementStatus(host.id);
    return host.onboardingRequirements
        .map((item) {
          final requirement = _HostRequirement.fromHostRequirement(item);
          final status = statusById[requirement.id] as String;
          return requirement.withStatus(status);
        })
        .toList(growable: false);
  }

  static Future<void> request(String hostId, String requirementId) {
    return _channel.invokeMethod<void>(
      'hostOnboardingRequestPermission',
      <String, Object?>{'hostId': hostId, 'requirementId': requirementId},
    );
  }

  static Future<Map<String, String>> _requirementStatus(String hostId) async {
    final result = await _channel.invokeMapMethod<Object?, Object?>(
      'hostOnboardingPermissionSnapshot',
      <String, Object?>{'hostId': hostId},
    );
    if (result == null) {
      throw StateError('host onboarding permission snapshot is empty');
    }
    return result.map((key, value) {
      final item = Map<Object?, Object?>.from(value as Map);
      return MapEntry(key as String, item['status'] as String);
    });
  }
}

String _actionLabel(_HostRequirement requirement) {
  if (requirement.status == 'Satisfied') {
    return '已授予';
  }
  return switch (requirement.action) {
    'RuntimePermission' => '去授权',
    'OpenSystemSettings' => '去设置',
    'HostManaged' => '去授权',
    'None' => '待系统处理',
    _ => '处理',
  };
}

class _ModeSummary {
  const _ModeSummary({required this.label, required this.description});

  final String label;
  final String description;
}

_ModeSummary _modeFor(core_proxy.AiPermissionMode mode) {
  return switch (mode) {
    core_proxy.AiPermissionMode.readOnly => const _ModeSummary(
      label: '只读',
      description: '仅允许读取工作区，不能启动写入工具',
    ),
    core_proxy.AiPermissionMode.workspaceWrite => const _ModeSummary(
      label: '读写',
      description: '可读写工作区，应用内沙盒保持开启',
    ),
    core_proxy.AiPermissionMode.full => const _ModeSummary(
      label: '完整权限',
      description: '可读写当前工作区，并关闭应用内沙盒',
    ),
  };
}
