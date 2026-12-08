import 'package:aicos_mobile/utils/payment_checkout_urls.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('isPayOsCheckoutUrl', () {
    test('accepts a secure PayOS web checkout URL', () {
      expect(
        isPayOsCheckoutUrl('https://pay.payos.vn/web/checkout/test-token'),
        isTrue,
      );
      expect(
        isPayOsCheckoutUrl('https://pay.payos.vn:443/web/checkout/test-token'),
        isTrue,
      );
    });

    test('rejects non-HTTPS, foreign hosts, credentials and fragments', () {
      expect(isPayOsCheckoutUrl('http://pay.payos.vn/web/checkout/x'), isFalse);
      expect(isPayOsCheckoutUrl('https://payos.vn/web/checkout/x'), isFalse);
      expect(
        isPayOsCheckoutUrl(
          'https://pay.payos.vn.attacker.invalid/web/checkout/x',
        ),
        isFalse,
      );
      expect(
        isPayOsCheckoutUrl('https://user@pay.payos.vn/web/checkout/x'),
        isFalse,
      );
      expect(
        isPayOsCheckoutUrl('https://pay.payos.vn/web/checkout/x#fragment'),
        isFalse,
      );
    });

    test('requires the web checkout path and valid URI input', () {
      expect(isPayOsCheckoutUrl('https://pay.payos.vn/checkout/x'), isFalse);
      expect(isPayOsCheckoutUrl('https://pay.payos.vn/web/'), isFalse);
      expect(isPayOsCheckoutUrl('not a URL'), isFalse);
      expect(isPayOsCheckoutUrl(''), isFalse);
    });
  });
}
