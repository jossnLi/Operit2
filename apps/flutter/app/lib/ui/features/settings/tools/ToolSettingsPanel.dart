// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/bridge/ProxyCoreRuntimeBridge.dart';
import '../../../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../../../core/proxy/generated/CoreProxyModels.g.dart' as core_proxy;
import '../../../../l10n/generated/app_localizations.dart';
import '../../../common/components/M3LoadingIndicator.dart';
import '../../../common/components/OperitDialog.dart';
import '../../../components/forms/OperitFieldRow.dart';
import '../../../theme/OperitInputDecoration.dart';
import '../components/SettingsGroup.dart';
import 'package:operit_ui/operit_ui.dart' show OperitPalette, OperitSegmented;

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

  /// The capability list mirrors the tier, so the switch has a visible result.
  List<_Capability> _capabilitiesFor(core_proxy.AiPermissionMode mode) {
    final canWrite = mode != core_proxy.AiPermissionMode.readOnly;
    final canCommand = mode == core_proxy.AiPermissionMode.full;
    final sandboxed = mode != core_proxy.AiPermissionMode.full;
    return <_Capability>[
      const _Capability(label: '读取工作区文件', allowed: true),
      _Capability(
        label: '写入工作区文件',
        allowed: canWrite,
        note: canWrite ? null : '切换到读写后可用',
      ),
      _Capability(
        label: '执行系统命令',
        allowed: canCommand,
        note: switch (mode) {
          core_proxy.AiPermissionMode.readOnly => '当前不可用',
          core_proxy.AiPermissionMode.workspaceWrite => '每次需确认',
          core_proxy.AiPermissionMode.full => '危险操作仍确认',
        },
      ),
      _Capability(
        label: '应用沙盒隔离',
        allowed: sandboxed,
        note: sandboxed ? null : '已关闭',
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
        final currentIndex = modes.indexWhere(
          (item) => item.permissionMode == data.permissionMode,
        );
        final capabilities = _capabilitiesFor(data.permissionMode);
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: <Widget>[
            OperitSegmented(
              labels: <String>[for (final item in modes) item.label],
              selectedIndex: currentIndex < 0 ? 0 : currentIndex,
              onSelected: (index) => _setPermissionMode(modes[index]),
            ),
            const SettingsGroupHeader(label: '能力'),
            SettingsGroup(
              children: <Widget>[
                for (final capability in capabilities)
                  SettingsGroupRow(
                    leading: SettingsGroupDot(on: capability.allowed),
                    title: capability.label,
                    subtitle: capability.note,
                    trailing: SettingsGroupValue(
                      capability.allowed ? '允许' : '未授予',
                      emphasized: capability.allowed,
                    ),
                  ),
              ],
            ),
            SettingsGroupHeader(
              label: '系统授权',
              actionLabel: '重新检测',
              onAction: _reload,
            ),
            SettingsGroup(children: _authorizationRows(data)),
            const SettingsGroupHeader(label: '工具运行'),
            SettingsGroup(
              children: <Widget>[
                _TimeoutRow(
                  title: l10n.settingsToolsMcpStartupTimeout,
                  seconds: data.mcpStartupTimeoutSeconds,
                  onEdit: () => _editMcpStartupTimeout(data),
                ),
                _TimeoutRow(
                  title: l10n.settingsToolsToolPkgPreHookTimeout,
                  seconds: data.toolPkgPreHookTimeoutSeconds,
                  onEdit: () => _editToolPkgPreHookTimeout(data),
                ),
              ],
            ),
            const SettingsGroupHeader(label: '权限链路'),
            SettingsGroup(children: _chainRows(data)),
            const SettingsGroupHeader(label: '运行环境'),
            SettingsGroup(children: _hostRows(data.host)),
          ],
        );
      },
    );
  }

  /// One row per host requirement; only the unsolved ones are tappable.
  List<Widget> _authorizationRows(_ToolSettingsData data) {
    if (data.hostRequirements.isEmpty) {
      return const <Widget>[
        SettingsGroupRow(
          title: '没有需要处理的授权项',
          subtitle: '存储与通知都可用',
          trailing: SettingsGroupValue('就绪', emphasized: true),
        ),
      ];
    }
    return <Widget>[
      for (final requirement in data.hostRequirements)
        SettingsGroupRow(
          title: requirement.title,
          subtitle: requirement.isRequired
              ? requirement.description
              : '${requirement.description}（可选）',
          onTap: requirement.status == 'Satisfied' || !requirement.canRequest
              ? null
              : () => _requestHostAuthorization(requirement),
          trailing: requirement.status == 'Satisfied'
              ? const SettingsGroupValue('已授予')
              : SettingsGroupAction(
                  _actionLabel(requirement),
                  onTap: requirement.canRequest
                      ? () => _requestHostAuthorization(requirement)
                      : null,
                ),
        ),
    ];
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
  const _Capability({required this.label, required this.allowed, this.note});

  final String label;
  final bool allowed;
  final String? note;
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
}

