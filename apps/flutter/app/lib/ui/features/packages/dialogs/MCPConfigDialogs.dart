// ignore_for_file: file_names

import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../../../core/proxy/generated/CoreProxyModels.g.dart' as core_proxy;
import '../../../common/components/OperitDialog.dart';
import '../../../components/forms/OperitFieldRow.dart';
import '../../../theme/OperitFormStyles.dart';
import '../../../theme/OperitInputDecoration.dart';
import '../../settings/components/SettingsControlStyles.dart';
import '../utils/MCPCommandRunner.dart';

/// Edits the display metadata the MCP list shows for one server.
class MCPMetadataEditDialog extends StatefulWidget {
  const MCPMetadataEditDialog({
    super.key,
    required this.serverId,
    required this.metadata,
    required this.clients,
    required this.onSaved,
  });

  final String serverId;
  final core_proxy.PluginMetadata metadata;
  final GeneratedCoreProxyClients clients;
  final Future<void> Function() onSaved;

  @override
  State<MCPMetadataEditDialog> createState() => _MCPMetadataEditDialogState();
}

class _MCPMetadataEditDialogState extends State<MCPMetadataEditDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _authorController;
  late final TextEditingController _versionController;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.metadata.name);
    _descriptionController = TextEditingController(
      text: widget.metadata.description,
    );
    _authorController = TextEditingController(text: widget.metadata.author);
    _versionController = TextEditingController(text: widget.metadata.version);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _authorController.dispose();
    _versionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return OperitDialogScaffold(
      title: '编辑 ${widget.serverId}',
      maxWidth: 520,
      actions: <Widget>[
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? '保存中' : '保存'),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          OperitFieldRow(
            label: '名称',
            child: TextField(
              controller: _nameController,
              decoration: operitSettingsFieldDecoration(),
            ),
          ),
          const SizedBox(height: 10),
          OperitFieldRow(
            label: '简介',
            multiLine: true,
            child: TextField(
              controller: _descriptionController,
              minLines: 3,
              maxLines: 6,
              decoration: operitSettingsFieldDecoration(),
            ),
          ),
          const SizedBox(height: 10),
          OperitFieldRow(
            label: '作者',
            child: TextField(
              controller: _authorController,
              decoration: operitSettingsFieldDecoration(),
            ),
          ),
          const SizedBox(height: 10),
          OperitFieldRow(
            label: '版本',
            child: TextField(
              controller: _versionController,
              decoration: operitSettingsFieldDecoration(),
            ),
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _error!,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 12,
                  color: theme.colorScheme.error,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.clients.permissionsMcpRuntimeMcpLocalServer
          .addOrUpdatePluginMetadata(
            pluginId: widget.serverId,
            metadata: core_proxy.PluginMetadata(
              name: _nameController.text.trim(),
              description: _descriptionController.text.trim(),
              author: _authorController.text.trim(),
              version: _versionController.text.trim(),
            ),
          );
      await widget.onSaved();
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop();
    } catch (error, stackTrace) {
      debugPrint('Failed to save MCP metadata: $error\n$stackTrace');
      if (!mounted) {
        return;
      }
      setState(() {
        _saving = false;
        _error = error.toString();
      });
    }
  }
}

/// Edits how one MCP server is launched or reached and restarts it on save.
class MCPConfigEditDialog extends StatefulWidget {
  const MCPConfigEditDialog({
    super.key,
    required this.serverId,
    required this.server,
    required this.clients,
    required this.onSaved,
  });

  final String serverId;
  final core_proxy.ServerConfig server;
  final GeneratedCoreProxyClients clients;
  final Future<void> Function() onSaved;

  @override
  State<MCPConfigEditDialog> createState() => _MCPConfigEditDialogState();
}

