/// Points, vouchers and notifications of a member at one brand (`/api/v1/customers/me/*`).
library;

enum LoyaltyTier { member, silver, gold }

extension LoyaltyTierLabel on LoyaltyTier {
  String get label => switch (this) {
    LoyaltyTier.member => 'Thành viên',
    LoyaltyTier.silver => 'Bạc',
    LoyaltyTier.gold => 'Vàng',
  };
}

/// `GET /api/v1/customers/me/loyalty`.
class LoyaltySummary {
  const LoyaltySummary({
    required this.points,
    required this.tier,
    required this.pointsToNextTier,
    required this.minPointsToRedeem,
    required this.redeemValuePerPoint,
    required this.amountPerPoint,
    required this.history,
  });

  final int points;
  final LoyaltyTier tier;

  /// Null at the top tier.
  final int? pointsToNextTier;
  final int minPointsToRedeem;
  final int redeemValuePerPoint;

  /// Money for one point (10.000đ by default).
  final int amountPerPoint;
  final List<LoyaltyEntry> history;

  LoyaltyTier? get nextTier => switch (tier) {
    LoyaltyTier.member => LoyaltyTier.silver,
    LoyaltyTier.silver => LoyaltyTier.gold,
    LoyaltyTier.gold => null,
  };
}

class LoyaltyEntry {
  const LoyaltyEntry({
    required this.points,
    required this.note,
    required this.at,
  });

  /// Positive when earned, negative when redeemed or taken back.
  final int points;
  final String note;
  final DateTime at;
}

/// A voucher the member holds (`GET /api/v1/customers/me/vouchers`).
class CustomerVoucher {
  const CustomerVoucher({
    required this.id,
    required this.code,
    required this.percent,
    required this.value,
    required this.minOrder,
    required this.expiresAt,
  });

  final String id;
  final String code;

  /// True for "Giảm 10%", false for "Giảm 20.000đ".
  final bool percent;
  final int value;
  final int minOrder;
  final DateTime expiresAt;

  int discountFor(int amount) {
    if (amount < minOrder) return 0;
    final off = percent ? amount * value ~/ 100 : value;
    return off > amount ? amount : off;
  }
}

/// A voucher to hunt: N paid orders of at least X since a date (`GET /api/v1/customers/vouchers/hunt`).
class HuntVoucher {
  const HuntVoucher({
    required this.id,
    required this.title,
    required this.requiredOrders,
    required this.minPerOrder,
    required this.ordersDone,
    required this.claimed,
  });

  final String id;
  final String title;
  final int requiredOrders;
  final int minPerOrder;
  final int ordersDone;
  final bool claimed;

  bool get claimable => !claimed && ordersDone >= requiredOrders;
}

/// `GET /api/v1/customers/me/notifications`.
class CustomerNotification {
  const CustomerNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.at,
    this.read = false,
  });

  final String id;
  final String title;
  final String body;
  final DateTime at;
  final bool read;
}
