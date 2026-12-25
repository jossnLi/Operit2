// ignore_for_file: file_names

import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../../../core/proxy/generated/CoreProxyModels.g.dart' as core_proxy;
import '../../../../l10n/generated/app_localizations.dart';
import '../../../common/components/M3LoadingIndicator.dart';
import '../../../common/components/OperitDialog.dart';
import '../../../theme/OperitInputDecoration.dart';
import '../components/ExtensionAvatar.dart';
import '../model/ExtensionCatalogController.dart';
import '../utils/PackageDisplayUtils.dart';

typedef _PackageSection = ({
  core_proxy.ToolPackage package,
  core_proxy.ExtensionCatalogEntry? entry,
  String label,
});

class PackageEnvironmentVariablesDialog extends StatefulWidget {
  /// Creates an editor backed by the runtime environment preference store.
  const PackageEnvironmentVariablesDialog({
    super.key,
    required this.clients,
    this.package,
    this.focusVariable,
  });

  final GeneratedCoreProxyClients clients;
  final core_proxy.ToolPackage? package;
  final String? focusVariable;

  /// Opens the environment editor for one installed package or the enabled package list.
  static Future<void> show({
    required BuildContext context,
    required GeneratedCoreProxyClients clients,
    core_proxy.ToolPackage? package,
    String? focusVariable,
  }) {
    return showOperitDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => PackageEnvironmentVariablesDialog(
        clients: clients,
        package: package,
        focusVariable: focusVariable,
      ),
    );
  }

  /// Creates the state that loads and persists declared environment values.
  @override
  State<PackageEnvironmentVariablesDialog> createState() =>
      _PackageEnvironmentVariablesDialogState();
}

class _PackageEnvironmentVariablesDialogState
    extends State<PackageEnvironmentVariablesDialog> {
  final Map<(String, String), TextEditingController> _controllers = {};
  final Map<(String, String), String> _initialValues = {};
  final Map<String, String> _owners = {};
  final List<_PackageSection> _packages = [];
  bool _loading = true;
  bool _loaded = false;
  bool _saving = false;
  Object? _error;

  /// Starts loading package declarations and their effective runtime values.
  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  /// Releases each controller owned by an installation and variable name.
  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  /// Collects enabled packages with environment declarations.
  Future<List<core_proxy.ToolPackage>> _enabledPackages() async {
    final manager = widget.clients.application.packageManager();
    final available = await manager.getAvailablePackages();
    final enabled = (await manager.getEnabledPackageNames()).toSet();
    return available.values
        .where(
          (package) => enabled.contains(package.name) && package.env.isNotEmpty,
        )
        .toList();
  }

  /// Loads enabled packages, or only the target package when specified.
  Future<void> _load() async {
    try {
      final target = widget.package;
      final packages = target == null ? await _enabledPackages() : [target];
      final preferences = widget.clients.preferences.envPreferences;
      final environments = await Future.wait(
        packages.map(
          (package) =>
              preferences.getPackageEnvironment(packageName: package.name),
        ),
      );
      if (!mounted) {
        return;
      }
      final language = Localizations.localeOf(context).languageCode;
      final catalog = ExtensionCatalogController.of(widget.clients).snapshot;
      final entries = <String, core_proxy.ExtensionCatalogEntry>{
        if (catalog != null)
          for (final entry in catalog.installed)
            if (entry.kind == 'package') entry.id: entry,
      };
      final sections = packages
          .map(
            (package) => (
              package: package,
              entry: entries[package.name],
              label: toolPackageDisplayName(package, languageCode: language),
            ),
          )
          .toList()
        ..sort((left, right) {
          final byLabel = left.label.toLowerCase().compareTo(
            right.label.toLowerCase(),
          );
          return byLabel != 0
              ? byLabel
              : left.package.name.compareTo(right.package.name);
        });
      setState(() {
        _packages
          ..clear()
          ..addAll(sections);
        for (var index = 0; index < packages.length; index++) {
          final package = packages[index];
          final environment = environments[index];
          _owners[package.name] = environment.ownerId;
          for (final variable in package.env) {
            final key = (environment.ownerId, variable.name);
            final controller = _controllers.putIfAbsent(
              key,
              () => TextEditingController(
                text: environment.variables[variable.name],
              ),
            );
            _initialValues[key] = controller.text;
          }
        }
        _loading = false;
        _loaded = true;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _error = error;
      });
    }
  }

  /// Saves changed keys in their owning installation without replacing unrelated values.
  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final preferences = widget.clients.preferences.envPreferences;
      final changes = <String, Map<String, String?>>{};
      for (final entry in _controllers.entries) {
        final value = entry.value.text;
        if (value == _initialValues[entry.key]) {
          continue;
        }
        final ownerChanges = changes.putIfAbsent(entry.key.$1, () => {});
        ownerChanges[entry.key.$2] = value.trim().isEmpty ? null : value;
      }
      for (final entry in changes.entries) {
        await preferences.editPackageEnvironment(
          packageName: entry.key,
          changes: entry.value,
        );
      }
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
        _error = error;
      });
    }
  }

  /// Builds the grouped editor with explicit loading and persistence errors.
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return PopScope(
      canPop: !_saving,
      child: OperitDialogScaffold(
        title: l10n.packageConfigureEnvironmentVariables,
        maxWidth: 560,
        actions: <Widget>[
          TextButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: _loaded && !_saving ? _save : null,
            child: Text(l10n.save),
          ),
        ],
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: M3LoadingIndicator()),
              ),
            if (_loaded && _packages.isEmpty)
              Text(
                l10n.packageNoEnvironmentVariables,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            if (_loaded && _packages.isNotEmpty)
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 400),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      for (final section in _packages) ...<Widget>[
                        Padding(
                          padding: const EdgeInsets.only(top: 6, bottom: 8),
                          child: Row(
                            children: <Widget>[
                              if (section.entry != null) ...<Widget>[
                                ExtensionAvatar(
                                  seed: 'package:${section.package.name}',
                                  label: section.label,
                                  size: 22,
                                ),
                                const SizedBox(width: 8),
                              ],
                              Expanded(
                                child: Text(
                                  section.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        for (final env in section.package.env)
                          _buildVariable(context, section.package.name, env),
                        const SizedBox(height: 6),
                      ],
                    ],
                  ),
                ),
              ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: 12),
              Text(
                _error.toString(),
                style: TextStyle(fontSize: 12, color: theme.colorScheme.error),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Shows declaration metadata without applying the declared default value.
  Widget _buildVariable(
    BuildContext context,
    String packageName,
    core_proxy.EnvVar env,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final description = localizedText(env.description);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        env.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      env.requiredValue
                          ? l10n.required
                          : l10n.packageEnvironmentOptional,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: 10,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (env.defaultValue != null)
                Text(
                  l10n.packageEnvironmentDefault(env.defaultValue!),
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 10,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
          if (description.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 11,
                  height: 1.35,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          const SizedBox(height: 6),
          TextField(
            key: ValueKey<String>('package-env:$packageName:${env.name}'),
            controller: _controllers[(_owners[packageName]!, env.name)]!,
            autofocus: widget.focusVariable == env.name,
            enabled: !_saving,
            maxLines: 1,
            autocorrect: false,
            enableSuggestions: false,
            decoration: operitSettingsFieldDecoration(
              hint: env.requiredValue
                  ? l10n.packageEnvironmentInputRequired
                  : l10n.packageEnvironmentInputOptional,
            ),
          ),
        ],
      ),
    );
  }
}
