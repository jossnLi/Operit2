// ignore_for_file: file_names

import 'package:flutter/material.dart';

import '../../../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../../../l10n/generated/app_localizations.dart';
import 'package:operit2/ui/common/icons/operit_icons.dart';
import 'TerminalProfilesSettings.dart';

/// Hosts the terminal profile list on its own route so the workspace page can
/// keep one quiet row instead of a wall of nested cards.
class TerminalProfilesPage extends StatelessWidget {
  const TerminalProfilesPage({super.key, required this.clients});

  final GeneratedCoreProxyClients clients;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        leadingWidth: 44,
        titleSpacing: 0,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(OperitIcons.chevron_left_rounded),
        ),
        title: Text(
          l10n.terminalProfilesTitle,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: <Widget>[TerminalProfilesSettings(clients: clients)],
        ),
      ),
    );
  }
}
