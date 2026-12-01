// ignore_for_file: file_names

import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../../../../core/bridge/ProxyCoreRuntimeBridge.dart';
import '../../../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../../../core/proxy/generated/CoreProxyModels.g.dart' as core_proxy;
import '../../../../core/runtime/RuntimeBootstrapManager.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../common/components/OperitDialog.dart';
import '../../../components/forms/OperitFieldRow.dart';
import '../../../theme/OperitGlassSurface.dart';
import '../../../theme/OperitInputDecoration.dart';
import '../../../theme/OperitTheme.dart';
import '../../../theme/OperitSurfaceScrim.dart';
import '../../../theme/OperitThemeAssets.dart';
import '../../packages/screens/GitHubOAuthLoginDialog.dart';
import 'UserProfileSummaryTile.dart';

import 'package:operit2/ui/common/icons/operit_icons.dart';

class UserProfileSettingsPanel extends StatefulWidget {
  const UserProfileSettingsPanel({super.key, this.onProfileChanged});

  final VoidCallback? onProfileChanged;

  /// Creates the profile editor state for the active runtime identity.
  @override
  State<UserProfileSettingsPanel> createState() =>
      _UserProfileSettingsPanelState();
}

class _UserProfileSettingsPanelState extends State<UserProfileSettingsPanel> {
  final GeneratedCoreProxyClients _clients = const GeneratedCoreProxyClients(
    ProxyCoreRuntimeBridge(),
  );

  bool _loadingGitHub = true;
  bool _loggedIn = false;
  core_proxy.CoreDataPreferencesGitHubAuthPreferencesGitHubUser? _githubUser;
  Object? _githubError;

  /// Starts observing identity changes and loads the GitHub account state.
  @override
  void initState() {
    super.initState();
    RuntimeBootstrapManager.instance.addListener(_handleIdentityChanged);
    unawaited(_loadGitHubState());
  }

  /// Stops observing identity changes when the profile page is removed.
  @override
  void dispose() {
    RuntimeBootstrapManager.instance.removeListener(_handleIdentityChanged);
    super.dispose();
  }

