// ignore_for_file: file_names

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../../../core/proxy/generated/CoreProxyModels.g.dart' as core_proxy;
import '../../../../l10n/generated/app_localizations.dart';
import 'CodexLoginCallback.dart';

import 'package:operit2/ui/common/components/OperitDialog.dart';
import 'package:operit2/ui/common/icons/operit_icons.dart';

/// Signs in to ChatGPT Codex through the browser callback or a device code.
Future<core_proxy.CodexLoginResult?> showCodexLoginDialog({
  required BuildContext context,
  required GeneratedCoreProxyClients clients,
  String providerId = '',
}) {
  return showOperitDialog<core_proxy.CodexLoginResult>(
    context: context,
    barrierDismissible: false,
    builder: (context) =>
        CodexLoginDialog(clients: clients, providerId: providerId),
  );
}

class CodexLoginDialog extends StatefulWidget {
  const CodexLoginDialog({
    super.key,
    required this.clients,
    this.providerId = '',
  });

  final GeneratedCoreProxyClients clients;
  final String providerId;

  @override
  State<CodexLoginDialog> createState() => _CodexLoginDialogState();
}

class _CodexLoginDialogState extends State<CodexLoginDialog> {
  core_proxy.CodexSessionStatus? _status;
  core_proxy.CodexDeviceAuthorization? _device;
  String? _error;
  bool _busy = false;
  bool _cancelled = false;

  final TextEditingController _pasteController = TextEditingController();
  Completer<CodexLoginCallback?>? _pendingCallback;
  bool _awaitingBrowserCallback = false;
  bool _callbackPortUnavailable = false;
  String? _pasteError;

  @override
  void initState() {
    super.initState();
    unawaited(_loadStatus());
  }

  @override
  void dispose() {
    _cancelled = true;
    final pending = _pendingCallback;
    if (pending != null && !pending.isCompleted) {
      pending.complete(null);
    }
    _pasteController.dispose();
    super.dispose();
  }

  Future<void> _loadStatus() async {
    try {
      final status = await widget.clients.servicesCodexOAuthService
          .sessionStatus(providerId: widget.providerId);
      if (!mounted || _cancelled) {
        return;
      }
      setState(() {
        _status = status;
        _error = null;
      });
    } catch (error) {
      if (!mounted || _cancelled) {
        return;
      }
      setState(() {
        _error = '$error';
      });
    }
  }

