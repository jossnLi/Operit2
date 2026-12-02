// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../l10n/generated/app_localizations.dart';
import '../runtime/RuntimeSettingsPanel.dart';

import 'package:operit2/ui/common/icons/operit_icons.dart';
import 'package:operit_ui/operit_ui.dart' show OperitPalette;

class AccessLinksSettingsPanel extends StatelessWidget {
  const AccessLinksSettingsPanel({super.key, required this.onOpenProfile});

  final VoidCallback onOpenProfile;

  /// Builds the combined device-space and browser-access settings page.
  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      children: <Widget>[
        RuntimeSettingsPanel(embedded: true, onOpenProfile: onOpenProfile),
        const SizedBox(height: 2),
        _buildWebEntry(context),
      ],
    );
  }

  /// 打开在线网页应用，不启动本地 Web Access server，也不携带 token。
  Widget _buildWebEntry(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final palette = OperitPalette.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () async {
        final uri = Uri.https('web.operit.app', '/');
        try {
          if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
            return;
          }
        } catch (_) {
          // 无可用浏览器时保留可复制的网页地址；不启动本地替代服务。
        }
        if (!context.mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: SelectableText(uri.toString())));
      },
      child: SizedBox(
        height: 46,
        child: Row(
          children: <Widget>[
            Icon(
              OperitIcons.open_in_browser_outlined,
              size: 18,
              color: palette.ink3,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'web.operit.app',
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.25,
                  color: palette.ink,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              l10n.openInBrowser,
              style: TextStyle(fontSize: 11.5, color: palette.ink3),
            ),
            const SizedBox(width: 6),
            Icon(
              OperitIcons.chevron_right_rounded,
              size: 16,
              color: palette.ink3,
            ),
          ],
        ),
      ),
    );
  }
}
