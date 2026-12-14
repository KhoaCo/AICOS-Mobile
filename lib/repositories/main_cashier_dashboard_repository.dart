import '../models/authentication_models.dart';
import '../models/cashier_dashboard_data.dart';
import '../models/main_operations.dart';
import '../models/session_backend_bill.dart';
import 'main_cashier_shift_repository.dart';
import 'main_operations_repository.dart';

/// Read-only composition of existing owned APIs. Never creates a Bill or shift.
class MainCashierDashboardRepository {
  MainCashierDashboardRepository(this.operations, this.branchId)
    : actor = operations.identity.user?.id ?? '',
      shifts = MainCashierShiftRepository(operations.identity, branchId);
  final MainOperationsRepository operations;
  final String branchId;
  final MainCashierShiftRepository shifts;
  final String actor;

  void authorize() {
    final user = operations.identity.user;
    // Reads stay open while mustChangePassword is true (Backend only blocks cash
    // collection). The shell prompts for a password change separately.
    if (user?.canOperateCounter != true) {
      throw const AuthenticationException(
        'Tài khoản chưa có quyền thu ngân.',
      );
    }
    if (user!.id != actor) {
      throw const AuthenticationException(
        'Phiên đăng nhập không khớp tài khoản đang mở.',
      );
    }
    if (user.branchId != null &&
        user.branchId!.toLowerCase() != branchId.toLowerCase()) {
      throw const AuthenticationException(
        'Tài khoản không được xem thu ngân tại chi nhánh này.',
      );
    }
  }

  Future<List<JsonObject>> readShifts() async {
    authorize();
    final rows = await shifts.shifts();
    for (final row in rows) {
      if (!{'OPEN', 'CLOSED'}.contains(row['status']) ||
          DateTime.tryParse(row['openedAtUtc']?.toString() ?? '') == null) {
        throw const FormatException('Trạng thái ca chưa xác minh.');
      }
      final opening = wholeVnd(row['openingCash']),
          cash = wholeVnd(row['cashCollected']);
      final expected = wholeVnd(row['expectedCash']);
      if (row['status'] == 'OPEN' && expected != opening + cash) {
        throw const FormatException('Số tiền trong ca chưa khớp.');
      }
    }
    return rows;
  }

  Future<CashierCollections> collections(CashierPeriod period) async {
    authorize();
    final row = jsonObject(
      await operations.identity.request(
        'GET',
        Uri(
          path: '/api/v1/reporting/collections',
          queryParameters: {
            'branchId': branchId,
            'from': period.from.toIso8601String(),
            'to': period.to.toIso8601String(),
          },
        ).toString(),
      ),
    );
    return CashierCollections.fromJson(row, branchId, period);
  }

  Future<List<MainTableSession>> sessions() {
    authorize();
    return operations.sessions(branchId);
  }

  Future<CashierPendingBill?> bill(MainTableSession session) async {
    authorize();
    final bill = SessionBackendBill.fromJson(
      jsonObject(
        await operations.identity.request(
          'GET',
          '/api/v1/payments/bills?sessionId=${Uri.encodeQueryComponent(session.id)}',
        ),
      ),
    );
    if (bill.sessionId != session.id ||
        bill.branchId != branchId ||
        bill.quote['tableId'] != session.tableId) {
      throw const FormatException(
        'Bill không thuộc phiên hoặc chi nhánh đã chọn.',
      );
    }
    return bill.paid ? null : CashierPendingBill(bill, session.openedAt);
  }

  Future<JsonObject> capabilities() async {
    authorize();
    return jsonObject(
      await operations.identity.request(
        'GET',
        '/api/v1/orders/staff/capabilities',
      ),
    );
  }

  Future<List<JsonObject>> transfers() async {
    authorize();
    final rows = jsonObjects(
      await operations.identity.request(
        'GET',
        '/api/v1/orders/qr/transfers?branchId=${Uri.encodeQueryComponent(branchId)}',
      ),
    );
    if (rows.any((row) => row['branchId'] != branchId)) {
      throw const FormatException('Lịch sử chuyển bàn sai chi nhánh.');
    }
    return rows;
  }
}
