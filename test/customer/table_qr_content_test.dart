import 'package:aicos_mobile/repositories/customer/table_qr_content.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const token = '9f2c4e7a1b3d5f60718293a4b5c6d7e8';

  test('a bare token is accepted', () {
    expect(TableQrContent.parse(token), token);
    expect(TableQrContent.parse('  $token\n'), token);
  });

  test('the printed URL gives its token whatever the base is', () {
    expect(TableQrContent.parse('http://localhost:8443/q/$token'), token);
    expect(TableQrContent.parse('https://shop.example.vn/q/$token'), token);
    expect(
      TableQrContent.parse('https://shop.example.vn/menu/t/$token/'),
      token,
    );
    expect(
      TableQrContent.parse('HTTPS://Shop.Example.vn/q/$token?utm=1#x'),
      token,
    );
  });

  test('anything else is refused', () {
    for (final bad in [
      null,
      '',
      '   ',
      'abc',
      'AICOS-QR-T05', // the Demo format is not a Backend token
      'ftp://shop.example/q/$token',
      'javascript:alert(1)',
      'https://shop.example/',
      'https://shop.example/q/',
      'https://shop.example/q/tooshort1234',
      'https://shop.example/q/$token extra',
      'https:///q/$token',
      'WIFI:S:shop;T:WPA;P:secret;;',
      'x' * 513,
    ]) {
      expect(TableQrContent.parse(bad), isNull, reason: '$bad');
    }
  });

  test('the host of the QR code is never part of the result', () {
    final parsed = TableQrContent.parse('https://evil.example/q/$token');
    expect(parsed, token);
    expect(parsed!.contains('evil'), isFalse);
  });
}
