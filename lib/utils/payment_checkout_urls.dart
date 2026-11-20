bool isPayOsCheckoutUrl(String value) {
  final uri = Uri.tryParse(value);
  return uri != null &&
      uri.scheme == 'https' &&
      uri.host == 'pay.payos.vn' &&
      uri.port == 443 &&
      uri.userInfo.isEmpty &&
      uri.fragment.isEmpty &&
      uri.path.startsWith('/web/') &&
      uri.path.length > 5;
}
