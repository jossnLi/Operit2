// ignore_for_file: file_names

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/bridge/ProxyCoreRuntimeBridge.dart';
import '../../../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../../../core/proxy/generated/CoreProxyModels.g.dart' as core_proxy;
import '../../../../l10n/generated/app_localizations.dart';
import '../../../common/components/M3LoadingIndicator.dart';
import '../../../common/components/OperitDialog.dart';
import '../../../components/forms/OperitFieldRow.dart';
import '../../../components/model_ai/ModelAiIcons.dart';
import '../../../components/model_ai/ModelAiSurfaces.dart';
import '../../../theme/OperitFormStyles.dart';
import '../../../theme/OperitGlassSurface.dart';
import '../../../theme/OperitInputDecoration.dart';
import '../../../theme/OperitSurfaceScrim.dart';
import '../../chat/tts/TtsPlaybackController.dart';
import '../model/ProviderLogo.dart';
import '../model/ProviderTypePicker.dart';

import 'package:operit2/ui/common/icons/operit_icons.dart';
import 'package:operit_ui/operit_ui.dart' show OperitPalette;
part 'TtsProviderWidgets.dart';
part 'SpeechEditorWidgets.dart';
part 'TtsProviderPages.dart';
part 'TtsProviderDialogs.dart';
part 'TtsSettingsModels.dart';
part 'SttProviderDialogs.dart';

const String _ttsTestText = '你好，我是 Operit 的语音试听。';

/// List of TTS providers inside the speech settings page.
///
/// The page is a list of answers, not a configuration tree: one row per
/// provider with its current voice on the right. Voices live on the provider
/// page behind each row, which keeps this level short enough to scan.
class TtsProviderSection extends StatefulWidget {
  const TtsProviderSection({
    super.key,
    GeneratedCoreProxyClients? clients,
    this.initiallyExpanded = true,
  }) : clients =
           clients ?? const GeneratedCoreProxyClients(ProxyCoreRuntimeBridge());

  final GeneratedCoreProxyClients clients;
  final bool initiallyExpanded;

  @override
  State<TtsProviderSection> createState() => _TtsProviderSectionState();
}

class _TtsProviderSectionState extends State<TtsProviderSection> {
  Future<_TtsSectionData>? _future;
  String _currentTtsConfigId = '';

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    setState(() {
      _future = _loadData();
    });
  }

  Future<_TtsSectionData> _loadData() async {
    unawaited(
      ProviderCustomIconStore.instance.ensureLoaded(
        runtimeStorage: widget.clients.repositoryRuntimeStorageRepository,
      ),
    );
    final manager = widget.clients.preferencesTtsConfigManager;
    final configs = await manager.getAllTtsConfigs();
    final currentConfigId = await manager.getCurrentTtsConfigId();
    final providerCatalogEntries = await manager.getProviderCatalogEntries();
    if (providerCatalogEntries.isEmpty) {
      throw StateError('TTS provider catalog is empty');
    }
    _currentTtsConfigId = currentConfigId;
    return _TtsSectionData(
      configs: configs,
      providerCatalogEntries: providerCatalogEntries,
    );
  }

  Future<void> _createProviderConfig(
    List<core_proxy.TtsProviderCatalogEntry> providerCatalogEntries,
  ) async {
    final edited = await _TtsConfigPage.show(
      context: context,
      providerCatalogEntries: providerCatalogEntries,
      loadAiProviders:
          widget.clients.preferencesModelConfigManager.getProviderProfiles,
    );
    if (edited == null || !mounted) {
      return;
    }
    try {
      final manager = widget.clients.preferencesTtsConfigManager;
      if (edited.id.isEmpty) {
        await manager.createTtsConfig(config: edited);
      } else {
        await manager.updateTtsConfig(config: edited);
      }
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('添加 TTS 供应商失败：$error')));
      return;
    }
    _reload();
  }

  Future<void> _openProvider(
    _TtsProviderGroup group,
    _TtsSectionData data,
  ) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => _TtsProviderDetailPage(
          clients: widget.clients,
          groupKey: group.key,
          title: group.title,
          providerCatalogEntries: data.providerCatalogEntries,
        ),
      ),
    );
    if (mounted) {
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_TtsSectionData>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const _VoiceSectionLoading();
        }
        if (snapshot.hasError) {
          return _VoiceSectionError(
            title: '语音合成配置加载失败',
            message: '${snapshot.error}',
            onRetry: _reload,
          );
        }
        final data = snapshot.data!;
        final groups = _ttsProviderGroups(data.configs);
        return _VoiceSectionBlock(
          label: '语音合成',
          first: true,
          emptyTitle: '还没有语音合成供应商',
          rows: <Widget>[
            for (final group in groups)
              _VoiceRow(
                title: group.title,
                subtitle: _ttsGroupSubtitle(group, _currentTtsConfigId),
                isCurrent: _ttsGroupIsCurrent(group, _currentTtsConfigId),
                onTap: () => _openProvider(group, data),
              ),
          ],
          addLabel: '添加供应商',
          addTooltip: '添加 TTS 供应商',
          onAdd: () => _createProviderConfig(data.providerCatalogEntries),
        );
      },
    );
  }
}

