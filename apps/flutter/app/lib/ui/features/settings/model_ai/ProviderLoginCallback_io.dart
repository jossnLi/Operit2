// ignore_for_file: file_names

import 'dart:async';
import 'dart:io';

/// Authorization code returned to a random loopback callback port.
class ProviderLoginCallback {
  const ProviderLoginCallback({required this.code, required this.state});

  final String code;
  final String state;
}

/// Listens for a browser authorization callback on an OS-assigned port, or on
/// the fixed loopback redirect some providers pin in their allow-list.
class ProviderLoginCallbackListener {
  ProviderLoginCallbackListener._(this._server, this.redirectUri, this._path) {
    _server.listen(_handleRequest, onError: _handleServerError);
  }

  /// Binds IPv4 loopback. When [fixedRedirectUri] is given, its port and path
  /// are reused verbatim so the provider's registered redirect still resolves.
  static Future<ProviderLoginCallbackListener> bind({
    String fixedRedirectUri = '',
  }) async {
    final fixed = Uri.tryParse(fixedRedirectUri.trim());
    final hasFixed =
        fixed != null &&
        fixed.hasPort &&
        fixed.port > 0 &&
        fixed.path.isNotEmpty;
    final server = await HttpServer.bind(
      InternetAddress.loopbackIPv4,
      hasFixed ? fixed.port : 0,
    );
    final redirectUri = hasFixed
        ? fixedRedirectUri.trim()
        : 'http://127.0.0.1:${server.port}/auth/callback';
    return ProviderLoginCallbackListener._(
      server,
      redirectUri,
      hasFixed ? fixed.path : '/auth/callback',
    );
  }

  final HttpServer _server;
  final String _path;
  final String redirectUri;
  final Completer<ProviderLoginCallback?> _completion =
      Completer<ProviderLoginCallback?>();
  bool _closed = false;

  Future<ProviderLoginCallback?> get completion => _completion.future;

  Future<void> close() async {
    if (_closed) {
      return;
    }
    _closed = true;
    if (!_completion.isCompleted) {
      _completion.complete(null);
    }
    await _server.close(force: true);
  }

  Future<void> _handleRequest(HttpRequest request) async {
    if (request.uri.path != _path) {
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
      return;
    }
    final code = request.uri.queryParameters['code'] ?? '';
    final state = request.uri.queryParameters['state'] ?? '';
    final denied = request.uri.queryParameters['error'] ?? '';
    request.response
      ..statusCode = HttpStatus.ok
      ..headers.contentType = ContentType.html
      ..write(
        '<!doctype html><html><body>Authorization complete. You can return to Operit.</body></html>',
      );
    await request.response.close();
    if (code.isEmpty) {
      if (!_completion.isCompleted) {
        final reason =
            request.uri.queryParameters['error_description'] ?? denied;
        _completion.completeError(
          StateError(
            reason.isEmpty
                ? 'Authorization callback did not include a code'
                : 'Authorization failed: $reason',
          ),
        );
      }
      await close();
      return;
    }
    if (!_completion.isCompleted) {
      _completion.complete(ProviderLoginCallback(code: code, state: state));
    }
    await close();
  }

  void _handleServerError(Object error, StackTrace stackTrace) {
    if (!_completion.isCompleted) {
      _completion.completeError(error, stackTrace);
    }
    unawaited(close());
  }
}
