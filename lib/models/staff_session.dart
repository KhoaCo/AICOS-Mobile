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
  });

  final String staffCode;
  final String staffName;
  final StaffRole role;

  bool can(StaffPermission permission) => role.permissions.contains(permission);
}
