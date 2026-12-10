import 'main_operations.dart';

/// The digits of a phone number as the counter compares them: spaces, dots, dashes and brackets are dropped, and a leading `+84` or `84`
/// is read as the local `0` (so "+84 901 234 567" and "0901234567" are the same number).
String normalizePhone(String raw) {
  var digits = raw.replaceAll(RegExp(r'[^0-9+]'), '');
  if (digits.startsWith('+')) {
    digits = digits.substring(1);
    if (digits.startsWith('84') && digits.length >= 10) {
      digits = '0${digits.substring(2)}';
    }
  } else if (digits.startsWith('84') && digits.length >= 11) {
    digits = '0${digits.substring(2)}';
  }
  return digits.replaceAll('+', '');
}

/// A member of the brand, found by phone at the counter (`GET /api/v1/customers?search=`).
class MainCustomerMatch {
  const MainCustomerMatch({
    required this.userId,
    required this.name,
    required this.phone,
    required this.tier,
    required this.points,
  });

  factory MainCustomerMatch.fromJson(JsonObject json) => MainCustomerMatch(
    userId: json['userId'] as String,
    name: (json['fullName'] as String?)?.trim() ?? '',
    phone: json['phone'] as String?,
    tier: json['tier'] as String? ?? 'Member',
    points: (json['pointsBalance'] as num?)?.toInt() ?? 0,
  );

  /// The id an order is linked to (the member's account), the same one the member's own orders carry.
  final String userId;
  final String name;
  final String? phone;
  final String tier;
  final int points;

  String get tierLabel => switch (tier) {
    'Silver' => 'Hạng Bạc',
    'Gold' => 'Hạng Vàng',
    _ => 'Thành viên',
  };
}

/// What the Backend says a voucher takes off an order of `orderAmount` (`POST /api/v1/customers/vouchers/validate`).
class MainVoucherQuote {
  const MainVoucherQuote({
    required this.code,
    required this.orderAmount,
    required this.discount,
    required this.amountToPay,
  });

  factory MainVoucherQuote.fromJson(JsonObject json) => MainVoucherQuote(
    code: json['code'] as String,
    orderAmount: (json['orderAmount'] as num).round(),
    discount: (json['discount'] as num).round(),
    amountToPay: (json['amountToPay'] as num).round(),
  );

  final String code;
  final int orderAmount, discount, amountToPay;
}
