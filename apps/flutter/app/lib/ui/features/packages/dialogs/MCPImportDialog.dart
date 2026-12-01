// ignore_for_file: file_names

import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../../../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../../common/components/OperitDialog.dart';
import '../../../components/forms/OperitFieldRow.dart';
import '../../../theme/OperitFormStyles.dart';
import '../../../theme/OperitInputDecoration.dart';
import '../../settings/components/SettingsControlStyles.dart';
import '../utils/MCPCommandRunner.dart';
import '../components/ExtensionScopeControls.dart';

import 'package:operit2/ui/common/icons/operit_icons.dart';
class MCPImportResult {
  const MCPImportResult({required this.message});

  final String message;
}

class _ImportedMcpServerLifecycle {
  const _ImportedMcpServerLifecycle({
    required this.serverId,
    required this.enabled,
  });

  final String serverId;
  final bool enabled;
}

class MCPImportDialog extends StatefulWidget {
  const MCPImportDialog({super.key, required this.clients});

  final GeneratedCoreProxyClients clients;

  @override
  State<MCPImportDialog> createState() => _MCPImportDialogState();
}

enum _MCPImportMode { zip, github, config, form }

class _MCPImportDialogState extends State<MCPImportDialog> {
  final _formKey = GlobalKey<FormState>();
  final _configFormPaneKey = GlobalKey<_MCPFormConfigPaneState>();
  final _pluginIdController = TextEditingController();
  final _repoUrlController = TextEditingController();
  final _nameController = TextEditingController();
  final _mergeConfigController = TextEditingController();

  _MCPImportMode _mode = _MCPImportMode.zip;
  XFile? _zipFile;
  bool _busy = false;

