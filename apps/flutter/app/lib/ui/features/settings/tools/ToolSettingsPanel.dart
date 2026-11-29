// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/bridge/ProxyCoreRuntimeBridge.dart';
import '../../../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../../../core/proxy/generated/CoreProxyModels.g.dart' as core_proxy;
import '../../../../l10n/generated/app_localizations.dart';
import '../../../common/components/M3LoadingIndicator.dart';
import 'package:operit_ui/operit_ui.dart'
    show
        OperitChainStep,
        OperitInfoRow,
        OperitOptionRow,
        OperitPalette,
        OperitRadii,
        OperitSectionCard,
        OperitSpacing,
        OperitStatusChip,
        OperitTone;

import 'package:operit2/ui/common/icons/operit_icons.dart';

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
    _reload();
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
    final seconds = await _NumberInputDialog.show(
      context: context,
      title: l10n.settingsToolsMcpStartupTimeout,
      label: l10n.settingsToolsMcpStartupTimeoutSeconds,
      initialValue: data.mcpStartupTimeoutSeconds,
    );
    if (seconds == null) {
      return;
    }
    await widget.clients.preferencesApiPreferences.saveMcpStartupTimeoutSeconds(
      seconds: seconds,
    );
    _reload();
  }

  /// Edits the total deadline shared by one ToolPkg pre-hook chain.
  Future<void> _editToolPkgPreHookTimeout(_ToolSettingsData data) async {
    final l10n = AppLocalizations.of(context)!;
    final seconds = await _NumberInputDialog.show(
      context: context,
      title: l10n.settingsToolsToolPkgPreHookTimeout,
      label: l10n.settingsToolsToolPkgPreHookTimeoutSeconds,
      initialValue: data.toolPkgPreHookTimeoutSeconds,
    );
    if (seconds == null) {
      return;
    }
    await widget.clients.preferencesApiPreferences
        .saveToolPkgPreHookTimeoutSeconds(seconds: seconds);
    _reload();
  }

  /// Explains what the selected mode actually permits, in one sentence.
  String _permissionHint(core_proxy.AiPermissionMode mode) {
    return switch (mode) {
      core_proxy.AiPermissionMode.readOnly => '只读：可读取文件与目录，写入和命令一律拒绝。',
      core_proxy.AiPermissionMode.workspaceWrite =>
        '读写：工作区内可写，工作区外与命令执行仍需逐次确认。',
      core_proxy.AiPermissionMode.full => '完整：跳过大部分确认，仅危险操作仍需你点头。',
    };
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
        final mode = _modeFor(data.permissionMode);
        final granted = data.hostRequirements
            .where((requirement) => requirement.status == 'Satisfied')
            .length;
        final total = data.hostRequirements.length;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: <Widget>[
            _PermissionHero(
              mode: mode,
              index: _PermissionMode.values.indexWhere(
                (item) => item.permissionMode == data.permissionMode,
              ),
              modeCount: _PermissionMode.values.length,
              risk: _riskOf(data.permissionMode),
            ),
            const SizedBox(height: OperitSpacing.sm + 2),
            OperitSectionCard(
              title: l10n.settingsToolsPermissionMode,
              icon: OperitIcons.admin_panel_settings_outlined,
              meta: '决定 AI 在当前工作区能做什么',
              children: <Widget>[
                _PermissionModeSelector(
                  selectedMode: data.permissionMode,
                  onSelected: _setPermissionMode,
                ),
                const SizedBox(height: 2),
                Text(
                  _permissionHint(data.permissionMode),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    height: 1.5,
                    fontSize: 11,
                    color: OperitPalette.of(context).ink3,
                  ),
                ),
              ],
            ),
            const SizedBox(height: OperitSpacing.sm + 2),
            OperitSectionCard(
              title: '系统授权',
              icon: OperitIcons.key_outlined,
              tone: OperitTone.ok,
              meta: total == 0 ? '当前设备没有需要处理的授权项' : '已授予 $granted / $total',
              trailing: total == 0
                  ? null
                  : OperitStatusChip(
                      label: granted == total ? '全部就绪' : '待处理 ${total - granted}',
                      tone: granted == total
                          ? OperitTone.ok
                          : OperitTone.warn,
                      dot: true,
                    ),
              children: <Widget>[
                _HostAuthorizationList(
                  requirements: data.hostRequirements,
                  onRequest: _requestHostAuthorization,
                ),
              ],
            ),
            const SizedBox(height: OperitSpacing.sm + 2),
            OperitSectionCard(
              title: '高级设置',
              icon: OperitIcons.tune_outlined,
              tone: OperitTone.neutral,
              meta: '权限链路、超时与运行环境',
              expandable: true,
              initiallyExpanded: false,
              contentPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              children: <Widget>[
                _PermissionChain(data: data),
                const SizedBox(height: 10),
                _TimeoutRow(
                  title: l10n.settingsToolsMcpStartupTimeout,
                  subtitle: l10n.settingsToolsMcpDescription(
                    data.mcpStartupTimeoutSeconds,
                  ),
                  onEdit: () => _editMcpStartupTimeout(data),
                ),
                _TimeoutRow(
                  title: l10n.settingsToolsToolPkgPreHookTimeout,
                  subtitle: l10n.settingsToolsToolPkgPreHookDescription(
                    data.toolPkgPreHookTimeoutSeconds,
                  ),
                  onEdit: () => _editToolPkgPreHookTimeout(data),
                ),
                const SizedBox(height: 6),
                _AdvancedHostSummary(host: data.host),
              ],
            ),
          ],
        );
      },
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

  IconData get icon {
    return switch (this) {
      _PermissionMode.readOnly => OperitIcons.visibility_outlined,
      _PermissionMode.workspaceWrite => OperitIcons.folder_outlined,
      _PermissionMode.full => OperitIcons.bolt_outlined,
    };
  }
}

