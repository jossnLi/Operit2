// ignore_for_file: file_names

import 'dart:async';
import 'dart:io';

/// Fixed port required by the ChatGPT Codex authorize endpoint.
const int codexLoginCallbackPort = 1455;

const String _callbackPath = '/auth/callback';

const String _callbackPageHtml =
    '<!doctype html><html><head><meta charset="utf-8">'
    '<meta name="viewport" content="width=device-width,initial-scale=1">'
    '<title>Codex login complete</title></head>'
    '<body style="margin:0;min-height:100vh;display:flex;align-items:center;'
    'justify-content:center;font:15px/1.6 -apple-system,BlinkMacSystemFont,'
    'Segoe UI,Roboto,sans-serif;color:#16171b;background:#f4f4f5">'
    '<div style="padding:28px 26px;border:1px solid rgba(18,19,23,.12);'
    'border-radius:16px;background:#fff;text-align:center">'
    '<div style="font-size:15px;font-weight:600">Codex login complete</div>'
    '<div style="margin-top:6px;color:rgba(18,19,23,.55)">'
    'You can return to Operit.</div></div></body></html>';

/// Authorization code delivered to the fixed Codex callback port.
class CodexLoginCallback {
  const CodexLoginCallback({required this.code, required this.state});

  final String code;
  final String state;

  /// Reads the authorization code out of a callback URL, a `code=...` query
  /// fragment, or a bare code, so a login still finishes when the browser
  /// cannot reach the loopback callback page.
  static CodexLoginCallback? tryParse(String raw) {
    final text = raw.trim();
    if (text.isEmpty) {
      return null;
    }
    final uri = Uri.tryParse(text);
    if (uri != null) {
      final code = (uri.queryParameters['code'] ?? '').trim();
      if (code.isNotEmpty) {
        return CodexLoginCallback(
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
        return CodexLoginCallback(
          code: code,
          state: (params['state'] ?? '').trim(),
        );
      }
    }
    if (text.contains('://') || text.contains(' ')) {
      return null;
    }
    return CodexLoginCallback(code: text, state: '');
  }
}

/// Listens on the fixed Codex callback port for both localhost address
/// families until the sign-in flow finishes.
class CodexLoginCallbackListener {
  CodexLoginCallbackListener._(this._servers) {
    for (final server in _servers) {
      server.listen(
        _handleRequest,
        onError: _handleServerError,
        cancelOnError: false,
      );
    }
  }

  /// Binds [port] on IPv4 and IPv6 loopback; one family is enough to start.
  static Future<CodexLoginCallbackListener> bind({
    int port = codexLoginCallbackPort,
  }) async {
    final servers = <HttpServer>[];
    Object? failure;
    for (final address in <InternetAddress>[
      InternetAddress.loopbackIPv4,
      InternetAddress.loopbackIPv6,
    ]) {
      try {
        servers.add(await HttpServer.bind(address, port));
      } catch (error) {
        failure = error;
      }
    }
    if (servers.isEmpty) {
      throw StateError(
        'Codex callback listener could not start on port $port: $failure',
      );
    }
    return CodexLoginCallbackListener._(servers);
  }

  final List<HttpServer> _servers;
  final Completer<CodexLoginCallback?> _completion =
      Completer<CodexLoginCallback?>();
  bool _closed = false;

  Future<CodexLoginCallback?> get completion => _completion.future;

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
    final response = request.response;
    response.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
    if (request.uri.path == '/favicon.ico') {
      response.statusCode = HttpStatus.noContent;
      await response.close();
      return;
    }
    if (request.uri.path != _callbackPath) {
      response
        ..statusCode = HttpStatus.notFound
        ..headers.contentType = ContentType.html
        ..write('<!doctype html><html><body>Not found</body></html>');
      await response.close();
      return;
    }
    final callback = CodexLoginCallback.tryParse(request.uri.toString());
    response
      ..statusCode = HttpStatus.ok
      ..headers.contentType = ContentType.html
      ..write(_callbackPageHtml);
    await response.close();
    // Keep the port answering so a page reload does not show a dead link.
    if (callback == null) {
      if (!_completion.isCompleted) {
        _completion.completeError(
          StateError('Codex callback did not include an authorization code'),
        );
      }
      return;
    }
    if (!_completion.isCompleted) {
      _completion.complete(callback);
    }
  }

  void _handleServerError(Object error, StackTrace stackTrace) {
    if (!_completion.isCompleted) {
      _completion.completeError(error, stackTrace);
    }
    unawaited(close());
  }
}
