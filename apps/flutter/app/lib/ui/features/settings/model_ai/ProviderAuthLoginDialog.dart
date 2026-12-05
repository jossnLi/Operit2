// ignore_for_file: file_names

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:operit2/core/proxy/generated/CoreProxyClients.g.dart';
import 'package:operit2/core/proxy/generated/CoreProxyModels.g.dart' as core;
import 'package:operit2/ui/components/forms/OperitFieldRow.dart';
import 'package:operit2/ui/components/model_ai/ModelAiIcons.dart';
import 'package:operit2/ui/components/model_ai/ModelAiSurfaces.dart';
import 'package:operit2/ui/features/settings/model/ProviderLogo.dart';
import 'package:operit2/ui/theme/OperitInputDecoration.dart';
import 'package:operit_ui/operit_ui.dart' show OperitPalette;
import 'package:url_launcher/url_launcher.dart';

import 'ProviderLoginCallback.dart';

/// Loopback redirects a provider pins in its allow-list. The local listener
/// must reuse the exact port and path or the provider rejects the request.
const Map<String, String> _fixedRedirectUris = <String, String>{
  'XAI': 'http://127.0.0.1:56121/callback',
  // Codex pins localhost:1455 for its callback. Without the exact port the
  // listener lands on an ephemeral one and the browser hits a dead link.
  'OPENAI_CODEX': 'http://localhost:1455/auth/callback',
};

/// Starts and completes one account authorization for a provider.
///
/// This is a sheet, not a page: closing the sheet never strands the person on a
/// blank route, and the list they came from stays visible behind the scrim.
Future<core.ProviderAuthResult?> showProviderAuthLoginDialog({
  required BuildContext context,
  required GeneratedCoreProxyClients clients,
  required core.ProviderAuthProviderView provider,
  String providerId = '',
  bool reauthenticate = false,
}) {
  return Navigator.of(context).push<core.ProviderAuthResult>(
    PageRouteBuilder<core.ProviderAuthResult>(
      opaque: false,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.34),
      transitionDuration: const Duration(milliseconds: 180),
      reverseTransitionDuration: const Duration(milliseconds: 140),
      pageBuilder: (context, animation, secondaryAnimation) =>
          _ProviderAuthLoginDialog(
            clients: clients,
            provider: provider,
            providerId: providerId,
            reauthenticate: reauthenticate,
          ),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.98, end: 1).animate(curved),
            child: child,
          ),
        );
      },
    ),
  );
}

class _ProviderAuthLoginDialog extends StatefulWidget {
  const _ProviderAuthLoginDialog({
    required this.clients,
    required this.provider,
    this.providerId = '',
    this.reauthenticate = false,
  });

  final GeneratedCoreProxyClients clients;
  final core.ProviderAuthProviderView provider;

  /// Which provider instance receives the credential. Two instances of one
  /// type must not share a slot, or the second login would evict the first.
  final String providerId;

  /// True when the stored credential expired: the copy says "重新登录" instead
  /// of pretending this is a first-time sign-in.
  final bool reauthenticate;

  @override
  State<_ProviderAuthLoginDialog> createState() =>
      _ProviderAuthLoginDialogState();
}

class _ProviderAuthLoginDialogState extends State<_ProviderAuthLoginDialog> {
  bool _busy = true;
  String? _error;
  String? _hint;
  String? _userCode;
  String? _verificationUrl;
  String? _authorizationUrl;
  bool _approved = false;
  bool _manualSubmitting = false;
  core.ProviderBrowserAuthorization? _manualStart;
  final TextEditingController _manualController = TextEditingController();

  /// Loopback authorization still waiting for the browser to come back.
  Completer<ProviderLoginCallback?>? _pendingCallback;
  Timer? _callbackTimer;
  Timer? _hardTimeoutTimer;
  bool _pasteVisible = false;
  String? _pasteError;
  final TextEditingController _pasteController = TextEditingController();

