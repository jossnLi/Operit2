// ignore_for_file: file_names

import 'dart:async';
import 'dart:io';

/// Authorization code returned to a loopback callback port.
class ProviderLoginCallback {
  const ProviderLoginCallback({required this.code, required this.state});

  final String code;
  final String state;

  /// Reads the authorization code out of a callback URL, a `code=...` query
  /// fragment, or a bare code, so a login still finishes when the browser
  /// cannot reach the loopback page.
  static ProviderLoginCallback? tryParse(String raw) {
    final text = raw.trim();
    if (text.isEmpty) {
      return null;
    }
    final uri = Uri.tryParse(text);
    if (uri != null) {
      final code = (uri.queryParameters['code'] ?? '').trim();
      if (code.isNotEmpty) {
        return ProviderLoginCallback(
          code: code,
          state: (uri.queryParameters['state'] ?? '').trim(),
        );
      }
    }
    if (text.contains('=')) {
      var params = const <String, String>{};
      try {
        params = Uri.splitQueryString(text);
      } on ArgumentError {
        params = const <String, String>{};
      }
      final code = (params['code'] ?? '').trim();
      if (code.isNotEmpty) {
        return ProviderLoginCallback(
          code: code,
          state: (params['state'] ?? '').trim(),
        );
      }
    }
    if (text.contains('://') || text.contains(' ')) {
      return null;
    }
    return ProviderLoginCallback(code: text, state: '');
  }
}

/// Listens for a browser authorization callback on an OS-assigned port, or on
/// the fixed loopback redirect some providers pin in their allow-list.
class ProviderLoginCallbackListener {
  ProviderLoginCallbackListener._(this._servers, this.redirectUri, this._path) {
    for (final server in _servers) {
      server.listen(_handleRequest, onError: _handleServerError);
    }
  }

  /// Binds loopback. When [fixedRedirectUri] is given, its port and path are
  /// reused verbatim so the provider's registered redirect still resolves.
  /// Both address families are bound so `localhost` resolves either way.
  static Future<ProviderLoginCallbackListener> bind({
    String fixedRedirectUri = '',
  }) async {
    final fixed = Uri.tryParse(fixedRedirectUri.trim());
    final hasFixed =
        fixed != null &&
        fixed.hasPort &&
        fixed.port > 0 &&
        fixed.path.isNotEmpty;
    var port = hasFixed ? fixed.port : 0;
    final servers = <HttpServer>[];
    Object? failure;
    for (final address in <InternetAddress>[
      InternetAddress.loopbackIPv4,
      InternetAddress.loopbackIPv6,
    ]) {
      try {
        // The first successful bind fixes the ephemeral port; the second one
        // reuses the same port on the other address family.
        final server = await HttpServer.bind(address, port);
        servers.add(server);
        port = server.port;
      } catch (error) {
        failure = error;
      }
    }
    if (servers.isEmpty) {
      throw StateError('Callback listener could not start: $failure');
    }
    final redirectUri = hasFixed
        ? fixedRedirectUri.trim()
        : 'http://127.0.0.1:$port/auth/callback';
    return ProviderLoginCallbackListener._(
      servers,
      redirectUri,
      hasFixed ? fixed.path : '/auth/callback',
    );
  }

  final List<HttpServer> _servers;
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
    for (final server in _servers) {
      await server.close(force: true);
    }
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
      ..headers.set(HttpHeaders.cacheControlHeader, 'no-store')
      ..write(
        '<!doctype html><html><body>Authorization complete. You can return to Operit.</body></html>',
      );
    await request.response.close();
    // The port stays open until the page closes so a reload of the redirect
    // does not show a dead link.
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
      return;
    }
    if (!_completion.isCompleted) {
      _completion.complete(ProviderLoginCallback(code: code, state: state));
    }
  }

  void _handleServerError(Object error, StackTrace stackTrace) {
    if (!_completion.isCompleted) {
      _completion.completeError(error, stackTrace);
    }
    unawaited(close());
  }
}
