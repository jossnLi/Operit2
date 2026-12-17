// ignore_for_file: file_names

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:operit_ui/operit_ui.dart';

import '../../../../core/bridge/ProxyCoreRuntimeBridge.dart';
import '../../../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../../../core/proxy/generated/CoreProxyModels.g.dart' as core_proxy;
import '../../../../core/runtime/RuntimeBootstrapManager.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../theme/OperitGlassSurface.dart';
import '../../../theme/OperitTheme.dart';
import '../../../theme/OperitThemeAssets.dart';

class UserProfileSummaryTile extends StatefulWidget {
  const UserProfileSummaryTile({
    super.key,
    required this.selected,
    required this.revision,
    required this.onTap,
  });

  final bool selected;
  final int revision;
  final VoidCallback onTap;

  /// Creates state that observes identity metadata and GitHub account status.
  @override
  State<UserProfileSummaryTile> createState() => _UserProfileSummaryTileState();
}

class _UserProfileSummaryTileState extends State<UserProfileSummaryTile> {
  final GeneratedCoreProxyClients _clients = const GeneratedCoreProxyClients(
    ProxyCoreRuntimeBridge(),
  );

  bool _loadingGitHub = true;
  bool _loggedIn = false;
  core_proxy.CoreDataPreferencesGitHubAuthPreferencesGitHubUser? _githubUser;
  Object? _githubError;

  /// Starts identity observation and loads the current GitHub session.
  @override
  void initState() {
    super.initState();
    RuntimeBootstrapManager.instance.addListener(_handleIdentityChanged);
    unawaited(_loadGitHubState());
  }

  /// Reloads GitHub state after the profile page reports a mutation.
  @override
  void didUpdateWidget(covariant UserProfileSummaryTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision != widget.revision) {
      unawaited(_loadGitHubState());
    }
  }

  /// Stops observing bootstrap identity metadata.
  @override
  void dispose() {
    RuntimeBootstrapManager.instance.removeListener(_handleIdentityChanged);
    super.dispose();
  }

  /// Builds the compact profile entry shown above all settings categories.
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final palette = OperitPalette.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final identity = RuntimeBootstrapManager.instance.activeIdentity;
    final profileName = runtimeIdentityDisplayName(identity, l10n);
    final avatarUri = OperitTheme.of(
      context,
    ).themePreferenceSnapshot.customUserAvatarUri;
    final foreground = widget.selected
        ? colorScheme.primary
        : colorScheme.onSurface;
    final background = widget.selected
        ? colorScheme.primaryContainer.withValues(alpha: 0.7)
        : palette.surface;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: OperitGlassSurface(
        color: background,
        layer: OperitGlassSurfaceLayer.control,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.line),
        material: true,
        child: InkWell(
          onTap: widget.onTap,
          child: SizedBox(
            height: 68,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(13, 0, 14, 0),
              child: Row(
                children: <Widget>[
                  UserProfileAvatar(
                    storagePath: avatarUri,
                    size: 44,
                    fallbackLabel: profileName,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          profileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                fontSize: 14.5,
                                color: foreground,
                                fontWeight: FontWeight.w600,
                                height: 1.2,
                              ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          _githubStatus(l10n),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                fontSize: 11.5,
                                color: colorScheme.onSurfaceVariant.withValues(
                                  alpha: 0.85,
                                ),
                                height: 1.2,
                              ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    OperitIcons.chevron_right_rounded,
                    color: colorScheme.onSurfaceVariant.withValues(alpha: 0.45),
                    size: 18,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Rebuilds the summary after an identity is created or renamed.
  void _handleIdentityChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  /// Loads the exact GitHub session status from Core preferences.
  Future<void> _loadGitHubState() async {
    if (mounted) {
      setState(() {
        _loadingGitHub = true;
        _githubError = null;
      });
    }
    try {
      final auth = _clients.preferencesGitHubAuthPreferences;
      var loggedIn = await auth.isLoggedIn();
      final user = await auth.getCurrentUserInfo();
      if (loggedIn && user == null) {
        // An interrupted legacy login can leave a session without its profile.
        // Clear it so the summary falls back to the logged-out state.
        await auth.logout();
        loggedIn = false;
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _loggedIn = loggedIn;
        _githubUser = user;
        _loadingGitHub = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _githubError = error;
        _loadingGitHub = false;
      });
    }
  }

  /// Formats the GitHub status displayed below the profile name.
  String _githubStatus(AppLocalizations l10n) {
    if (_loadingGitHub) {
      return l10n.settingsUserProfileGitHubLoading;
    }
    final error = _githubError;
    if (error != null) {
      return l10n.settingsUserProfileGitHubStatusError(error.toString());
    }
    if (!_loggedIn) {
      return l10n.settingsUserProfileNotLoggedIn;
    }
    return l10n.settingsUserProfileGitHubAccount(_githubUser!.login);
  }
}

class UserProfileAvatar extends StatelessWidget {
  const UserProfileAvatar({
    super.key,
    required this.storagePath,
    required this.size,
    this.fallbackLabel,
  });

  final String? storagePath;
  final double size;

  /// Letter rendered when no custom avatar is configured.
  final String? fallbackLabel;

  /// Builds either the configured user image or an empty profile placeholder.
  @override
  Widget build(BuildContext context) {
    final normalizedPath = storagePath?.trim();
    final colorScheme = Theme.of(context).colorScheme;
    final hasImage = normalizedPath != null && normalizedPath.isNotEmpty;
    final initial = _initialLetter(fallbackLabel);
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: hasImage
            ? colorScheme.surfaceContainerHighest
            : colorScheme.onSurface,
      ),
      child: hasImage
          ? ThemeAssetImage(storagePath: normalizedPath, fit: BoxFit.cover)
          : initial != null
          ? Center(
              child: Text(
                initial,
                style: TextStyle(
                  fontSize: size * 0.38,
                  fontWeight: FontWeight.w600,
                  color: colorScheme.surface,
                  height: 1,
                ),
              ),
            )
          : Icon(
              OperitIcons.person_outline_rounded,
              size: size * 0.54,
              color: colorScheme.onSurfaceVariant,
            ),
    );
  }

  /// Takes the first grapheme of the profile name for the placeholder avatar.
  String? _initialLetter(String? label) {
    final trimmed = label?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return null;
    }
    return trimmed.substring(0, 1).toUpperCase();
  }
}

/// Returns the configured identity name or the localized unconfigured label.
String runtimeIdentityDisplayName(
  RuntimeIdentity identity,
  AppLocalizations l10n,
) {
  final name = identity.name.trim();
  return name.isEmpty ? l10n.settingsUserProfileUnnamed : name;
}
