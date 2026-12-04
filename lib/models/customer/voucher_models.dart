import '../../utils/display_formatters.dart';

/// A voucher the member owns at the brand in use (`GET /customers/me/vouchers`). Only an owned, active voucher can go with an order.
class MemberVoucher {
  const MemberVoucher({
    required this.id,
    required this.code,
    required this.label,
    required this.minOrder,
    required this.expiresAt,
    required this.usable,
  });
  final String id, code, label;
  final int minOrder;
  final DateTime? expiresAt;
  final bool usable;

  String get minOrderText =>
      minOrder <= 0 ? 'Dùng cho mọi đơn' : 'Cho đơn từ ${formatVnd(minOrder)}';
}

/// A voucher to hunt (`GET /customers/vouchers/hunt`): the member pays [requiredOrders] orders of at least [perOrder] since [countFrom],
/// then claims a personal code. Nothing is owned before the claim.
class HuntVoucher {
  const HuntVoucher({
    required this.id,
    required this.label,
    required this.minOrder,
    required this.expiresAt,
    required this.requiredOrders,
    required this.perOrder,
    required this.countFrom,
    required this.counted,
    required this.claimed,
    required this.claimedCode,
    required this.canClaim,
  });
  final String id, label;
  final int minOrder, requiredOrders, perOrder, counted;
  final DateTime? expiresAt, countFrom;
  final bool claimed, canClaim;
  final String? claimedCode;

  /// "2/3 đơn" toward the claim.
  String get progressText =>
      '${counted > requiredOrders ? requiredOrders : counted}/$requiredOrders đơn';

  String get ruleText => [
    if (requiredOrders > 0)
      'Hoàn tất $requiredOrders đơn${perOrder > 0 ? ' từ ${formatVnd(perOrder)} mỗi đơn' : ''}',
    if (minOrder > 0) 'dùng cho đơn từ ${formatVnd(minOrder)}',
  ].join(', ');
}

/// The server's preview of a voucher on an amount (`POST /customers/vouchers/validate`). The order itself is priced again when it is saved.
class VoucherQuote {
  const VoucherQuote({
    required this.code,
    required this.discount,
    required this.amountToPay,
  });
  final String code;
  final int discount, amountToPay;
}

