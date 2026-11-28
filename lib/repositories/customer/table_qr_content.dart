/// What the table QR code contains and how the app reads it.
///
/// The Backend prints `Tables:QrBaseUrl + "/" + token` (for example `https://shop.example/q/9f2c…`), and the token itself is 32 hex characters.
/// The app accepts that URL or the bare token and returns only the token. The host of the URL is **never** used: the API address comes from
/// the app's own configuration, so a QR code of a stranger cannot point the app at another server.
abstract final class TableQrContent {
  static const maxLength = 512;

  /// 16 to 128 URL-safe characters: the real token is 32 hex characters, and the server has the last word on whether it exists.
  static final _token = RegExp(r'^[A-Za-z0-9_-]{16,128}$');

  /// The table token inside [raw], or null when [raw] is not a table QR code.
  static String? parse(String? raw) {
    final text = raw?.trim();
    if (text == null || text.isEmpty || text.length > maxLength) return null;
    if (_token.hasMatch(text)) return text;
    if (!text.contains('://')) return null;
    final uri = Uri.tryParse(text);
    if (uri == null || !uri.hasAuthority || uri.host.isEmpty) return null;
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') return null;
    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segments.isEmpty) return null;
    final last = segments.last;
    return _token.hasMatch(last) ? last : null;
  }
}