  /// Builds the standalone profile, identity, and GitHub settings page.
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final manager = RuntimeBootstrapManager.instance;
    final activeIdentity = manager.activeIdentity;
    final avatarUri = OperitTheme.of(
      context,
    ).themePreferenceSnapshot.customUserAvatarUri;
    final hasAvatar = avatarUri != null && avatarUri.trim().isNotEmpty;
    final identities = manager.identities;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: <Widget>[
        _ProfileHero(
          avatarUri: avatarUri,
          name: runtimeIdentityDisplayName(activeIdentity, l10n),
          meta: _profileMeta(l10n),
          editLabel: l10n.settingsUserProfileEditName,
          onEdit: () => _renameIdentity(activeIdentity),
        ),
        const SizedBox(height: 14),
        _ProfileGroup(
          label: l10n.settingsUserProfileOverview,
          children: <Widget>[
            _ProfileRow(
              title: l10n.settingsUserProfileAvatar,
              value: hasAvatar
                  ? l10n.settingsAppearanceAvatarCustom
                  : l10n.settingsAppearanceAvatarDefault,
              action: hasAvatar
                  ? _ProfileTextAction(
                      label: l10n.settingsUserProfileClearAvatar,
                      onTap: _clearAvatar,
                    )
                  : null,
              showChevron: true,
              onTap: _chooseAvatar,
            ),
            _ProfileRow(
              title: l10n.settingsUserProfileName,
              value: runtimeIdentityDisplayName(activeIdentity, l10n),
              showChevron: true,
              onTap: () => _renameIdentity(activeIdentity),
              last: true,
            ),
          ],
        ),
        const SizedBox(height: 16),
        _ProfileGroup(
          label: l10n.settingsUserProfileIdentities,
          children: <Widget>[
            for (var index = 0; index < identities.length; index++)
              _identityRow(
                l10n: l10n,
                identity: identities[index],
                activeIdentityId: activeIdentity.id,
              ),
            _ProfileRow(
              title: l10n.runtimeIdentityCreate,
              leading: const SizedBox(
                width: 17,
                height: 17,
                child: Icon(OperitIcons.add_rounded, size: 16),
              ),
              onTap: _createIdentity,
              last: true,
            ),
          ],
        ),
        const SizedBox(height: 16),
        _ProfileGroup(
          label: l10n.settingsUserProfileGitHub,
          children: <Widget>[_buildGitHubRow(l10n)],
        ),
      ],
    );
  }

  /// Builds one selectable runtime identity row.
  Widget _identityRow({
    required AppLocalizations l10n,
    required RuntimeIdentity identity,
    required String activeIdentityId,
  }) {
    final current = identity.id == activeIdentityId;
    return _ProfileRow(
      title: runtimeIdentityDisplayName(identity, l10n),
      leading: _IdentityTick(current: current),
      value: current ? l10n.runtimeIdentityCurrent : null,
      action: current
          ? null
          : IconButton(
              tooltip: l10n.runtimeIdentityRename,
              onPressed: () => _renameIdentity(identity),
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints.tightFor(width: 30, height: 30),
              padding: EdgeInsets.zero,
              iconSize: 18,
              icon: const Icon(OperitIcons.edit_outlined),
            ),
      showChevron: !current,
      onTap: current ? null : () => _switchIdentity(identity),
    );
  }

  /// Builds the GitHub account row for the loading, failed, and idle states.
  Widget _buildGitHubRow(AppLocalizations l10n) {
    if (_loadingGitHub) {
      return _ProfileRow(
        title: l10n.settingsUserProfileGitHub,
        value: l10n.settingsUserProfileGitHubLoading,
        last: true,
      );
    }
    final error = _githubError;
    if (error != null) {
      return _ProfileRow(
        title: l10n.settingsUserProfileGitHub,
        subtitle: l10n.settingsUserProfileGitHubStatusError(error.toString()),
        action: _ProfileTextAction(
          label: l10n.settingsUserProfileLogin,
          onTap: _loadGitHubState,
        ),
        last: true,
      );
    }
    return _ProfileRow(
      title: _loggedIn
          ? _githubDisplayName(_githubUser!)
          : l10n.settingsUserProfileNotLoggedIn,
      subtitle: _loggedIn
          ? '@${_githubUser!.login}'
          : l10n.settingsUserProfileGitHubDescription,
      leading: _GitHubMark(
        avatarUrl: _loggedIn ? _githubUser!.avatarUrl : null,
        active: _loggedIn,
      ),
      action: _ProfilePillButton(
        label: _loggedIn
            ? l10n.settingsUserProfileLogout
            : l10n.settingsUserProfileLogin,
        filled: !_loggedIn,
        onTap: _loggedIn ? _logoutGitHub : _loginGitHub,
      ),
      last: true,
    );
  }

  /// Summarises the active identity and GitHub state under the name.
  String _profileMeta(AppLocalizations l10n) {
    final identity = runtimeIdentityDisplayName(
      RuntimeBootstrapManager.instance.activeIdentity,
      l10n,
    );
    final String github;
    if (_loadingGitHub) {
      github = l10n.settingsUserProfileGitHubLoading;
    } else if (_githubError != null) {
      github = l10n.settingsUserProfileNotLoggedIn;
    } else if (_loggedIn) {
      github = l10n.settingsUserProfileGitHubAccount(_githubUser!.login);
    } else {
      github = l10n.settingsUserProfileNotLoggedIn;
    }
    return '$identity · $github';
  }

  /// Rebuilds the identity list after bootstrap metadata changes.
  void _handleIdentityChanged() {
    if (mounted) {
      setState(() {});
    }
    widget.onProfileChanged?.call();
  }

  /// Selects and persists a new globally configured user avatar.
  Future<void> _chooseAvatar() async {
    try {
      const images = XTypeGroup(
        label: 'image',
        extensions: <String>['jpg', 'jpeg', 'png', 'webp', 'bmp', 'gif'],
      );
      final file = await openFile(acceptedTypeGroups: <XTypeGroup>[images]);
      if (file == null) {
        return;
      }
      final imported = await ThemeAssetStore().importFile(file);
      if (!mounted) {
        return;
      }
      await OperitTheme.of(context).saveActiveThemeUserAvatarSettings(
        customUserAvatarUri: imported.storagePath,
      );
      widget.onProfileChanged?.call();
    } catch (error, stackTrace) {
      _showError(error, stackTrace);
    }
  }

  /// Clears the configured user avatar while preserving other theme settings.
  Future<void> _clearAvatar() async {
    try {
      await OperitTheme.of(
        context,
      ).saveActiveThemeUserAvatarSettings(customUserAvatarUri: '');
      widget.onProfileChanged?.call();
    } catch (error, stackTrace) {
      _showError(error, stackTrace);
    }
  }

  /// Creates a new isolated identity with an optional display name.
  Future<void> _createIdentity() async {
    final l10n = AppLocalizations.of(context)!;
    final name = await _IdentityNameDialog.show(
      context: context,
      title: l10n.runtimeIdentityCreateTitle,
      label: l10n.runtimeIdentityName,
      initialName: '',
    );
    if (name == null) {
      return;
    }
    try {
      await RuntimeBootstrapManager.instance.createIdentity(name);
    } catch (error, stackTrace) {
      _showError(error, stackTrace);
    }
  }

  /// Renames one identity without moving its isolated storage directories.
  Future<void> _renameIdentity(RuntimeIdentity identity) async {
    final l10n = AppLocalizations.of(context)!;
    final name = await _IdentityNameDialog.show(
      context: context,
      title: l10n.runtimeIdentityRenameTitle,
      label: l10n.runtimeIdentityName,
      initialName: identity.name,
    );
    if (name == null || name == identity.name) {
      return;
    }
    try {
      final manager = RuntimeBootstrapManager.instance;
      final renamingActiveIdentity = identity.id == manager.activeIdentity.id;
      await manager.renameIdentity(identity.id, name);
      if (renamingActiveIdentity) {
        await _clients.server.runtimeRemoteLinkService
            .updateCurrentDeviceUserName(userName: name);
      }
    } catch (error, stackTrace) {
      _showError(error, stackTrace);
    }
  }

  /// Confirms and activates another identity through the bootstrap manager.
  Future<void> _switchIdentity(RuntimeIdentity identity) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showOperitDialog<bool>(
      context: context,
      useRootNavigator: true,
      builder: (context) => OperitConfirmDialog(
        title: l10n.runtimeIdentitySwitchTitle(
          runtimeIdentityDisplayName(identity, l10n),
        ),
        message: l10n.runtimeIdentitySwitchDescription,
        confirmLabel: l10n.runtimeIdentitySwitchConfirm,
        cancelLabel: MaterialLocalizations.of(context).cancelButtonLabel,
        confirmValue: true,
        cancelValue: false,
      ),
    );
    if (confirmed != true) {
      return;
    }
    try {
      await RuntimeBootstrapManager.instance.switchIdentity(identity.id);
    } catch (error, stackTrace) {
      _showError(error, stackTrace);
    }
  }

  /// Opens the shared GitHub OAuth browser-choice flow for this identity.
  void _loginGitHub() {
    unawaited(
      showGitHubOAuthLoginDialog(
        context: context,
        clients: _clients,
        onLoginCompleted: _handleGitHubLoginCompleted,
      ),
    );
  }

  /// Reloads account state after GitHub OAuth completes successfully.
  Future<void> _handleGitHubLoginCompleted() async {
    await _loadGitHubState();
    widget.onProfileChanged?.call();
  }

  /// Clears the GitHub authentication session for the active identity.
  Future<void> _logoutGitHub() async {
    try {
      await _clients.preferencesGitHubAuthPreferences.logout();
      await _loadGitHubState();
      widget.onProfileChanged?.call();
    } catch (error, stackTrace) {
      _showError(error, stackTrace);
    }
  }

  /// Loads the exact GitHub login state and saved user profile from Core.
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
        // Clear it so this page recovers instead of trapping the user in an
        // unrecoverable error state.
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

  /// Logs one profile action failure and exposes its actual message to the user.
  void _showError(Object error, StackTrace stackTrace) {
    debugPrint('User profile action failed: $error\n$stackTrace');
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error.toString()),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