/// List of STT providers inside the speech settings page.
class SttProviderSection extends StatefulWidget {
  const SttProviderSection({
    super.key,
    GeneratedCoreProxyClients? clients,
    this.initiallyExpanded = true,
  }) : clients =
           clients ?? const GeneratedCoreProxyClients(ProxyCoreRuntimeBridge());

  final GeneratedCoreProxyClients clients;
  final bool initiallyExpanded;

  @override
  State<SttProviderSection> createState() => _SttProviderSectionState();
}

class _SttProviderSectionState extends State<SttProviderSection> {
  Future<_SttSectionData>? _future;
  String? _currentSttConfigId;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    setState(() {
      _future = _loadData();
    });
  }

  Future<_SttSectionData> _loadData() async {
    unawaited(
      ProviderCustomIconStore.instance.ensureLoaded(
        runtimeStorage: widget.clients.repositoryRuntimeStorageRepository,
      ),
    );
    final sttManager = widget.clients.preferencesSttConfigManager;
    final sttConfigs = await sttManager.getAllSttConfigs();
    final currentSttConfigId = await sttManager.getSelectedSttConfigId();
    final sttProviderCatalogEntries = await sttManager
        .getProviderCatalogEntries();
    if (sttProviderCatalogEntries.isEmpty) {
      throw StateError('STT provider catalog is empty');
    }
    _currentSttConfigId = currentSttConfigId;
    return _SttSectionData(
      sttConfigs: sttConfigs,
      currentSttConfigId: currentSttConfigId,
      sttProviderCatalogEntries: sttProviderCatalogEntries,
    );
  }

  /// Selects the global STT provider configuration.
  Future<void> _setCurrentSttConfigId(String id) async {
    await _runSttOperation(() async {
      await widget.clients.preferencesSttConfigManager.setCurrentSttConfigId(
        id: id,
      );
      _reload();
    });
  }

  /// Creates or updates one STT provider configuration.
  Future<void> _saveSttConfig(core_proxy.SttConfig config) async {
    await _runSttOperation(() async {
      final manager = widget.clients.preferencesSttConfigManager;
      if (config.id.isEmpty) {
        await manager.createSttConfig(config: config);
      } else {
        await manager.updateSttConfig(config: config);
      }
      _reload();
    });
  }

  /// Opens the STT provider creation dialog.
  Future<void> _createSttProviderConfig(
    List<core_proxy.SttProviderCatalogEntry> providerCatalogEntries,
  ) async {
    final result = await _SttConfigPage.show(
      context: context,
      config: null,
      providerCatalogEntries: providerCatalogEntries,
      loadModels: (providerTypeId) => widget.clients.preferencesSttConfigManager
          .getAvailableSttModels(providerTypeId: providerTypeId),
      loadAiProviders:
          widget.clients.preferencesModelConfigManager.getProviderProfiles,
    );
    if (result case _SttConfigSaved(:final config)) {
      await _saveSttConfig(config);
    }
  }

  /// Opens the STT provider editor for one persisted configuration.
  Future<void> _editSttProviderConfig(
    core_proxy.SttConfig config,
    List<core_proxy.SttProviderCatalogEntry> providerCatalogEntries,
  ) async {
    final result = await _SttConfigPage.show(
      context: context,
      config: config,
      providerCatalogEntries: providerCatalogEntries,
      loadModels: (providerTypeId) => widget.clients.preferencesSttConfigManager
          .getAvailableSttModels(providerTypeId: providerTypeId),
      loadAiProviders:
          widget.clients.preferencesModelConfigManager.getProviderProfiles,
    );
    switch (result) {
      case null:
        return;
      case _SttConfigSaved(:final config):
        await _saveSttConfig(config);
      case _SttConfigRemoved():
        await _deleteSttProviderConfig(config, _currentSttConfigId);
    }
  }

  /// Confirms and deletes one inactive STT provider configuration.
  Future<void> _deleteSttProviderConfig(
    core_proxy.SttConfig config,
    String? currentConfigId,
  ) async {
    if (config.id == currentConfigId) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('当前正在使用的 STT 配置不能删除')));
      return;
    }
    final confirmed = await showOperitDialog<bool>(
      context: context,
      builder: (context) => OperitConfirmDialog(
        title: '删除 STT 供应商',
        message: '删除“${config.name}”及其识别配置？',
        confirmLabel: '删除',
        cancelLabel: '取消',
        destructive: true,
        confirmValue: true,
        cancelValue: false,
      ),
    );
    if (confirmed != true) {
      return;
    }
    await _runSttOperation(() async {
      await widget.clients.preferencesSttConfigManager.deleteSttConfig(
        id: config.id,
      );
      _reload();
    });
  }

  /// Runs one STT mutation and reports its exact runtime error.
  Future<void> _runSttOperation(Future<void> Function() operation) async {
    try {
      await operation();
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('STT 操作失败：$error')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_SttSectionData>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const _VoiceSectionLoading();
        }
        if (snapshot.hasError) {
          return _VoiceSectionError(
            title: '语音识别配置加载失败',
            message: '${snapshot.error}',
            onRetry: _reload,
          );
        }
        final data = snapshot.data!;
        return _VoiceSectionBlock(
          label: '语音识别',
          emptyTitle: '还没有语音识别供应商',
          rows: <Widget>[
            for (final config in data.sttConfigs)
              _VoiceRow(
                title: config.name,
                subtitle: _sttRowSubtitle(
                  config,
                  data.sttProviderCatalogEntries,
                ),
                isCurrent: config.id == data.currentSttConfigId,
                trailing: config.id == data.currentSttConfigId
                    ? null
                    : _VoiceTextAction(
                        label: '设为当前',
                        onTap: () => _setCurrentSttConfigId(config.id),
                      ),
                onTap: () => _editSttProviderConfig(
                  config,
                  data.sttProviderCatalogEntries,
                ),
              ),
          ],
          addLabel: '添加供应商',
          addTooltip: '添加 STT 供应商',
          onAdd: () => _createSttProviderConfig(data.sttProviderCatalogEntries),
        );
      },
    );
  }
}

/// Standalone panel displaying both TTS and STT settings.
class TtsSettingsPanel extends StatelessWidget {
  const TtsSettingsPanel({super.key, GeneratedCoreProxyClients? clients})
    : clients =
          clients ?? const GeneratedCoreProxyClients(ProxyCoreRuntimeBridge());

  final GeneratedCoreProxyClients clients;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: <Widget>[
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: ModelAiMetrics.maxContentWidth,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                TtsProviderSection(clients: clients),
                SttProviderSection(clients: clients),
                const SizedBox(height: 18),
                const _VoiceFootNote('右侧标「当前」的是正在使用的配置；试听只播放一句示例语音，不会保存任何内容。'),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
