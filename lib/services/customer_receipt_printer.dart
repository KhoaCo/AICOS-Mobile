import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

abstract final class CustomerReceiptPrinter {
  static const channel = MethodChannel('aicos/customer_receipt');
  static Future<void> printHtml(String html) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      throw UnsupportedError('Chưa có adapter in cho nền tảng này.');
    }
    final result = await channel.invokeMethod<String>('printK80', {
      'html': html,
    });
    if (result != 'dialog_opened') {
      throw const FormatException('Chưa mở được hộp thoại in.');
    }
  }
}
