// ignore_for_file: file_names

import 'package:flutter/material.dart';

import 'package:operit2/ui/common/components/OperitDialog.dart';
import 'package:operit2/ui/theme/OperitSurfaceScrim.dart';

import '../../../../../../../l10n/generated/app_localizations.dart';
import 'package:operit2/ui/common/icons/operit_icons.dart';

/// Bottom sheet that lists every attachment source in one tap.
///
/// The composer used to open a narrow popup anchored to the plus button; on a
/// phone that popup clipped long labels and pushed the sheet off the safe area.
/// This sheet is the mobile-first replacement: a four-column grid for the six
/// material sources, then the package entry on its own row because a skill
/// package is a capability, not a file.
class ChatAttachmentSheet extends StatelessWidget {
  const ChatAttachmentSheet({
    super.key,
    required this.onAttachImage,
    required this.onTakePhoto,
    required this.onAttachFile,
    required this.onAttachScreenContent,
    required this.onAttachNotifications,
    required this.onAttachLocation,
    required this.onAttachPackage,
  });

  final VoidCallback? onAttachImage;
  final VoidCallback? onTakePhoto;
  final VoidCallback? onAttachFile;
  final VoidCallback? onAttachScreenContent;
  final VoidCallback? onAttachNotifications;
  final VoidCallback? onAttachLocation;
  final VoidCallback? onAttachPackage;

  /// Shows the sheet and resolves once it closes.
  static Future<void> show(
    BuildContext context, {
    required VoidCallback? onAttachImage,
    required VoidCallback? onTakePhoto,
    required VoidCallback? onAttachFile,
    required VoidCallback? onAttachScreenContent,
    required VoidCallback? onAttachNotifications,
    required VoidCallback? onAttachLocation,
    required VoidCallback? onAttachPackage,
  }) {
    return showOperitSheet<void>(
      context: context,
      builder: (sheetContext) => ChatAttachmentSheet(
        onAttachImage: onAttachImage,
        onTakePhoto: onTakePhoto,
        onAttachFile: onAttachFile,
        onAttachScreenContent: onAttachScreenContent,
        onAttachNotifications: onAttachNotifications,
        onAttachLocation: onAttachLocation,
        onAttachPackage: onAttachPackage,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    void run(VoidCallback? action) {
      if (action == null) {
        return;
      }
      Navigator.of(context).maybePop();
      action();
    }

    final tiles = <Widget>[
      _AttachmentTile(
        icon: OperitIcons.image_outlined,
        label: l10n.attachmentPhoto,
        onTap: onAttachImage == null ? null : () => run(onAttachImage),
      ),
      _AttachmentTile(
        icon: OperitIcons.photo_camera_outlined,
        label: l10n.attachmentCamera,
        onTap: onTakePhoto == null ? null : () => run(onTakePhoto),
      ),
      _AttachmentTile(
        icon: OperitIcons.folder_open_outlined,
        label: l10n.attachmentFile,
        onTap: onAttachFile == null ? null : () => run(onAttachFile),
      ),
      _AttachmentTile(
        icon: OperitIcons.phone_iphone_rounded,
        label: l10n.attachmentScreenContent,
        onTap: onAttachScreenContent == null
            ? null
            : () => run(onAttachScreenContent),
      ),
      _AttachmentTile(
        icon: OperitIcons.notifications_none_rounded,
        label: l10n.attachmentNotifications,
        onTap: onAttachNotifications == null
            ? null
            : () => run(onAttachNotifications),
      ),
      _AttachmentTile(
        icon: OperitIcons.location_on_outlined,
        label: l10n.attachmentLocation,
        onTap: onAttachLocation == null ? null : () => run(onAttachLocation),
      ),
    ];

    return DecoratedBox(
      decoration: BoxDecoration(
        color: OperitSurfaceScrim.isActive(context)
            ? scheme.surface.withValues(alpha: 0.94)
            : scheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        border: Border(
          top: BorderSide(color: OperitSurfaceScrim.panelBorder(context)),
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Padding(
          padding: EdgeInsets.fromLTRB(18, 8, 18, 14 + bottomInset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 34,
                  height: 4,
                  decoration: BoxDecoration(
                    color: scheme.outlineVariant.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 3),
                child: Text(
                  l10n.addContent,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              GridView.count(
                crossAxisCount: 4,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: 0.86,
                padding: EdgeInsets.zero,
                children: tiles,
              ),
              Divider(
                height: 1,
                thickness: 1,
                color: scheme.outlineVariant.withValues(alpha: 0.35),
              ),
              _AttachmentRow(
                icon: OperitIcons.extension_outlined,
                label: l10n.attachmentSkillPackage,
                onTap: onAttachPackage == null
                    ? null
                    : () => run(onAttachPackage),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AttachmentTile extends StatelessWidget {
  const _AttachmentTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = onTap != null;
    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: InkResponse(
        onTap: onTap,
        radius: 38,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(icon, size: 24, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 7),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                fontSize: 11,
                color: scheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AttachmentRow extends StatelessWidget {
  const _AttachmentRow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Opacity(
        opacity: onTap == null ? 0.4 : 1,
        child: SizedBox(
          height: 46,
          child: Row(
            children: <Widget>[
              SizedBox(
                width: 24,
                child: Icon(icon, size: 21, color: scheme.onSurfaceVariant),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(fontSize: 13.5),
                ),
              ),
              Icon(
                OperitIcons.chevron_right_rounded,
                size: 16,
                color: scheme.outlineVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
