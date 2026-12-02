// ignore_for_file: file_names

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import '../components/ExtensionScopeControls.dart';

import '../../../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../../common/components/OperitDialog.dart';
import '../../../components/forms/OperitFieldRow.dart';
import '../../settings/components/SettingsControlStyles.dart';
import '../../../theme/OperitInputDecoration.dart';

import 'package:operit2/ui/common/icons/operit_icons.dart';

class SkillImportResult {
  const SkillImportResult({required this.message});

  final String message;
}

class SkillImportDialog extends StatefulWidget {
  const SkillImportDialog({super.key, required this.clients});

  final GeneratedCoreProxyClients clients;

  @override
  State<SkillImportDialog> createState() => _SkillImportDialogState();
}

enum _SkillImportMode { github, zip, direct }

class _SkillImportDialogState extends State<SkillImportDialog> {
  final _formKey = GlobalKey<FormState>();
  final _repoUrlController = TextEditingController();
  final _skillIdController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _contentController = TextEditingController();

  _SkillImportMode _mode = _SkillImportMode.github;
  XFile? _zipFile;
  List<XFile> _attachments = <XFile>[];
  bool _busy = false;

  @override
  void dispose() {
    _repoUrlController.dispose();
    _skillIdController.dispose();
    _descriptionController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return OperitDialogScaffold(
      title: '添加技能',
      maxWidth: 560,
      actions: <Widget>[
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _busy ? null : _import,
          child: const Text('导入'),
        ),
      ],
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SettingsSegmentedSelector<_SkillImportMode>(
              value: _mode,
              expand: true,
              segments: const <ButtonSegment<_SkillImportMode>>[
                ButtonSegment<_SkillImportMode>(
                  value: _SkillImportMode.github,
                  label: Text('GitHub'),
                ),
                ButtonSegment<_SkillImportMode>(
                  value: _SkillImportMode.zip,
                  label: Text('ZIP'),
                ),
                ButtonSegment<_SkillImportMode>(
                  value: _SkillImportMode.direct,
                  label: Text('手写'),
                ),
              ],
              onChanged: (value) {
                if (_busy) return;
                setState(() => _mode = value);
              },
            ),
            const SizedBox(height: 16),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 160),
              child: switch (_mode) {
                _SkillImportMode.github => OperitFieldRow(
                  key: const ValueKey<_SkillImportMode>(
                    _SkillImportMode.github,
                  ),
                  label: '仓库链接',
                  child: TextFormField(
                    controller: _repoUrlController,
                    enabled: !_busy,
                    decoration: operitSettingsFieldDecoration(
                      hint: 'https://github.com/username/repo',
                    ),
                    validator: _required,
                  ),
                ),
                _SkillImportMode.zip => _ZipPickerRow(
                  key: const ValueKey<_SkillImportMode>(_SkillImportMode.zip),
                  file: _zipFile,
                  enabled: !_busy,
                  onPick: _pickZip,
                ),
                _SkillImportMode.direct => Column(
                  key: const ValueKey<_SkillImportMode>(
                    _SkillImportMode.direct,
                  ),
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    OperitFieldRow(
                      label: '技能 ID',
                      child: TextFormField(
                        controller: _skillIdController,
                        enabled: !_busy,
                        decoration: operitSettingsFieldDecoration(
                          hint: 'my-skill',
                        ),
                        validator: _required,
                      ),
                    ),
                    const SizedBox(height: 10),
                    OperitFieldRow(
                      label: '描述',
                      child: TextFormField(
                        controller: _descriptionController,
                        enabled: !_busy,
                        decoration: operitSettingsFieldDecoration(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    OperitFieldRow(
                      label: '内容',
                      multiLine: true,
                      child: TextFormField(
                        controller: _contentController,
                        enabled: !_busy,
                        minLines: 7,
                        maxLines: 12,
                        decoration: operitSettingsFieldDecoration(
                          hint: '写下这个技能的使用说明',
                        ),
                        validator: _required,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            '附件 ${_attachments.length}',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: colorScheme.onSurfaceVariant),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: _busy ? null : _pickAttachments,
                          icon: const Icon(
                            OperitIcons.attach_file_rounded,
                            size: 18,
                          ),
                          label: const Text('添加附件'),
                        ),
                      ],
                    ),
                    if (_attachments.isNotEmpty)
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 140),
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: _attachments.length,
                          itemBuilder: (context, index) {
                            final file = _attachments[index];
                            return ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                file.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: IconButton(
                                onPressed: _busy
                                    ? null
                                    : () {
                                        setState(() {
                                          _attachments = <XFile>[
                                            ..._attachments.take(index),
                                            ..._attachments.skip(index + 1),
                                          ];
                                        });
                                      },
                                icon: const Icon(
                                  OperitIcons.close_rounded,
                                  size: 18,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              },
            ),
            if (_busy) ...<Widget>[
              const SizedBox(height: 16),
              LinearProgressIndicator(minHeight: 2, color: colorScheme.primary),
            ],
          ],
        ),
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

  Future<void> _pickAttachments() async {
    final files = await openFiles();
    setState(() {
      _attachments = <XFile>[..._attachments, ...files];
    });
  }

  Future<void> _import() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    if (_mode == _SkillImportMode.zip && _zipFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('请选择 ZIP 文件'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    final scope = await chooseExtensionScope(context);
    if (scope == null) return;
    setState(() {
      _busy = true;
    });
    try {
      final repository = widget.clients.application.skillRepository();
      final before = await repository.getAvailableSkillPackages();
      final result = await switch (_mode) {
        _SkillImportMode.github =>
          widget.clients.application
              .skillRepository()
              .importSkillFromGitHubRepo(
                repoUrl: _repoUrlController.text.trim(),
              ),
        _SkillImportMode.zip =>
          widget.clients.application.skillRepository().importSkillFromZip(
            zipFile: _zipFile!.path,
          ),
        _SkillImportMode.direct =>
          widget.clients.application
              .skillRepository()
              .importSkillFromDirectInput(
                skillId: _skillIdController.text.trim(),
                description: _descriptionController.text.trim(),
                content: _contentController.text.trim(),
                attachmentPaths: _attachments
                    .map((file) => file.path)
                    .toList(growable: false),
              ),
      };
      final after = await repository.getAvailableSkillPackages();
      final added = after.keys.toSet().difference(before.keys.toSet());
      if (added.isEmpty) {
        if (result.startsWith('Imported skill: ') ||
            RegExp(r'^Imported [1-9]\d* skills;').hasMatch(result)) {
          final errors = await repository.getSkillLoadErrors();
          if (errors.isNotEmpty) {
            throw StateError(
              '技能加载失败：\n${errors.entries.map((entry) => '${entry.key}: ${entry.value}').join('\n')}',
            );
          }
          throw StateError('技能文件已导入，但未能加载。请刷新扩展列表并查看技能扫描错误。');
        }
        throw StateError('未导入新技能：$result');
      }
      for (final skillId in added) {
        await widget.clients.application.setExtensionScope(
          kind: 'skill',
          id: skillId,
          scope: scope,
        );
      }
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(SkillImportResult(message: result));
    } catch (error, stackTrace) {
      debugPrint('Failed to import skill: $error\n$stackTrace');
      if (!mounted) {
        return;
      }
      setState(() {
        _busy = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error is StateError ? error.message : error.toString()),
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
    super.key,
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