  Future<void> _browserLogin() async {
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _busy = true;
      _error = null;
      _device = null;
      _pasteError = null;
      _callbackPortUnavailable = false;
      _awaitingBrowserCallback = true;
    });
    CodexLoginCallbackListener? listener;
    final pending = Completer<CodexLoginCallback?>();
    _pendingCallback = pending;
    try {
      final start = await widget.clients.servicesCodexOAuthService
          .startBrowserLogin();
      try {
        listener = await CodexLoginCallbackListener.bind();
        unawaited(
          listener.completion.then(
            (callback) {
              if (!pending.isCompleted) {
                pending.complete(callback);
              }
            },
            onError: (Object error, StackTrace stackTrace) {
              if (!pending.isCompleted) {
                pending.completeError(error, stackTrace);
              }
            },
          ),
        );
      } catch (_) {
        // The loopback port is unusable here; the pasted callback link below
        // still completes the same sign-in.
        if (mounted) {
          setState(() {
            _callbackPortUnavailable = true;
          });
        }
      }
      final launched = await launchUrl(
        Uri.parse(start.authorizationUrl),
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        throw StateError(l10n.settingsModelCodexOpenPage);
      }
      final callback = await pending.future.timeout(
        const Duration(minutes: 10),
      );
      if (callback == null || !mounted || _cancelled) {
        return;
      }
      await _finishBrowserLogin(start, callback);
    } on TimeoutException {
      if (!mounted || _cancelled) {
        return;
      }
      setState(() {
        _error = l10n.settingsModelCodexCallbackTimeout;
        _busy = false;
      });
    } catch (error) {
      if (!mounted || _cancelled) {
        return;
      }
      setState(() {
        _error = '$error';
        _busy = false;
      });
    } finally {
      _pendingCallback = null;
      if (mounted) {
        setState(() {
          _awaitingBrowserCallback = false;
        });
      }
      await listener?.close();
    }
  }

  Future<void> _finishBrowserLogin(
    core_proxy.CodexBrowserAuthorization start,
    CodexLoginCallback callback,
  ) async {
    final state = callback.state.isEmpty ? start.state : callback.state;
    final result = await widget.clients.servicesCodexOAuthService
        .completeBrowserLogin(
          code: callback.code,
          state: state,
          expectedState: start.state,
          codeVerifier: start.codeVerifier,
          providerId: widget.providerId,
        );
    if (!mounted || _cancelled) {
      return;
    }
    Navigator.of(context).pop(result);
  }

  void _submitPastedCallback() {
    final l10n = AppLocalizations.of(context)!;
    final parsed = CodexLoginCallback.tryParse(_pasteController.text);
    if (parsed == null) {
      setState(() {
        _pasteError = l10n.settingsModelCodexPasteInvalid;
      });
      return;
    }
    final pending = _pendingCallback;
    if (pending == null || pending.isCompleted) {
      return;
    }
    _pasteController.clear();
    setState(() {
      _pasteError = null;
    });
    pending.complete(parsed);
  }

  Future<void> _deviceLogin() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final authorization = await widget.clients.servicesCodexOAuthService
          .startDeviceLogin();
      if (!mounted || _cancelled) {
        return;
      }
      setState(() {
        _device = authorization;
      });
      await launchUrl(
        Uri.parse(authorization.verificationUrl),
        mode: LaunchMode.externalApplication,
      );
      final result = await widget.clients.servicesCodexOAuthService
          .completeDeviceLogin(
            authorization: authorization,
            providerId: widget.providerId,
          );
      if (!mounted || _cancelled) {
        return;
      }
      Navigator.of(context).pop(result);
    } catch (error) {
      if (!mounted || _cancelled) {
        return;
      }
      setState(() {
        _error = '$error';
        _busy = false;
        _device = null;
      });
    }
  }

  Future<void> _logout() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.clients.servicesCodexOAuthService.logout(
        providerId: widget.providerId,
      );
      await _loadStatus();
    } catch (error) {
      if (!mounted || _cancelled) {
        return;
      }
      setState(() {
        _error = '$error';
      });
    } finally {
      if (mounted && !_cancelled) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final status = _status;
    final account = status == null
        ? ''
        : (status.email.trim().isEmpty ? status.accountId : status.email);
    return OperitDialogScaffold(
      title: l10n.settingsModelCodexLoginTitle,
      maxWidth: 520,
      showCloseButton: true,
      closeButtonEnabled: !_busy,
      onClose: () => Navigator.of(context).pop(),
      actions: const <Widget>[],
      child: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              l10n.settingsModelCodexLoginDescription,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),
            // 红框内容 1：单行展示账号状态和退出登录
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.45,
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: (status?.signedIn == true)
                      ? colorScheme.primary.withValues(alpha: 0.3)
                      : colorScheme.outlineVariant.withValues(alpha: 0.2),
                ),
              ),
              child: Row(
                children: <Widget>[
                  Icon(
                    (status?.signedIn == true)
                        ? OperitIcons.verified_user_outlined
                        : OperitIcons.person_outline_rounded,
                    size: 18,
                    color: (status?.signedIn == true)
                        ? colorScheme.primary
                        : colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      status == null
                          ? l10n.settingsModelCodexWaiting
                          : status.signedIn
                          ? l10n.settingsModelCodexSignedIn(account)
                          : l10n.settingsModelCodexSignedOut,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (status?.signedIn == true)
                    TextButton(
                      onPressed: _busy ? null : _logout,
                      style: TextButton.styleFrom(
                        foregroundColor: colorScheme.error,
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(l10n.settingsModelCodexLogout),
                    ),
                ],
              ),
            ),
            if (_device != null) ...<Widget>[
              const SizedBox(height: 16),
              Text(l10n.settingsModelCodexDeviceInstructions),
              const SizedBox(height: 8),
              SelectableText(
                _device!.userCode,
                style: theme.textTheme.headlineSmall,
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => launchUrl(
                    Uri.parse(_device!.verificationUrl),
                    mode: LaunchMode.externalApplication,
                  ),
                  icon: const Icon(OperitIcons.open_in_browser_rounded),
                  label: Text(l10n.settingsModelCodexOpenPage),
                ),
              ),
            ],
            if (_awaitingBrowserCallback) ...<Widget>[
              const SizedBox(height: 16),
              Text(
                _callbackPortUnavailable
                    ? l10n.settingsModelCodexPasteHintUnavailable
                    : l10n.settingsModelCodexPasteHint,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      key: const ValueKey('codex-callback-paste'),
                      controller: _pasteController,
                      enabled: !_cancelled,
                      keyboardType: TextInputType.url,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _submitPastedCallback(),
                      style: theme.textTheme.bodySmall?.copyWith(fontSize: 12),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText:
                            'http://localhost:$codexLoginCallbackPort'
                            '/auth/callback?code=…',
                        hintStyle: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 11.5,
                          color: colorScheme.onSurfaceVariant.withValues(
                            alpha: 0.6,
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 11,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(
                            color: colorScheme.outlineVariant.withValues(
                              alpha: 0.4,
                            ),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(
                            color: colorScheme.outlineVariant.withValues(
                              alpha: 0.4,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: _submitPastedCallback,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 42),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      shape: const StadiumBorder(),
                    ),
                    child: Text(l10n.settingsModelCodexPasteSubmit),
                  ),
                ],
              ),
              if (_pasteError != null) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  _pasteError!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 11.5,
                    color: colorScheme.error,
                  ),
                ),
              ],
            ],
            if (_busy) ...<Widget>[
              const SizedBox(height: 16),
              const LinearProgressIndicator(),
              const SizedBox(height: 8),
              Text(l10n.settingsModelCodexWaiting),
            ],
            if (_error != null) ...<Widget>[
              const SizedBox(height: 12),
              Text(
                l10n.settingsModelCodexLoginFailed(_error!),
                style: TextStyle(color: colorScheme.error),
              ),
            ],
            const SizedBox(height: 18),
            // 红框内容 2：单行展示设备码登录和浏览器登录
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton(
                    onPressed: _busy ? null : _deviceLogin,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 42),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      shape: const StadiumBorder(),
                    ),
                    child: Text(
                      l10n.settingsModelCodexDevice,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: _busy ? null : _browserLogin,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 42),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      shape: const StadiumBorder(),
                    ),
                    child: Text(
                      l10n.settingsModelCodexBrowser,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