/// Maps the stored tier onto the tone used by chips and icon blocks.
OperitTone _riskOf(core_proxy.AiPermissionMode mode) {
  return switch (mode) {
    core_proxy.AiPermissionMode.readOnly => OperitTone.ok,
    core_proxy.AiPermissionMode.workspaceWrite => OperitTone.accent,
    core_proxy.AiPermissionMode.full => OperitTone.warn,
  };
}

String _riskLabel(OperitTone tone) {
  return switch (tone) {
    OperitTone.ok => '最安全',
    OperitTone.warn => '影响范围大',
    OperitTone.bad => '高风险',
    OperitTone.accent => '推荐',
    OperitTone.neutral => '常规',
  };
}

/// Picks the AI permission tier as three full-width option rows.
class _PermissionModeSelector extends StatelessWidget {
  const _PermissionModeSelector({
    required this.selectedMode,
    required this.onSelected,
  });

  final core_proxy.AiPermissionMode selectedMode;
  final ValueChanged<_PermissionMode> onSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final mode in _PermissionMode.values)
          OperitOptionRow(
            title: mode.label,
            description: _modeFor(mode.permissionMode).description,
            icon: mode.icon,
            selected: selectedMode == mode.permissionMode,
            onTap: () => onSelected(mode),
          ),
      ],
    );
  }
}

/// Header card: the current tier, its promise and how risky it is.
class _PermissionHero extends StatelessWidget {
  const _PermissionHero({
    required this.mode,
    required this.index,
    required this.modeCount,
    required this.risk,
  });

  final _ModeSummary mode;
  final int index;
  final int modeCount;
  final OperitTone risk;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: OperitRadii.shellBorder,
        border: Border.all(color: palette.lineSoft, width: 1),
        boxShadow: palette.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: palette.toneSurface(risk),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  OperitIcons.security_outlined,
                  size: 18,
                  color: palette.tone(risk),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      mode.label,
                      style: textTheme.titleMedium?.copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: palette.ink,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '第 ${index + 1} / $modeCount 档 · 随时可调整',
                      style: TextStyle(
                        fontSize: 10.5,
                        height: 1.3,
                        color: palette.ink3,
                      ),
                    ),
                  ],
                ),
              ),
              OperitStatusChip(
                label: _riskLabel(risk),
                tone: risk,
                icon: risk == OperitTone.bad
                    ? OperitIcons.error_rounded
                    : risk == OperitTone.warn
                    ? OperitIcons.warning_amber_rounded
                    : OperitIcons.check_circle_rounded,
              ),
            ],
          ),
          const SizedBox(height: 11),
          Text(
            mode.description,
            style: TextStyle(
              fontSize: 12,
              height: 1.55,
              color: palette.ink2,
            ),
          ),
        ],
      ),
    );
  }
}