/// One editable timeout row; the value itself is the only affordance.
class _TimeoutRow extends StatelessWidget {
  const _TimeoutRow({
    required this.title,
    required this.seconds,
    required this.onEdit,
  });

  final String title;
  final int seconds;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return SettingsGroupRow(
      title: title,
      onTap: onEdit,
      trailing: SettingsGroupValue('$seconds 秒'),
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

/// The permission chain as numbered rows: isolation, grant, tier, confirmation.
List<Widget> _chainRows(_ToolSettingsData data) {
  final mode = _modeFor(data.permissionMode);
  return <Widget>[
    SettingsGroupRow(
      leading: const _ChainIndex('1'),
      title: '应用运行隔离',
      subtitle: _hostIsolationDescription(data.host),
    ),
    SettingsGroupRow(
      leading: const _ChainIndex('2'),
      title: '系统授权',
      subtitle: '${data.host.displayName} / ${data.host.platform}',
    ),
    SettingsGroupRow(
      leading: const _ChainIndex('3'),
      title: 'AI 能力限制',
      subtitle: '${mode.label}：${mode.description}',
    ),
    const SettingsGroupRow(
      leading: _ChainIndex('4'),
      title: '工具调用确认',
      subtitle: '按 AI 直接调用的工具执行审批。',
    ),
  ];
}

/// The 11pt grey ordinal used at the leading edge of a chain row.
class _ChainIndex extends StatelessWidget {
  const _ChainIndex(this.index);

  final String index;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return SizedBox(
      width: 14,
      child: Text(
        index,
        style: TextStyle(
          fontSize: 11,
          height: 1.2,
          color: palette.ink3,
          fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

/// Host runtime facts as grouped label/value rows.
List<Widget> _hostRows(core_proxy.RuntimeHostDescriptor host) {
  return <Widget>[
    SettingsGroupRow(
      title: '宿主',
      trailing: SettingsGroupValue('${host.displayName} · ${host.platform}'),
    ),
    SettingsGroupRow(
      title: '外层隔离',
      trailing: SettingsGroupValue(_hostIsolationDescription(host)),
    ),
    SettingsGroupRow(
      title: '文件能力',
      trailing: SettingsGroupValue(host.fileSystemHost ? '工作区读写' : '未注册'),
    ),
    SettingsGroupRow(
      title: '终端能力',
      trailing: SettingsGroupValue(host.terminalHost ? '已注册 · sh' : '未注册'),
    ),
    SettingsGroupRow(
      title: '结构化能力',
      trailing: SettingsGroupValue('${host.structuredCapabilities.length} 项'),
    ),
  ];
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
    'RuntimePermission' => '授予',
    'OpenSystemSettings' => '去设置',
    'HostManaged' => '授予',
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
    return showOperitDialog<int>(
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
    return OperitDialogScaffold(
      title: widget.title,
      showCloseButton: true,
      actions: <Widget>[
        OperitDialogButton(
          label: l10n.cancel,
          onTap: () => Navigator.of(context).pop(),
        ),
        OperitDialogButton(
          label: l10n.save,
          primary: true,
          onTap: () {
            if (!_formKey.currentState!.validate()) {
              return;
            }
            Navigator.of(context).pop(int.parse(_controller.text.trim()));
          },
        ),
      ],
      child: Form(
        key: _formKey,
        child: OperitFieldRow(
          label: widget.label,
          child: TextFormField(
            controller: _controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
            ],
            decoration: operitSettingsFieldDecoration(hint: widget.label),
            validator: (value) {
              final text = value?.trim() ?? '';
              if (text.isEmpty) {
                return widget.label;
              }
              return null;
            },
          ),
        ),
      ),
    );
  }
}
