class MainCup {
  MainCup.fromJson(Map<String, dynamic> json)
    : productName = json['productName'] as String?,
      data = Map<String, dynamic>.from(json['cup'] as Map),
      claim = json['claim'] == null
          ? null
          : Map<String, dynamic>.from(json['claim'] as Map),
      route = json['route'] == null
          ? null
          : Map<String, dynamic>.from(json['route'] as Map);

  final Map<String, dynamic> data;
  final String? productName;
  final Map<String, dynamic>? claim;
  final Map<String, dynamic>? route;
  String? get destinationTable => route?['currentTableCode'] as String?;
  int? get routeVersion => route?['routeVersion'] as int?;
  bool get transferPending => route?['transferOperationId'] != null;
  String get id => data['id'] as String;
  int get index => data['orderCupIndex'] as int;
  int get version => data['version'] as int;
  int get cycle => data['preparationCycle'] as int;
  String get preparation => data['preparation'] as String;
  String get service => data['service'] as String;
  String? get owner => claim?['ownerUserId'] as String?;
  DateTime? get expiresAt =>
      DateTime.tryParse('${claim?['leaseExpiresAtUtc']}');
  bool overdue(DateTime serverTime) =>
      {'Reserved', 'Carrying', 'Review'}.contains(service) &&
      expiresAt != null &&
      !expiresAt!.isAfter(serverTime);

  /// Seconds the current custody has left at `serverTime`, or null when nobody holds the cup.
  int? secondsLeft(DateTime serverTime) {
    if (!{'Reserved', 'Carrying'}.contains(service) || expiresAt == null) {
      return null;
    }
    final left = expiresAt!.difference(serverTime).inSeconds;
    return left < 0 ? 0 : left;
  }

  /// A cup in review, or whose lease ran out, can only be resolved by a manager.
  bool needsManager(DateTime serverTime) =>
      service == 'Review' || overdue(serverTime);
  String get label => switch (service) {
    'Waiting' => preparation == 'Brewing' ? 'Đang pha' : 'Chờ pha',
    'Available' => 'Sẵn sàng nhận',
    'Reserved' => 'Đã có người nhận',
    'Carrying' => 'Đang mang cho khách',
    'Served' => 'Đã giao',
    _ => 'Cần quản lý kiểm tra',
  };
}

class MainCupSnapshot {
  MainCupSnapshot.fromJson(
    Map<String, dynamic> json, {
    this.ownerNames = const {},
  }) : cups = (json['cups'] as List)
           .map((e) => MainCup.fromJson(Map<String, dynamic>.from(e as Map)))
           .toList(),
       serverTime = DateTime.parse(json['serverTimeUtc'] as String),
       hold = json['recoveryHoldReason'] as String?,
       leaseApproved = json['leasePolicyApproved'] == true,
       eligible = json['eligibleForBar'] == true;
  final List<MainCup> cups;
  final DateTime serverTime;
  final String? hold;
  final bool leaseApproved;
  final bool eligible;
  final Map<String, String> ownerNames;
}