/// Builds the compact action button style used by profile settings rows.
class _ProfileHero extends StatelessWidget {
  const _ProfileHero({
    required this.avatarUri,
    required this.name,
    required this.meta,
    required this.editLabel,
    required this.onEdit,
  });

  final String? avatarUri;
  final String name;
  final String meta;
  final String editLabel;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 10, 2, 2),
      child: Row(
        children: <Widget>[
          UserProfileAvatar(storagePath: avatarUri, size: 64),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  meta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: colorScheme.onSurfaceVariant.withValues(alpha: 0.86),
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onEdit,
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              minimumSize: const Size(0, 30),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              foregroundColor: colorScheme.onSurfaceVariant,
            ),
            child: Text(editLabel, style: const TextStyle(fontSize: 12.5)),
          ),
        ],
      ),
    );
  }
}

/// One labelled block of rows on the quiet frosted surface.
class _ProfileGroup extends StatelessWidget {
  const _ProfileGroup({required this.label, required this.children});

  final String label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final overWallpaper = OperitSurfaceScrim.isActive(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.2,
              color: colorScheme.onSurfaceVariant.withValues(alpha: 0.66),
            ),
          ),
        ),
        OperitGlassSurface(
          color: overWallpaper
              ? colorScheme.surface.withValues(alpha: 0.66)
              : colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: OperitSurfaceScrim.panelBorder(context)),
          layer: OperitGlassSurfaceLayer.card,
          clip: true,
          child: Material(
            type: MaterialType.transparency,
            child: Column(mainAxisSize: MainAxisSize.min, children: children),
          ),
        ),
      ],
    );
  }
}