  @override
  void dispose() {
    _pluginIdController.dispose();
    _repoUrlController.dispose();
    _nameController.dispose();
    _mergeConfigController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return OperitDialogScaffold(
      title: '添加 MCP',
      maxWidth: 520,
      actions: <Widget>[
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('关闭'),
        ),
        if (_mode == _MCPImportMode.zip || _mode == _MCPImportMode.github)
          FilledButton(
            onPressed: _busy ? null : _installPlugin,
            child: const Text('安装'),
          )
        else
          FilledButton(
            onPressed: _busy
                ? null
                : _mode == _MCPImportMode.config
                ? _mergeConfig
                : _mergeFormConfigFromPane,
            child: const Text('合并'),
          ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SettingsSegmentedSelector<_MCPImportMode>(
            value: _mode,
            expand: true,
            segments: const <ButtonSegment<_MCPImportMode>>[
              ButtonSegment<_MCPImportMode>(
                value: _MCPImportMode.zip,
                label: Text('ZIP'),
              ),
              ButtonSegment<_MCPImportMode>(
                value: _MCPImportMode.github,
                label: Text('GitHub'),
              ),
              ButtonSegment<_MCPImportMode>(
                value: _MCPImportMode.config,
                label: Text('配置'),
              ),
              ButtonSegment<_MCPImportMode>(
                value: _MCPImportMode.form,
                label: Text('表单'),
              ),
            ],
            onChanged: (value) {
              if (_busy) return;
              setState(() => _mode = value);
            },
          ),
          const SizedBox(height: 12),
          Text(
            _mode == _MCPImportMode.zip || _mode == _MCPImportMode.github
                ? '本地部署 MCP 仅保存在本设备，不参与空间同步。'
                : '远程 MCP 可选择设备空间；包含本地命令的配置仅限本设备。',
            style: theme.textTheme.bodySmall?.copyWith(
              fontSize: 11,
              height: 1.45,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 160),
            child: _mode == _MCPImportMode.config
                ? _JsonMergePane(
                    key: const ValueKey<_MCPImportMode>(_MCPImportMode.config),
                    controller: _mergeConfigController,
                    enabled: !_busy,
                  )
                : _mode == _MCPImportMode.form
                ? MCPFormConfigPane(
                    key: _configFormPaneKey,
                    enabled: !_busy,
                    onMergeForm: _mergeFormConfig,
                  )
                : Form(
                    key: _formKey,
                    child: Column(
                      key: ValueKey<_MCPImportMode>(_mode),
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        if (_mode == _MCPImportMode.zip)
                          _ZipPickerRow(
                            file: _zipFile,
                            enabled: !_busy,
                            onPick: _pickZip,
                          )
                        else
                          OperitFieldRow(
                            label: '仓库 URL',
                            child: TextFormField(
                              controller: _repoUrlController,
                              enabled: !_busy,
                              decoration: operitSettingsFieldDecoration(
                                hint: 'https://github.com/username/repo',
                              ),
                              validator: _required,
                            ),
                          ),
                        const SizedBox(height: 10),
                        OperitFieldRow(
                          label: 'MCP ID',
                          child: TextFormField(
                            controller: _pluginIdController,
                            enabled: !_busy,
                            decoration: operitSettingsFieldDecoration(
                              hint: 'my-mcp',
                            ),
                            validator: _required,
                          ),
                        ),
                        const SizedBox(height: 10),
                        OperitFieldRow(
                          label: '名称',
                          child: TextFormField(
                            controller: _nameController,
                            enabled: !_busy,
                            decoration: operitSettingsFieldDecoration(),
                            validator: _required,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              '简介会在启动并获取工具后生成。',
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontSize: 11,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
          if (_busy) ...<Widget>[
            const SizedBox(height: 16),
            LinearProgressIndicator(
              minHeight: 2,
              color: colorScheme.primary,
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _pickZip() async {
    final file = await openFile(
      acceptedTypeGroups: const <XTypeGroup>[
        XTypeGroup(label: 'Zip', extensions: <String>['zip']),
      ],
    );
    if (file == null) {
      return;
    }
    setState(() {
      _zipFile = file;
    });
  }

  /// Uses structured MCP definitions to enforce the local deployment boundary.
  Future<String?> _chooseConfigScope(String jsonConfig) async {
    final document = jsonDecode(jsonConfig);
    if (document is! Map<String, dynamic> ||
        document['mcpServers'] is! Map<String, dynamic>) {
      throw const FormatException('MCP 配置必须包含 mcpServers 对象');
    }
    final servers = document['mcpServers'] as Map<String, dynamic>;
    if (servers.isEmpty) throw const FormatException('MCP 配置为空');
    for (final definition in servers.values) {
      if (definition is! Map<String, dynamic>) {
        throw const FormatException('MCP 服务必须是对象');
      }
      final command = definition['command'];
      final url = definition['url'];
      final local = command is String && command.trim().isNotEmpty;
      final remote = url is String && url.trim().isNotEmpty;
      if (local == remote) {
        throw const FormatException('MCP 服务必须且只能指定 command 或 url');
      }
    }
    final hasLocal = servers.values.any(
      (definition) =>
          definition['command'] is String &&
          (definition['command'] as String).trim().isNotEmpty,
    );
    if (hasLocal) return 'device';
    if (!mounted) return null;
    return chooseExtensionScope(context);
  }

  Future<void> _mergeConfig() async {
    final jsonConfig = _mergeConfigController.text.trim();
    if (jsonConfig.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('请粘贴 MCP 配置'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    String? scope;
    try {
      scope = await _chooseConfigScope(jsonConfig);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
      return;
    }
    if (scope == null) return;
    await _run(() async {
      final lifecycles = _serverLifecyclesFromConfig(jsonConfig);
      final count = await widget.clients.permissionsMcpRuntimeMcpLocalServer
          .mergeConfigFromJsonWithScope(jsonConfig: jsonConfig, scope: scope!);
      await _applyImportedServerLifecycles(lifecycles);
      return '已导入 $count 个 MCP 服务';
    });
  }

  Future<void> _mergeFormConfig(String jsonConfig) async {
    String? scope;
    try {
      scope = await _chooseConfigScope(jsonConfig);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
      return;
    }
    if (scope == null) return;
    await _run(() async {
      final lifecycles = _serverLifecyclesFromConfig(jsonConfig);
      final count = await widget.clients.permissionsMcpRuntimeMcpLocalServer
          .mergeConfigFromJsonWithScope(jsonConfig: jsonConfig, scope: scope!);
      await _applyImportedServerLifecycles(lifecycles);
      return '已导入 $count 个 MCP 服务';
    });
  }

  Future<void> _mergeFormConfigFromPane() async {
    await _configFormPaneKey.currentState?.merge();
  }

  Future<void> _installPlugin() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    if (_mode == _MCPImportMode.zip && _zipFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('请选择 ZIP 文件'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    await _run(() {
      final pluginId = _pluginIdController.text.trim();
      final name = _nameController.text.trim();
      if (_mode == _MCPImportMode.zip) {
        return widget.clients.application
            .mcpRepository()
            .installMcpServerFromZipForFlutter(
              pluginId: pluginId,
              zipPath: _zipFile!.path,
              name: name,
              description: '',
              mcpConfig: '',
            )
            .then((path) async {
              await startMcpServer(clients: widget.clients, serverId: pluginId);
              return path;
            });
      }
      return widget.clients.application
          .mcpRepository()
          .installMcpServerWithObjectForFlutter(
            pluginId: pluginId,
            repoUrl: _repoUrlController.text.trim(),
            name: name,
            description: '',
            mcpConfig: '',
          )
          .then((path) async {
            await startMcpServer(clients: widget.clients, serverId: pluginId);
            return path;
          });
    }, successMessage: '已安装并启动 MCP');
  }

  List<_ImportedMcpServerLifecycle> _serverLifecyclesFromConfig(
    String jsonConfig,
  ) {
    final decoded = jsonDecode(jsonConfig);
    if (decoded is! Map<Object?, Object?>) {
      throw const FormatException('MCP 配置必须是 JSON object');
    }
    final rawServers = decoded['mcpServers'];
    if (rawServers is! Map<Object?, Object?>) {
      throw const FormatException('MCP 配置缺少 mcpServers');
    }
    final lifecycles = <_ImportedMcpServerLifecycle>[];
    for (final entry in rawServers.entries) {
      final rawServerId = entry.key;
      if (rawServerId is! String || rawServerId.trim().isEmpty) {
        throw const FormatException('mcpServers 的 key 必须是非空字符串');
      }
      final rawConfig = entry.value;
      if (rawConfig is! Map<Object?, Object?>) {
        throw FormatException('$rawServerId 配置必须是 JSON object');
      }
      final rawDisabled = rawConfig['disabled'];
      if (rawDisabled != null && rawDisabled is! bool) {
        throw FormatException('$rawServerId disabled 必须是 bool');
      }
      lifecycles.add(
        _ImportedMcpServerLifecycle(
          serverId: rawServerId.trim(),
          enabled: rawDisabled != true,
        ),
      );
    }
    return lifecycles;
  }

  Future<void> _applyImportedServerLifecycles(
    List<_ImportedMcpServerLifecycle> lifecycles,
  ) async {
    for (final lifecycle in lifecycles) {
      await applyMcpServerLifecycle(
        clients: widget.clients,
        serverId: lifecycle.serverId,
        enabled: lifecycle.enabled,
      );
    }
  }

  Future<void> _run(
    Future<String> Function() action, {
    String? successMessage,
  }) async {
    setState(() {
      _busy = true;
    });
    try {
      final result = await action();
      if (!mounted) {
        return;
      }
      Navigator.of(
        context,
      ).pop(MCPImportResult(message: successMessage ?? result));
    } catch (error, stackTrace) {
      debugPrint('Failed to import MCP: $error\n$stackTrace');
      if (!mounted) {
        return;
      }
      setState(() {
        _busy = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString()),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  String? _required(String? value) {
    return value == null || value.trim().isEmpty ? '必填' : null;
  }
}

class _ZipPickerRow extends StatelessWidget {
  const _ZipPickerRow({
    required this.file,
    required this.enabled,
    required this.onPick,
  });

  final XFile? file;
  final bool enabled;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return OutlinedButton.icon(
      onPressed: enabled ? onPick : null,
      icon: const Icon(OperitIcons.folder_zip_outlined),
      label: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          file?.name ?? '选择 ZIP 文件',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: file == null ? colorScheme.onSurfaceVariant : null,
          ),
        ),
      ),
    );
  }
}

class MCPFormConfigPane extends StatefulWidget {
  const MCPFormConfigPane({
    super.key,
    required this.enabled,
    required this.onMergeForm,
  });

  final bool enabled;
  final Future<void> Function(String jsonConfig) onMergeForm;

  @override
  State<MCPFormConfigPane> createState() => _MCPFormConfigPaneState();
}

class _MCPFormConfigPaneState extends State<MCPFormConfigPane> {
  final _formKey = GlobalKey<FormState>();
  final _serverIdController = TextEditingController();
  final _commandController = TextEditingController();
  final _argsController = TextEditingController();
  final _urlController = TextEditingController();
  final _bearerTokenController = TextEditingController();
  final _headersController = TextEditingController();
  final _envController = TextEditingController();

  bool _remote = false;
  String _type = 'streamable-http';

  @override
  void dispose() {
    _serverIdController.dispose();
    _commandController.dispose();
    _argsController.dispose();
    _urlController.dispose();
    _bearerTokenController.dispose();
    _headersController.dispose();
    _envController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Form(
          key: _formKey,
          child: _FormConfigPane(
            remote: _remote,
            type: _type,
            enabled: widget.enabled,
            serverIdController: _serverIdController,
            commandController: _commandController,
            argsController: _argsController,
            urlController: _urlController,
            bearerTokenController: _bearerTokenController,
            headersController: _headersController,
            envController: _envController,
            onRemoteChanged: (value) {
              setState(() {
                _remote = value;
              });
            },
            onTypeChanged: (value) {
              setState(() {
                _type = value;
              });
            },
          ),
        ),
      ],
    );
  }

  Future<void> merge() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    final serverId = _serverIdController.text.trim();
    final bearerToken = _bearerTokenController.text.trim();
    final config = <String, Object?>{
      'mcpServers': <String, Object?>{
        serverId: _remote
            ? <String, Object?>{
                'url': _urlController.text.trim(),
                'type': _type,
                if (bearerToken.isNotEmpty) 'bearerToken': bearerToken,
                'headers': _parseMapLines(_headersController.text),
                'disabled': false,
                'autoApprove': <String>[],
              }
            : <String, Object?>{
                'command': _commandController.text.trim(),
                'args': _lineList(_argsController.text),
                'env': _parseMapLines(_envController.text),
                'disabled': false,
                'autoApprove': <String>[],
              },
      },
    };
    await widget.onMergeForm(_jsonEncode(config));
  }

  List<String> _lineList(String value) {
    return value
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList(growable: false);
  }

  Map<String, String> _parseMapLines(String value) {
    final map = <String, String>{};
    for (final line in value.split('\n')) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) {
        continue;
      }
      final separator = trimmed.indexOf(':');
      if (separator <= 0) {
        continue;
      }
      final key = trimmed.substring(0, separator).trim();
      final itemValue = trimmed.substring(separator + 1).trim();
      if (key.isNotEmpty) {
        map[key] = itemValue;
      }
    }
    return map;
  }

  String _jsonEncode(Object? value) {
    return const JsonEncoder.withIndent('  ').convert(value);
  }
}

class _JsonMergePane extends StatelessWidget {
  const _JsonMergePane({
    super.key,
    required this.controller,
    required this.enabled,
  });

  final TextEditingController controller;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return OperitFieldRow(
      label: 'MCP 配置',
      multiLine: true,
      child: TextField(
        controller: controller,
        enabled: enabled,
        minLines: 8,
        maxLines: 14,
        decoration: operitSettingsFieldDecoration(
          hint: '{\n  "mcpServers": {\n    ...\n  }\n}',
        ),
      ),
    );
  }
}

class _FormConfigPane extends StatelessWidget {
  const _FormConfigPane({
    required this.remote,
    required this.type,
    required this.enabled,
    required this.serverIdController,
    required this.commandController,
    required this.argsController,
    required this.urlController,
    required this.bearerTokenController,
    required this.headersController,
    required this.envController,
    required this.onRemoteChanged,
    required this.onTypeChanged,
  });

  final bool remote;
  final String type;
  final bool enabled;
  final TextEditingController serverIdController;
  final TextEditingController commandController;
  final TextEditingController argsController;
  final TextEditingController urlController;
  final TextEditingController bearerTokenController;
  final TextEditingController headersController;
  final TextEditingController envController;
  final ValueChanged<bool> onRemoteChanged;
  final ValueChanged<String> onTypeChanged;

  @override
  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SettingsSegmentedSelector<bool>(
          value: remote,
          expand: true,
          segments: const <ButtonSegment<bool>>[
            ButtonSegment<bool>(value: false, label: Text('本地')),
            ButtonSegment<bool>(value: true, label: Text('远程')),
          ],
          onChanged: enabled ? onRemoteChanged : (_) {},
        ),
        const SizedBox(height: 12),
        OperitFieldRow(
          label: '服务 ID',
          child: TextFormField(
            controller: serverIdController,
            enabled: enabled,
            decoration: operitSettingsFieldDecoration(),
            validator: _required,
          ),
        ),
        const SizedBox(height: 10),
        if (remote) ...<Widget>[
          OperitFieldRow(
            label: 'URL',
            child: TextFormField(
              controller: urlController,
              enabled: enabled,
              decoration: operitSettingsFieldDecoration(hint: 'https://example.com'),
              validator: _required,
            ),
          ),
          const SizedBox(height: 10),
          OperitFieldRow(
            label: '传输',
            child: OperitFormStyles.dropdownButtonFormField<String>(
              context,
              initialValue: type,
              style: OperitFormStyles.dropdownTextStyle(context),
              decoration: const InputDecoration(border: InputBorder.none),
              items: const <DropdownMenuItem<String>>[
                DropdownMenuItem<String>(
                  value: 'streamable-http',
                  child: Text('streamable-http'),
                ),
                DropdownMenuItem<String>(value: 'sse', child: Text('sse')),
              ],
              onChanged: enabled
                  ? (value) {
                      if (value != null) {
                        onTypeChanged(value);
                      }
                    }
                  : null,
            ),
          ),
          const SizedBox(height: 10),
          OperitFieldRow(
            label: 'Token',
            child: TextFormField(
              controller: bearerTokenController,
              enabled: enabled,
              obscureText: true,
              decoration: operitSettingsFieldDecoration(hint: 'Bearer Token'),
            ),
          ),
          const SizedBox(height: 10),
          OperitFieldRow(
            label: 'Headers',
            multiLine: true,
            helperText: '每行一个，格式：Name: Value',
            child: TextFormField(
              controller: headersController,
              enabled: enabled,
              minLines: 2,
              maxLines: 4,
              decoration: operitSettingsFieldDecoration(),
            ),
          ),
        ] else ...<Widget>[
          OperitFieldRow(
            label: '命令',
            child: TextFormField(
              controller: commandController,
              enabled: enabled,
              decoration: operitSettingsFieldDecoration(),
              validator: _required,
            ),
          ),
          const SizedBox(height: 10),
          OperitFieldRow(
            label: '参数',
            multiLine: true,
            helperText: '每行一个参数',
            child: TextFormField(
              controller: argsController,
              enabled: enabled,
              minLines: 2,
              maxLines: 4,
              decoration: operitSettingsFieldDecoration(),
            ),
          ),
          const SizedBox(height: 10),
          OperitFieldRow(
            label: '环境变量',
            multiLine: true,
            helperText: '每行一个，格式：Name: Value',
            child: TextFormField(
              controller: envController,
              enabled: enabled,
              minLines: 2,
              maxLines: 4,
              decoration: operitSettingsFieldDecoration(),
            ),
          ),
        ],
      ],
    );
  }

  String? _required(String? value) {
    return value == null || value.trim().isEmpty ? '必填' : null;
  }
}
