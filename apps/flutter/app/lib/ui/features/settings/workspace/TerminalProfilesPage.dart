// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:operit2/ui/common/icons/operit_icons.dart';
import 'package:operit2/ui/theme/OperitPageSurface.dart';

import '../../../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../../../l10n/generated/app_localizations.dart';
import 'TerminalProfilesSettings.dart';

/// Hosts the terminal profile list on its own route so the workspace page can
/// keep one quiet row instead of a wall of nested cards.
class TerminalProfilesPage extends StatefulWidget {
  const TerminalProfilesPage({super.key, required this.clients});

  final GeneratedCoreProxyClients clients;

  @override
  State<TerminalProfilesPage> createState() => _TerminalProfilesPageState();
}

class _TerminalProfilesPageState extends State<TerminalProfilesPage> {
  final GlobalKey<TerminalProfilesSettingsState> _settingsKey =
      GlobalKey<TerminalProfilesSettingsState>();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return OperitPageSurface.backdrop(
      context,
      Scaffold(
        backgroundColor: OperitPageSurface.fill(context),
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
          actions: <Widget>[
            IconButton(
              tooltip: l10n.terminalProfileAdd,
              onPressed: () => _settingsKey.currentState?.addProfile(),
              icon: const Icon(OperitIcons.add_rounded, size: 22),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: SafeArea(
          top: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
            children: <Widget>[
              TerminalProfilesSettings(
                key: _settingsKey,
                clients: widget.clients,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