/// A 45dp settings row: label, quiet value, and one trailing affordance.
class _ProfileRow extends StatelessWidget {
  const _ProfileRow({
    required this.title,
    this.value,
    this.subtitle,
    this.leading,
    this.action,
    this.onTap,
    this.showChevron = false,
    this.last = false,
  });

  final String title;
  final String? value;
  final String? subtitle;
  final Widget? leading;
  final Widget? action;
  final VoidCallback? onTap;
  final bool showChevron;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final secondary = colorScheme.onSurfaceVariant.withValues(alpha: 0.62);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: last
            ? null
            : Border(
                bottom: BorderSide(
                  color: colorScheme.outlineVariant.withValues(alpha: 0.35),
                ),
              ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: subtitle == null ? 45 : 56,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: <Widget>[
                  if (leading != null) ...<Widget>[
                    leading!,
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: colorScheme.onSurface,
                          ),
                        ),
                        if (subtitle != null) ...<Widget>[
                          const SizedBox(height: 2),
                          Text(
                            subtitle!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11.5, color: secondary),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (value != null && value!.isNotEmpty) ...<Widget>[
                    const SizedBox(width: 10),
                    // Natural width, capped: the value keeps its own size and
                    // the row stays flush right. A Flexible here used to split
                    // the free space with the title and left the trailing
                    // cluster floating in the middle of the card.
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 168),
                      child: Text(
                        value!,
                        maxLines: 1,
                        textAlign: TextAlign.right,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, color: secondary),
                      ),
                    ),
                  ],
                  if (action != null) ...<Widget>[
                    const SizedBox(width: 8),
                    action!,
                  ],
                  if (showChevron) ...<Widget>[
                    const SizedBox(width: 4),
                    Icon(
                      OperitIcons.chevron_right_rounded,
                      size: 16,
                      color: colorScheme.onSurfaceVariant.withValues(
                        alpha: 0.45,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The filled dot that marks the active runtime identity.
class _IdentityTick extends StatelessWidget {
  const _IdentityTick({required this.current});

  final bool current;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final border = current
        ? colorScheme.onSurface
        : colorScheme.outlineVariant.withValues(alpha: 0.9);
    return Container(
      width: 17,
      height: 17,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: current ? colorScheme.onSurface : Colors.transparent,
        border: Border.all(color: border, width: 1.3),
      ),
      child: current
          ? Center(
              child: Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colorScheme.surface,
                ),
              ),
            )
          : null,
    );
  }
}

