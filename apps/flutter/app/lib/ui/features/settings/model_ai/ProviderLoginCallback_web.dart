// ignore_for_file: file_names

/// Browser builds cannot bind a loopback callback port.
class ProviderLoginCallbackListener {
  static Future<ProviderLoginCallbackListener> bind({
    String fixedRedirectUri = '',
  }) {
    throw UnsupportedError(
      'Account authorization requires the desktop or mobile app.',
    );
  }

  String get redirectUri => '';

  Future<ProviderLoginCallback?> get completion =>
      Future<ProviderLoginCallback?>.value(null);

  Future<void> close() async {}
}

class ProviderLoginCallback {
  const ProviderLoginCallback({required this.code, required this.state});

  final String code;
  final String state;

  /// Parses a callback URL or a bare code, matching the io implementation.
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
    if (text.contains('://') || text.contains(' ')) {
      return null;
    }
    return ProviderLoginCallback(code: text, state: '');
  }
}