  ProviderLoginCallbackListener? _listener;
  bool _cancelled = false;
  String? _activeProviderTypeId;

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  @override
  void dispose() {
    _cancelled = true;
    _callbackTimer?.cancel();
    _hardTimeoutTimer?.cancel();
    final pending = _pendingCallback;
    if (pending != null && !pending.isCompleted) {
      pending.complete(null);
    }
    unawaited(_listener?.close());
    _manualController.dispose();
    _pasteController.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    _callbackTimer?.cancel();
    _callbackTimer = null;
    _pendingCallback = null;
    setState(() {
      _busy = true;
      _error = null;
      _approved = false;
      _manualSubmitting = false;
      _manualStart = null;

      _authorizationUrl = null;
      _pasteVisible = false;
      _pasteError = null;
      _manualController.clear();
      _pasteController.clear();
    });
    try {
      if (widget.provider.loginStyle == 'device_code') {
        await _startDeviceLogin();
      } else if (widget.provider.loginStyle == 'manual_code') {
        await _startManualLogin();
      } else {
        await _startBrowserLogin();
      }
    } catch (error) {
      if (!mounted || _cancelled) {
        return;
      }
      setState(() {
        _error = '$error';
        _busy = false;
      });
    }
  }

  Future<void> _startBrowserLogin() async {
    final fixedRedirect =
        _fixedRedirectUris[widget.provider.providerTypeId.toUpperCase()] ?? '';
    try {
      _listener = await ProviderLoginCallbackListener.bind(
        fixedRedirectUri: fixedRedirect,
      );
    } catch (error) {
      if (fixedRedirect.isEmpty) {
        rethrow;
      }
      throw StateError('本地回调端口被占用或不可用，回调链接为 $fixedRedirect，请释放该端口后重试');
    }
    _activeProviderTypeId = widget.provider.providerTypeId;
    final start = await widget.clients.servicesProviderAuthService
        .startBrowserLogin(
          providerTypeId: widget.provider.providerTypeId,
          redirectUri: _listener!.redirectUri,
        );

    _authorizationUrl = start.authorizationUrl;
    final launched = await launchUrl(
      Uri.parse(start.authorizationUrl),
      mode: LaunchMode.externalApplication,
    );
    if (!launched) {
      throw StateError('无法打开浏览器，请手动复制授权链接');
    }

    final pending = Completer<ProviderLoginCallback?>();
    _pendingCallback = pending;
    unawaited(
      _listener!.completion.then(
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
    if (mounted) {
      setState(() {
        _busy = true;
        _hint = '已在浏览器中打开授权页，完成授权后会自动返回。';
        _error = null;
        _pasteVisible = true;
        _pasteError = null;
      });
    }
    // The listener stays open past the timer so a link taken from the address
    // bar can still finish the login after the browser failed to come back.
    _callbackTimer?.cancel();
    // 45 秒还没回调，多半是授权页停在「复制这串代码」上：先把人引到粘贴框，
    // 但不清掉监听——真正回调到达时仍然会自动完成。
    _callbackTimer = Timer(const Duration(seconds: 45), () {
      if (!mounted || _cancelled) {
        return;
      }
      if (_pendingCallback != pending || pending.isCompleted) {
        return;
      }
      setState(() {
        _hint = '还没收到自动回调。若浏览器页面显示了一串授权码，把它粘贴到下方「页面上的授权码」即可。';
      });
    });
    _hardTimeoutTimer?.cancel();
    _hardTimeoutTimer = Timer(const Duration(minutes: 5), () {
      if (!mounted || _cancelled) {
        return;
      }
      if (_pendingCallback != pending || pending.isCompleted) {
        return;
      }
      setState(() {
        _busy = false;
        _error = '等待回调超时：浏览器没有把授权码传回本地端口。可以粘贴页面上的授权码，或复制地址栏里的链接。';
      });
    });

    final callback = await pending.future;
    _callbackTimer?.cancel();
    _callbackTimer = null;
    _hardTimeoutTimer?.cancel();
    _hardTimeoutTimer = null;
    if (!mounted || _cancelled || callback == null) {
      return;
    }
    await _completeBrowserLogin(start, callback);
  }

  Future<void> _completeBrowserLogin(
    core.ProviderBrowserAuthorization start,
    ProviderLoginCallback callback,
  ) async {
    final state = callback.state.isEmpty ? start.state : callback.state;
    final result = await widget.clients.servicesProviderAuthService
        .completeBrowserLogin(
          providerTypeId: widget.provider.providerTypeId,
          providerId: widget.providerId,
          code: callback.code,
          state: state,
          expectedState: start.state,
          codeVerifier: start.codeVerifier,
          redirectUri: start.redirectUri,
        );
    if (!mounted || _cancelled) {
      return;
    }
    setState(() {
      _busy = false;
      _approved = true;
      _pasteVisible = false;
    });
    Navigator.of(context).pop(result);
  }

  void _submitPastedCallback() {
    final parsed = ProviderLoginCallback.tryParse(_pasteController.text);
    if (parsed == null) {
      setState(() {
        _pasteError = '这串内容里没有授权码，请粘贴页面上显示的整串代码';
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
      _busy = true;
      _error = null;
    });
    pending.complete(parsed);
  }

  Future<void> _startManualLogin() async {
    final start = await widget.clients.servicesProviderAuthService
        .startManualLogin(providerTypeId: widget.provider.providerTypeId);
    if (!mounted || _cancelled) {
      return;
    }
    _manualStart = start;
    _authorizationUrl = start.authorizationUrl;
    final launched = await launchUrl(
      Uri.parse(start.authorizationUrl),
      mode: LaunchMode.externalApplication,
    );
    if (!mounted || _cancelled) {
      return;
    }
    setState(() {
      _busy = false;
      _hint = launched
          ? '在浏览器完成授权，复制页面显示的授权码，粘贴到下方。'
          : '无法打开浏览器，请复制授权链接手动打开，再粘贴页面显示的授权码。';
      _error = null;
    });
  }

  Future<void> _submitManualCode() async {
    final start = _manualStart;
    final pasted = _manualController.text.trim();
    if (start == null) {
      return;
    }
    if (pasted.isEmpty) {
      setState(() => _error = '请粘贴授权码');
      return;
    }
    setState(() {
      _manualSubmitting = true;
      _error = null;
    });
    try {
      final result = await widget.clients.servicesProviderAuthService
          .completeManualLogin(
            providerTypeId: widget.provider.providerTypeId,
            providerId: widget.providerId,
            pastedCode: pasted,
            expectedState: start.state,
            codeVerifier: start.codeVerifier,
            redirectUri: start.redirectUri,
          );
      if (!mounted || _cancelled) {
        return;
      }
      setState(() {
        _manualSubmitting = false;
        _approved = true;
      });
      Navigator.of(context).pop(result);
    } catch (error) {
      if (!mounted || _cancelled) {
        return;
      }
      setState(() {
        _manualSubmitting = false;
        _error = '$error';
      });
    }
  }

  Future<void> _startDeviceLogin() async {
    final start = await widget.clients.servicesProviderAuthService
        .startDeviceLogin(providerTypeId: widget.provider.providerTypeId);
    if (!mounted || _cancelled) {
      return;
    }
    _activeProviderTypeId = widget.provider.providerTypeId;
    setState(() {
      _userCode = start.userCode;
      _verificationUrl = start.verificationUrl;
      _hint = '在浏览器中输入验证码完成授权，此页会自动检查结果。';
      _error = null;
    });
    unawaited(
      launchUrl(
        Uri.parse(start.verificationUrl),
        mode: LaunchMode.externalApplication,
      ),
    );
    await _pollDevice(start);
  }

  Future<void> _pollDevice(core.ProviderDeviceAuthorization start) async {
    var interval = start.intervalSeconds < 1 ? 5 : start.intervalSeconds;
    final deadline = DateTime.fromMillisecondsSinceEpoch(start.expiresAtMillis);
    while (mounted && !_cancelled) {
      if (DateTime.now().isAfter(deadline)) {
        if (mounted) {
          setState(() {
            _busy = false;
            _error = '验证码已过期，请重新登录';
          });
        }
        return;
      }
      await Future<void>.delayed(Duration(seconds: interval));
      if (!mounted || _cancelled) {
        return;
      }
      final poll = await widget.clients.servicesProviderAuthService
          .pollDeviceLogin(
            providerTypeId:
                _activeProviderTypeId ?? widget.provider.providerTypeId,
            providerId: widget.providerId,
            deviceCode: start.deviceCode,
          );
      if (poll.status == 'approved' && poll.account != null) {
        if (!mounted) {
          return;
        }
        setState(() {
          _busy = false;
          _approved = true;
        });
        Navigator.of(context).pop(poll.account);
        return;
      }
      if (poll.status == 'pending') {
        continue;
      }
      if (poll.status == 'slow_down') {
        interval += poll.nextIntervalSeconds > 0 ? poll.nextIntervalSeconds : 5;
        continue;
      }
      if (mounted) {
        setState(() {
          _busy = false;
          _error = poll.message.isEmpty ? '授权未完成，请重试' : poll.message;
        });
      }
      return;
    }
  }

  Future<void> _copyLink() async {
    final value = _authorizationUrl ?? _verificationUrl;
    if (value == null) {
      return;
    }
    await Clipboard.setData(ClipboardData(text: value));
    if (mounted) {
      setState(() => _hint = '链接已复制');
    }
  }

  Future<void> _reopen() async {
    final value = _authorizationUrl ?? _verificationUrl;
    if (value == null) {
      return;
    }
    await launchUrl(Uri.parse(value), mode: LaunchMode.externalApplication);
  }

  Future<void> _copyUserCode() async {
    final value = _userCode;
    if (value == null) {
      return;
    }
    await Clipboard.setData(ClipboardData(text: value));
    if (mounted) {
      setState(() => _hint = '验证码已复制');
    }
  }

  bool get _isManual => widget.provider.loginStyle == 'manual_code';

  bool get _isDevice => widget.provider.loginStyle == 'device_code';

  String get _modeLabel {
    if (_isManual) {
      return '手动授权码';
    }
    if (_isDevice) {
      return '设备码登录';
    }
    return '浏览器授权';
  }

  IconData get _modeIcon {
    if (_isManual) {
      return ModelAiIcons.paste;
    }
    if (_isDevice) {
      return ModelAiIcons.deviceCode;
    }
    return ModelAiIcons.externalLink;
  }

  String get _defaultSubtitle {
    if (_isManual) {
      return '在授权页复制 code#state 或 code，粘贴到下方。';
    }
    if (_isDevice) {
      return '在浏览器输入验证码，完成后此页会自动检查结果。';
    }
    // 有的授权页（例如 xAI 的 consent）不会回调本地端口，只显示一串授权码。
    // 这句话必须先把这条出路讲出来，否则等待看起来就是卡死。
    return '已在浏览器打开授权页。若页面只显示一串授权码、没有自动返回，复制它粘贴到下方即可完成。';
  }

  String get _statusSubtitle {
    final hint = _hint;
    if (hint == null || hint.isEmpty) {
      return _defaultSubtitle;
    }
    if (hint.startsWith('在浏览器完成授权') ||
        hint.startsWith('已在浏览器中打开授权页') ||
        hint.startsWith('在浏览器中输入验证码')) {
      return _defaultSubtitle;
    }
    return hint;
  }

  String? get _authorizationHost {
    final value = _authorizationUrl ?? _verificationUrl;
    if (value == null || value.isEmpty) {
      return null;
    }
    final uri = Uri.tryParse(value);
    final host = uri?.host ?? '';
    return host.isEmpty ? value : host;
  }

  int get _currentStep {
    if (_approved) {
      return 2;
    }
    if (_error != null) {
      return 1;
    }
    if (_busy && _hint == null) {
      return 0;
    }
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = OperitPalette.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560, maxHeight: 700),
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: palette.line),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    _buildTitleBar(context, scheme),
                    Flexible(
                      fit: FlexFit.loose,
                      child: ListView(
                        shrinkWrap: true,
                        padding: const EdgeInsets.fromLTRB(20, 2, 20, 16),
                        children: <Widget>[
                          Text(
                            _introLine,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                  height: 1.5,
                                ),
                          ),
                          _buildSteps(context, scheme),
                          const SizedBox(height: 14),
                          _buildStatusCard(context, scheme),
                          if (_isManual &&
                              _manualStart != null &&
                              !_approved) ...<Widget>[
                            const SizedBox(height: 14),
                            _buildManualWarning(context, scheme),
                          ],
                          if (_isDevice || _isManual) ...<Widget>[
                            const SizedBox(height: 14),
                            Text(
                              '同一账号同时只能有一处授权在进行，切换会作废上一个代码。',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: scheme.onSurfaceVariant.withValues(
                                      alpha: 0.68,
                                    ),
                                    height: 1.45,
                                  ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          Text(
                            '授权过程在系统浏览器完成，应用只接收授权结果；凭据仅保存在本机。',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: scheme.onSurfaceVariant.withValues(
                                    alpha: 0.58,
                                  ),
                                  height: 1.45,
                                ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        border: Border(top: BorderSide(color: palette.line)),
                      ),
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          _buildActions(context, scheme),
                          if (!_approved) ...<Widget>[
                            const SizedBox(height: 8),
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => Navigator.of(context).pop(),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 6,
                                ),
                                child: Text(
                                  '取消',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: palette.ink3,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  String get _introLine {
    final name = widget.provider.displayName;
    if (widget.reauthenticate) {
      return '$name 的登录已过期，重新授权一次就能继续用，已配置的模型不会动。';
    }
    return '$name 通过官方授权页登录，不需要在这里填 API Key。';
  }

  Widget _buildTitleBar(BuildContext context, ColorScheme scheme) {
    final palette = OperitPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 10, 10),
      child: Row(
        children: <Widget>[
          ProviderLogo(
            providerTypeId: widget.provider.providerTypeId,
            fallbackName: widget.provider.displayName,
            size: 32,
            preserveBrandColor: true,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  widget.reauthenticate
                      ? '重新登录 ${widget.provider.displayName}'
                      : '登录 ${widget.provider.displayName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _modeLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: palette.ink3),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            tooltip: '关闭',
            icon: Icon(ModelAiIcons.close, size: 18, color: palette.ink3),
          ),
        ],
      ),
    );
  }

  Widget _buildSteps(BuildContext context, ColorScheme scheme) {
    const labels = <String>['打开授权页', '完成授权', '已连接'];
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Row(
        children: <Widget>[
          for (var index = 0; index < labels.length; index++)
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  right: index == labels.length - 1 ? 0 : 6,
                ),
                child: _stepChip(
                  context,
                  scheme,
                  index: index,
                  label: labels[index],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _stepChip(
    BuildContext context,
    ColorScheme scheme, {
    required int index,
    required String label,
  }) {
    final complete = index < _currentStep || _approved;
    final active = index == _currentStep && !_approved;
    final failed = active && _error != null;
    final background = active
        ? (failed
              ? scheme.errorContainer.withValues(alpha: 0.7)
              : scheme.primaryContainer.withValues(alpha: 0.55))
        : Colors.transparent;
    final foreground = complete || active
        ? (failed ? scheme.error : scheme.primary)
        : scheme.onSurfaceVariant;
    final fill = complete
        ? scheme.primary
        : active
        ? (failed ? scheme.error : scheme.primary)
        : OperitPalette.of(context).surfaceAlt;
    final onFill = complete
        ? scheme.onPrimary
        : (failed ? scheme.onError : scheme.onPrimary);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
            child: Center(
              child: complete
                  ? Icon(ModelAiIcons.check, size: 13, color: onFill)
                  : Text(
                      failed ? '!' : '${index + 1}',
                      style: TextStyle(
                        color: complete || active
                            ? onFill
                            : scheme.onSurfaceVariant,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: foreground,
                fontWeight: active || complete
                    ? FontWeight.w600
                    : FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusCard(BuildContext context, ColorScheme scheme) {
    final textTheme = Theme.of(context).textTheme;
    final statusColor = _approved
        ? scheme.primary
        : (_error != null ? scheme.error : scheme.primary);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: OperitPalette.of(context).surfaceAlt,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: OperitPalette.of(context).line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(_modeIcon, size: 20, color: statusColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      _statusTitle,
                      style: textTheme.titleSmall?.copyWith(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _statusSubtitle,
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              _statusIndicator(scheme),
            ],
          ),
          if (_isDevice && _userCode != null) ...<Widget>[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: OperitPalette.of(context).lineSoft),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          '一次性验证码',
                          style: textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            letterSpacing: 0.6,
                          ),
                        ),
                        const SizedBox(height: 4),
                        SelectableText(
                          _userCode!,
                          style: textTheme.titleLarge?.copyWith(
                            color: scheme.onSurface,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: _copyUserCode,
                    tooltip: '复制验证码',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      ModelAiIcons.copy,
                      size: 18,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_isManual && _manualStart != null && !_approved) ...<Widget>[
            const SizedBox(height: 14),
            OperitFieldRow(
              label: '授权码',
              child: TextField(
                controller: _manualController,
                enabled: !_manualSubmitting,
                minLines: 1,
                maxLines: 3,
                autocorrect: false,
                enableSuggestions: false,
                style: TextStyle(color: scheme.onSurface, fontSize: 13),
                decoration: operitSettingsFieldDecoration(
                  hint: '粘贴 code#state 或 code',
                  suffixIcon: _manualSubmitting
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : IconButton(
                          tooltip: '粘贴',
                          visualDensity: VisualDensity.compact,
                          onPressed: () async {
                            final data = await Clipboard.getData('text/plain');
                            if (data?.text != null) {
                              _manualController.text = data!.text!;
                            }
                          },
                          icon: Icon(
                            ModelAiIcons.paste,
                            size: 18,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                ),
                onSubmitted: (_) => _submitManualCode(),
              ),
            ),
          ],
          if (_pasteVisible && !_approved) ...<Widget>[
            const SizedBox(height: 14),
            OperitFieldRow(
              label: '页面上的授权码',
              child: TextField(
                controller: _pasteController,
                minLines: 1,
                maxLines: 3,
                autocorrect: false,
                enableSuggestions: false,
                style: TextStyle(color: scheme.onSurface, fontSize: 13),
                decoration: operitSettingsFieldDecoration(
                  hint: '粘贴页面显示的授权码，或地址栏里的回调链接',
                  suffixIcon: IconButton(
                    tooltip: '粘贴',
                    visualDensity: VisualDensity.compact,
                    onPressed: () async {
                      final data = await Clipboard.getData('text/plain');
                      if (data?.text != null) {
                        _pasteController.text = data!.text!;
                      }
                    },
                    icon: Icon(
                      ModelAiIcons.paste,
                      size: 18,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                onSubmitted: (_) => _submitPastedCallback(),
              ),
            ),
            if (_pasteError != null) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                _pasteError!,
                style: textTheme.bodySmall?.copyWith(color: scheme.error),
              ),
            ],
          ],
          if (_error != null) ...<Widget>[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: scheme.errorContainer.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(ModelAiIcons.error, size: 16, color: scheme.error),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _error!,
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.error,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_authorizationHost != null) ...<Widget>[
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Icon(
                  ModelAiIcons.endpoint,
                  size: 14,
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '授权页：${_authorizationHost!}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _statusIndicator(ColorScheme scheme) {
    if (_approved) {
      return Icon(ModelAiIcons.success, size: 20, color: scheme.primary);
    }
    if (_error != null) {
      return Icon(ModelAiIcons.error, size: 20, color: scheme.error);
    }
    if (_busy) {
      return SizedBox(
        width: 18,
        height: 18,
        child: CircularProgressIndicator(strokeWidth: 2, color: scheme.primary),
      );
    }
    return Icon(ModelAiIcons.waiting, size: 18, color: scheme.onSurfaceVariant);
  }

  Widget _buildManualWarning(BuildContext context, ColorScheme scheme) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(ModelAiIcons.warning, size: 18, color: scheme.tertiary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Claude Code 账号授权可能受 Anthropic 服务条款限制；如登录失败或账号受限，请改用 API Key。',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActions(BuildContext context, ColorScheme scheme) {
    final hasLink = _authorizationUrl != null || _verificationUrl != null;
    final manualReady = _isManual && _manualStart != null && !_approved;
    if (manualReady) {
      return ModelAiPrimaryAction(
        label: _manualSubmitting ? '正在验证…' : '完成登录',
        busy: _manualSubmitting,
        onPressed: _manualSubmitting ? null : _submitManualCode,
      );
    }
    final pasteReady = _pasteVisible && !_approved && _pendingCallback != null;
    if (pasteReady) {
      return Row(
        children: <Widget>[
          Expanded(
            child: ModelAiOutlineAction(
              onPressed: hasLink ? _copyLink : null,
              icon: ModelAiIcons.copy,
              label: '复制链接',
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: ModelAiPrimaryAction(
              onPressed: _submitPastedCallback,
              label: '完成登录',
            ),
          ),
        ],
      );
    }
    if (_error != null) {
      return ModelAiOutlineAction(label: '重新开始', onPressed: _start);
    }
    if (!hasLink) {
      return const SizedBox.shrink();
    }
    return Row(
      children: <Widget>[
        Expanded(
          child: ModelAiOutlineAction(
            onPressed: _copyLink,
            icon: ModelAiIcons.copy,
            label: '复制链接',
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ModelAiPrimaryAction(
            onPressed: _reopen,
            icon: ModelAiIcons.externalLink,
            label: '重新打开',
          ),
        ),
      ],
    );
  }

  String get _statusTitle {
    if (_approved) {
      return '授权完成';
    }
    if (_error != null) {
      return '授权未完成';
    }
    if (_isManual) {
      return '粘贴授权码';
    }
    if (_isDevice) {
      return '输入验证码';
    }
    return '等待浏览器授权';
  }
}