/// One editable timeout row inside the advanced card.
class _TimeoutRow extends StatelessWidget {
  const _TimeoutRow({
    required this.title,
    required this.subtitle,
    required this.onEdit,
  });

  final String title;
  final String subtitle;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: <Widget>[
          Icon(OperitIcons.timer_outlined, size: 16, color: palette.ink2),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  title,
                  style: textTheme.bodyMedium?.copyWith(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: palette.ink,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 10.5,
                    height: 1.4,
                    color: palette.ink3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: onEdit,
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 32),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              visualDensity: VisualDensity.compact,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              foregroundColor: palette.accent,
            ),
            child: const Text('修改', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

class _HostAuthorizationList extends StatelessWidget {
  const _HostAuthorizationList({
    required this.requirements,
    required this.onRequest,
  });

  final List<_HostRequirement> requirements;
  final ValueChanged<_HostRequirement> onRequest;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    if (requirements.isEmpty) {
      return Row(
        children: <Widget>[
          Icon(
            OperitIcons.check_circle_rounded,
            size: 16,
            color: palette.ok,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '当前设备没有需要用户处理的授权项。',
              style: TextStyle(fontSize: 12, height: 1.4, color: palette.ink2),
            ),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final requirement in requirements)
          _HostAuthorizationTile(
            requirement: requirement,
            onRequest: () => onRequest(requirement),
          ),
      ],
    );
  }
}

class _HostAuthorizationTile extends StatelessWidget {
  const _HostAuthorizationTile({
    required this.requirement,
    required this.onRequest,
  });

  final _HostRequirement requirement;
  final VoidCallback onRequest;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    final tone = _statusTone(requirement.status);
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      decoration: BoxDecoration(
        color: palette.surfaceAlt.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(OperitRadii.control),
        border: Border.all(color: palette.lineSoft, width: 1),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: palette.toneSurface(tone),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              _statusIcon(requirement.status),
              size: 15,
              color: palette.tone(tone),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        requirement.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodyMedium?.copyWith(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: palette.ink,
                          height: 1.3,
                        ),
                      ),
                    ),
                    if (!requirement.isRequired) ...<Widget>[
                      const SizedBox(width: 6),
                      OperitStatusChip(label: '可选', tone: OperitTone.neutral),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  requirement.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    height: 1.4,
                    color: palette.ink3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            height: 30,
            child: requirement.status == 'Satisfied'
                ? OperitStatusChip(
                    label: _statusLabel(requirement.status),
                    tone: OperitTone.ok,
                    icon: OperitIcons.check_rounded,
                  )
                : FilledButton.tonal(
                    onPressed: requirement.canRequest ? onRequest : null,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 30),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      visualDensity: VisualDensity.compact,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      textStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    child: Text(_actionLabel(requirement)),
                  ),
          ),
        ],
      ),
    );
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

  /// Creates a display requirement from the generated runtime host descriptor.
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

/// Uses the Host's actual process signature, independently of AI approval mode.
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

class _PermissionChain extends StatelessWidget {
  const _PermissionChain({required this.data});

  final _ToolSettingsData data;

  @override
  Widget build(BuildContext context) {
    final mode = _modeFor(data.permissionMode);
    final palette = OperitPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            '权限链路 · 自上而下逐层收紧',
            style: TextStyle(
              fontSize: 10.5,
              height: 1.3,
              color: palette.ink3,
            ),
          ),
        ),
        OperitChainStep(
          index: '0',
          title: '应用运行隔离',
          value: _hostIsolationDescription(data.host),
          tone: OperitTone.ok,
        ),
        OperitChainStep(
          index: '1',
          title: '系统授权',
          value: '${data.host.displayName} / ${data.host.platform}',
        ),
        OperitChainStep(
          index: '2',
          title: 'AI 能力限制',
          value: '${mode.label}：${mode.description}',
          tone: _riskOf(data.permissionMode),
        ),
        const OperitChainStep(
          index: '3',
          title: '工具调用确认',
          value: '按 AI 直接调用的工具执行审批。',
          tone: OperitTone.neutral,
          isLast: true,
        ),
      ],
    );
  }
}