/// The GitHub mark for the account row, falling back to a quiet GH tile.
class _GitHubMark extends StatelessWidget {
  const _GitHubMark({this.avatarUrl, this.active = false});

  final String? avatarUrl;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final url = avatarUrl;
    if (active && url != null && url.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: Image.network(
          url,
          width: 30,
          height: 30,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => _tile(context),
        ),
      );
    }
    return _tile(context);
  }

  Widget _tile(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      width: 30,
      height: 30,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: active
            ? colorScheme.onSurface
            : colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Text(
        'GH',
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
          color: active
              ? colorScheme.surface
              : colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
        ),
      ),
    );
  }
}

/// The compact pill used for log in and log out.
class _ProfilePillButton extends StatelessWidget {
  const _ProfilePillButton({
    required this.label,
    required this.onTap,
    this.filled = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: onTap,
        child: Container(
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: filled ? colorScheme.onSurface : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            border: filled
                ? null
                : Border.all(
                    color: colorScheme.outlineVariant.withValues(alpha: 0.9),
                  ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: filled ? FontWeight.w600 : FontWeight.w500,
              color: filled
                  ? colorScheme.surface
                  : colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

/// A bare text affordance used inside a row, such as clearing the avatar.
class _ProfileTextAction extends StatelessWidget {
  const _ProfileTextAction({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class _IdentityNameDialog extends StatefulWidget {
  const _IdentityNameDialog({
    required this.title,
    required this.label,
    required this.initialName,
  });

  final String title;
  final String label;
  final String initialName;

  /// Opens the optional identity display-name editor.
  static Future<String?> show({
    required BuildContext context,
    required String title,
    required String label,
    required String initialName,
  }) {
    return showOperitDialog<String>(
      context: context,
      useRootNavigator: true,
      builder: (context) => _IdentityNameDialog(
        title: title,
        label: label,
        initialName: initialName,
      ),
    );
  }

  /// Creates state that owns the dialog text controller.
  @override
  State<_IdentityNameDialog> createState() => _IdentityNameDialogState();
}

class _IdentityNameDialogState extends State<_IdentityNameDialog> {
  late final TextEditingController _controller;

  /// Initializes the editor with the current optional display name.
  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  /// Disposes the dialog-owned text controller.
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Closes the dialog with the normalized optional display name.
  void _submit() {
    Navigator.of(context).pop(_controller.text.trim());
  }

  /// Builds the optional profile-name editor dialog.
  @override
  Widget build(BuildContext context) {
    return OperitDialogScaffold(
      maxWidth: 400,
      title: widget.title,
      contentPadding: const EdgeInsets.fromLTRB(22, 4, 22, 4),
      actionsPadding: const EdgeInsets.fromLTRB(22, 6, 22, 16),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(MaterialLocalizations.of(context).okButtonLabel),
        ),
      ],
      child: OperitFieldRow(
        label: widget.label,
        child: TextField(
          controller: _controller,
          autofocus: true,
          maxLength: 80,
          textInputAction: TextInputAction.done,
          decoration: operitSettingsFieldDecoration(hint: widget.label),
          onSubmitted: (_) => _submit(),
        ),
      ),
    );
  }
}

/// Returns the preferred GitHub account display name.
String _githubDisplayName(
  core_proxy.CoreDataPreferencesGitHubAuthPreferencesGitHubUser user,
) {
  final name = user.name?.trim();
  return name == null || name.isEmpty ? user.login : name;
}