class _MCPConfigEditDialogState extends State<MCPConfigEditDialog> {
  late bool _remote;
  late final TextEditingController _commandController;
  late final TextEditingController _argsController;
  late final TextEditingController _urlController;
  late final TextEditingController _bearerTokenController;
  late String _type;
  late final TextEditingController _headersController;
  late final TextEditingController _envController;
  late final TextEditingController _autoApproveController;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _remote = widget.server.url?.trim().isNotEmpty == true;
    _commandController = TextEditingController(text: widget.server.command);
    _argsController = TextEditingController(
      text: widget.server.args.join('\n'),
    );
    _urlController = TextEditingController(text: widget.server.url ?? '');
    _type = widget.server.type?.toLowerCase() == 'sse'
        ? 'sse'
        : 'streamable-http';
    _bearerTokenController = TextEditingController(
      text: widget.server.bearerToken,
    );
    _headersController = TextEditingController(
      text: _mapToLines(widget.server.headers),
    );
    _envController = TextEditingController(
      text: _mapToLines(widget.server.env),
    );
    _autoApproveController = TextEditingController(
      text: widget.server.autoApprove.join('\n'),
    );
  }

  @override
  void dispose() {
    _commandController.dispose();
    _argsController.dispose();
    _urlController.dispose();
    _bearerTokenController.dispose();
    _headersController.dispose();
    _envController.dispose();
    _autoApproveController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return OperitDialogScaffold(
      title: '编辑 ${widget.serverId}',
      maxWidth: 560,
      maxHeight: 620,
      actions: <Widget>[
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? '保存中' : '保存'),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SettingsSegmentedSelector<bool>(
            value: _remote,
            expand: true,
            segments: const <ButtonSegment<bool>>[
              ButtonSegment<bool>(value: false, label: Text('本地')),
              ButtonSegment<bool>(value: true, label: Text('远程')),
            ],
            onChanged: (value) => setState(() => _remote = value),
          ),
          const SizedBox(height: 16),
          if (_remote) ...<Widget>[
            OperitFieldRow(
              label: 'URL',
              child: TextField(
                controller: _urlController,
                decoration: operitSettingsFieldDecoration(),
              ),
            ),
            const SizedBox(height: 10),
            OperitFieldRow(
              label: '传输',
              child: OperitFormStyles.dropdownButtonFormField<String>(
                context,
                initialValue: _type,
                style: OperitFormStyles.dropdownTextStyle(context),
                decoration: const InputDecoration(border: InputBorder.none),
                items: const <DropdownMenuItem<String>>[
                  DropdownMenuItem<String>(
                    value: 'streamable-http',
                    child: Text('streamable-http'),
                  ),
                  DropdownMenuItem<String>(value: 'sse', child: Text('sse')),
                ],
                onChanged: (value) {
                  if (value == null) {
                    return;
                  }
                  setState(() => _type = value);
                },
              ),
            ),
            const SizedBox(height: 10),
            OperitFieldRow(
              label: 'Token',
              child: TextField(
                controller: _bearerTokenController,
                obscureText: true,
                decoration: operitSettingsFieldDecoration(hint: 'Bearer Token'),
              ),
            ),
            const SizedBox(height: 10),
            OperitFieldRow(
              label: 'Headers',
              multiLine: true,
              helperText: '每行一个，格式：Name: Value',
              child: TextField(
                controller: _headersController,
                minLines: 3,
                maxLines: 6,
                decoration: operitSettingsFieldDecoration(),
              ),
            ),
          ] else ...<Widget>[
            OperitFieldRow(
              label: '命令',
              child: TextField(
                controller: _commandController,
                decoration: operitSettingsFieldDecoration(),
              ),
            ),
            const SizedBox(height: 10),
            OperitFieldRow(
              label: '参数',
              multiLine: true,
              helperText: '每行一个参数',
              child: TextField(
                controller: _argsController,
                minLines: 3,
                maxLines: 6,
                decoration: operitSettingsFieldDecoration(),
              ),
            ),
            const SizedBox(height: 10),
            OperitFieldRow(
              label: '环境变量',
              multiLine: true,
              helperText: '每行一个，格式：Name: Value',
              child: TextField(
                controller: _envController,
                minLines: 3,
                maxLines: 6,
                decoration: operitSettingsFieldDecoration(),
              ),
            ),
          ],
          const SizedBox(height: 10),
          OperitFieldRow(
            label: '自动批准',
            multiLine: true,
            helperText: '每行一个工具名',
            child: TextField(
              controller: _autoApproveController,
              minLines: 2,
              maxLines: 5,
              decoration: operitSettingsFieldDecoration(),
            ),
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 12,
                color: theme.colorScheme.error,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final headers = _parseMapLines(_headersController.text, 'Headers');
      final env = _parseMapLines(_envController.text, '环境变量');
      final bearerToken = _bearerTokenController.text.trim();
      final server = core_proxy.ServerConfig(
        command: _remote ? '' : _commandController.text.trim(),
        args: _remote ? <String>[] : _lineList(_argsController.text),
        url: _remote ? _urlController.text.trim() : null,
        type: _remote ? _type : null,
        bearerToken: _remote && bearerToken.isNotEmpty ? bearerToken : null,
        headers: _remote ? headers : <String, String>{},
        disabled: widget.server.disabled,
        autoApprove: _lineList(_autoApproveController.text),
        env: _remote ? <String, String>{} : env,
      );
      final saved = await widget.clients.permissionsMcpRuntimeMcpLocalServer
          .savePluginConfig(
            pluginId: widget.serverId,
            configJson: jsonEncode(<String, Object?>{
              'mcpServers': <String, Object?>{widget.serverId: server.toJson()},
            }),
          );
      if (!mounted) {
        return;
      }
      if (!saved) {
        setState(() {
          _saving = false;
          _error = '配置未保存，请检查必填字段。';
        });
        return;
      }
      if (server.disabled) {
        await killMcpServer(clients: widget.clients, serverId: widget.serverId);
      } else {
        await restartMcpServer(
          clients: widget.clients,
          serverId: widget.serverId,
        );
      }
      await widget.onSaved();
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _saving = false;
        _error = error.toString();
      });
    }
  }

  List<String> _lineList(String text) {
    return text
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList(growable: false);
  }

  Map<String, String> _parseMapLines(String text, String label) {
    final map = <String, String>{};
    for (final rawLine in text.split('\n')) {
      final line = rawLine.trim();
      if (line.isEmpty) {
        continue;
      }
      final separatorIndex = line.indexOf(':');
      if (separatorIndex <= 0) {
        throw '$label 格式错误：$line';
      }
      final key = line.substring(0, separatorIndex).trim();
      final value = line.substring(separatorIndex + 1).trim();
      if (key.isEmpty) {
        throw '$label 名称不能为空：$line';
      }
      map[key] = value;
    }
    return map;
  }

  String _mapToLines(Map<String, String> map) {
    return map.entries
        .map((entry) => '${entry.key}: ${entry.value}')
        .join('\n');
  }
}

/// Lists parameter names declared by an MCP tool's JSON schema.
List<String> mcpToolParameterNames(String inputSchema) {
  final schema = jsonDecode(inputSchema) as Map<String, Object?>;
  final properties =
      (schema['properties'] as Map<Object?, Object?>?) ?? <Object?, Object?>{};
  return properties.keys.map((key) => key as String).toList()..sort();
}