class _AdvancedHostSummary extends StatelessWidget {
  const _AdvancedHostSummary({required this.host});

  final core_proxy.RuntimeHostDescriptor host;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(
            '运行环境',
            style: TextStyle(
              fontSize: 10.5,
              height: 1.3,
              color: palette.ink3,
            ),
          ),
        ),
        OperitInfoRow(label: '当前运行环境', value: host.displayName),
        OperitInfoRow(label: '平台', value: '${host.platform}'),
        OperitInfoRow(label: '外层隔离', value: _hostIsolationDescription(host)),
        OperitInfoRow(label: '文件能力', value: host.fileSystemHost ? '已注册' : '未注册'),
        OperitInfoRow(label: '终端能力', value: host.terminalHost ? '已注册' : '未注册'),
        OperitInfoRow(
          label: '授权项',
          value: '${host.onboardingRequirements.length} 项',
        ),
        OperitInfoRow(
          label: '结构化能力',
          value: '${host.structuredCapabilities.length} 项',
        ),
      ],
    );
  }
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

String _statusLabel(String status) {
  return switch (status) {
    'Satisfied' => '已授予',
    'Missing' => '未授予',
    'Unavailable' => '需要由系统处理',
    _ => status,
  };
}

IconData _statusIcon(String status) {
  return switch (status) {
    'Satisfied' => OperitIcons.verified_user_outlined,
    'Missing' => OperitIcons.error_outline_rounded,
    'Unavailable' => OperitIcons.info_outline_rounded,
    _ => OperitIcons.help_outline_rounded,
  };
}

OperitTone _statusTone(String status) {
  return switch (status) {
    'Satisfied' => OperitTone.ok,
    'Missing' => OperitTone.bad,
    'Unavailable' => OperitTone.warn,
    _ => OperitTone.neutral,
  };
}

String _actionLabel(_HostRequirement requirement) {
  if (requirement.status == 'Satisfied') {
    return '已授予';
  }
  return switch (requirement.action) {
    'RuntimePermission' => '授予',
    'OpenSystemSettings' => '打开设置',
    'HostManaged' => '授予',
    'None' => '不可操作',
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
      description: 'AI 可以读取当前工作区，不能启动写入工具。',
    ),
    core_proxy.AiPermissionMode.workspaceWrite => const _ModeSummary(
      label: '读写',
      description: 'AI 可以读写当前工作区，应用内沙盒保持开启。',
    ),
    core_proxy.AiPermissionMode.full => const _ModeSummary(
      label: '完整权限',
      description: 'AI 可以读写当前工作区，并关闭应用内沙盒。',
    ),
  };
}

class _NumberInputDialog extends StatefulWidget {
  const _NumberInputDialog({
    required this.title,
    required this.label,
    required this.initialValue,
  });

  final String title;
  final String label;
  final int initialValue;

  static Future<int?> show({
    required BuildContext context,
    required String title,
    required String label,
    required int initialValue,
  }) {
    return showDialog<int>(
      context: context,
      builder: (context) => _NumberInputDialog(
        title: title,
        label: label,
        initialValue: initialValue,
      ),
    );
  }

  @override
  State<_NumberInputDialog> createState() => _NumberInputDialogState();
}

class _NumberInputDialogState extends State<_NumberInputDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialValue.toString(),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(widget.title),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.digitsOnly,
          ],
          decoration: InputDecoration(labelText: widget.label),
          validator: (value) {
            final text = value?.trim() ?? '';
            if (text.isEmpty) {
              return widget.label;
            }
            return null;
          },
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) {
              return;
            }
            Navigator.of(context).pop(int.parse(_controller.text.trim()));
          },
          child: Text(l10n.save),
        ),
      ],
    );
  }
}

