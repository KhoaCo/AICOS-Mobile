enum StaffRole { waiter, cashier }

enum StaffPermission {
  tableView,
  orderCreate,
  orderChangeRequest,
  servingManage,
  paymentRequest,
  billPrint,
  paymentConfirm,
  billClose,
  tableOperations,
}

extension StaffPermissionDetails on StaffPermission {
  String get label => switch (this) {
    StaffPermission.tableView => 'Xem và quản lý bàn',
    StaffPermission.orderCreate => 'Tạo order',
    StaffPermission.orderChangeRequest => 'Yêu cầu sửa/hủy order',
    StaffPermission.servingManage => 'Nhận và phục vụ món',
    StaffPermission.paymentRequest => 'Yêu cầu thanh toán',
    StaffPermission.billPrint => 'Phát hành và in bill',
    StaffPermission.paymentConfirm => 'Xác nhận thanh toán',
    StaffPermission.billClose => 'Đóng bill',
    StaffPermission.tableOperations => 'Chuyển, ghép và tách bàn',
  };
}

extension StaffRoleDetails on StaffRole {
  String get label => switch (this) {
    StaffRole.waiter => 'Nhân viên phục vụ',
    StaffRole.cashier => 'Thu ngân',
  };

  Set<StaffPermission> get permissions => switch (this) {
    StaffRole.waiter => const {
      StaffPermission.tableView,
      StaffPermission.orderCreate,
      StaffPermission.orderChangeRequest,
      StaffPermission.servingManage,
      StaffPermission.paymentRequest,
    },
    StaffRole.cashier => const {
      StaffPermission.tableView,
      StaffPermission.orderCreate,
      StaffPermission.orderChangeRequest,
      StaffPermission.paymentRequest,
      StaffPermission.billPrint,
      StaffPermission.paymentConfirm,
      StaffPermission.billClose,
      StaffPermission.tableOperations,
    },
  };
}

class StaffSession {
  const StaffSession({
    required this.staffCode,
    required this.staffName,
    required this.role,
    required this.branchName,
    required this.shift,
  });

  final String staffCode;
  final String staffName;
  final StaffRole role;
  final String branchName;
  final StaffShift shift;

  bool can(StaffPermission permission) => role.permissions.contains(permission);

  StaffSession copyWith({String? branchName}) => StaffSession(
    staffCode: staffCode,
    staffName: staffName,
    role: role,
    branchName: branchName ?? this.branchName,
    shift: shift,
  );
}

class StaffShift {
  const StaffShift({
    required this.name,
    required this.startedAt,
    required this.endsAt,
  });

  final String name;
  final DateTime startedAt;
  final DateTime endsAt;

  factory StaffShift.current([DateTime? currentTime]) {
    final now = currentTime ?? DateTime.now();
    if (now.hour < 6) {
      return StaffShift(
        name: 'Ca Tối',
        startedAt: DateTime(now.year, now.month, now.day - 1, 22),
        endsAt: DateTime(now.year, now.month, now.day, 6),
      );
    }
    if (now.hour < 14) {
      return StaffShift(
        name: 'Ca Sáng',
        startedAt: DateTime(now.year, now.month, now.day, 6),
        endsAt: DateTime(now.year, now.month, now.day, 14),
      );
    }
    if (now.hour < 22) {
      return StaffShift(
        name: 'Ca Chiều',
        startedAt: DateTime(now.year, now.month, now.day, 14),
        endsAt: DateTime(now.year, now.month, now.day, 22),
      );
    }
    return StaffShift(
      name: 'Ca Tối',
      startedAt: DateTime(now.year, now.month, now.day, 22),
      endsAt: DateTime(now.year, now.month, now.day + 1, 6),
    );
  }

  Duration workedAt(DateTime now) => _clamp(now.difference(startedAt));

  Duration remainingAt(DateTime now) => _clamp(endsAt.difference(now));

  double progressAt(DateTime now) {
    final totalMinutes = endsAt.difference(startedAt).inMinutes;
    if (totalMinutes <= 0) return 0;
    return (workedAt(now).inMinutes / totalMinutes).clamp(0, 1);
  }

  Duration _clamp(Duration value) {
    final total = endsAt.difference(startedAt);
    if (value.isNegative) return Duration.zero;
    if (value > total) return total;
    return value;
  }
}
