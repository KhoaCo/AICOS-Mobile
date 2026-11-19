/// Customer and guest models. Field names follow the Backend responses used by the web app so a later API adapter maps them 1:1.
library;

/// A member account (`user` of `POST /api/v1/identity/auth/login` for role Customer).
class CustomerAccount {
  const CustomerAccount({
    required this.id,
    required this.fullName,
    required this.email,
    this.phone,
    this.taste = '',
  });

  final String id;
  final String fullName;
  final String email;
  final String? phone;

  /// Free text the customer writes about what they like (used for suggestions).
  final String taste;

  CustomerAccount copyWith({String? fullName, String? phone, String? taste}) =>
      CustomerAccount(
        id: id,
        fullName: fullName ?? this.fullName,
        email: email,
        phone: phone ?? this.phone,
        taste: taste ?? this.taste,
      );
}

/// A brand card of `GET /api/v1/identity/public/brands`.
class CustomerBrand {
  const CustomerBrand({
    required this.id,
    required this.code,
    required this.name,
    required this.description,
    required this.branchCount,
  });

  final String id;

  /// `tenantCode`, sent to `select-brand` and to the branch list.
  final String code;
  final String name;
  final String description;
  final int branchCount;
}

/// An active branch of `GET /api/v1/identity/branches/active?tenantCode=`.
class CustomerBranch {
  const CustomerBranch({
    required this.id,
    required this.name,
    required this.address,
    required this.openingTime,
    required this.closingTime,
    this.isOpen = true,
  });

  final String id;
  final String name;
  final String address;

  /// "07:00".
  final String openingTime;
  final String closingTime;

  /// False when the branch is paused by the brand (not about the time of day).
  final bool isOpen;
}

/// The table a guest scanned: `POST /api/v1/orders/qr/scan { qrToken }` answers the session; the token goes in `X-Table-Session`.
class TableSession {
  const TableSession({
    required this.sessionId,
    required this.sessionToken,
    required this.tableCode,
    required this.branch,
    required this.brandName,
  });

  final String sessionId;
  final String sessionToken;
  final String tableCode;
  final CustomerBranch branch;
  final String brandName;
}

/// One pickup window of `GET /api/v1/orders/pickup-slots/available?branchId=&date=`.
class PickupSlot {
  const PickupSlot({required this.start, required this.remaining});

  final DateTime start;

  /// Orders the branch can still take around this time.
  final int remaining;
}

/// A drink of the branch's best sellers (`GET /api/v1/orders/recommendations?branchId=`).
class BestSeller {
  const BestSeller({
    required this.productId,
    required this.soldLast30Days,
    this.orderedByMe = 0,
  });

  final String productId;
  final int soldLast30Days;

  /// How many times the signed-in member ordered it ("Gợi ý cho bạn").
  final int orderedByMe;
}
