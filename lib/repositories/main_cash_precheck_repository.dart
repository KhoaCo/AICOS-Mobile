import '../models/authentication_models.dart';
import '../models/main_operations.dart';
import 'main_operations_repository.dart';

class CashPrecheckResult {
  const CashPrecheckResult(this.allowed, this.needsOpenShift);
  final bool allowed, needsOpenShift;
}

class MainCashPrecheckRepository {
  MainCashPrecheckRepository(this.operations, this.branchId);
  final MainOperationsRepository operations;
  final String branchId;

  Future<CashPrecheckResult> check() async {
    final identity = operations.identity;
    final actor = identity.user;
    if (actor?.canOperateCounter != true ||
        actor!.mustChangePassword ||
        actor.branchId != null && actor.branchId != branchId) {
      throw const AuthenticationException(
        'Tài khoản chưa có quyền thu tiền tại chi nhánh này.',
      );
    }
    final value = jsonObject(
      await identity.request(
        'GET',
        '/api/v1/payments/cashier-shifts/cash-precheck?branchId=${Uri.encodeQueryComponent(branchId)}',
      ),
    );
    if (identity.user?.id != actor.id ||
        identity.user?.branchId != actor.branchId ||
        identity.user?.canOperateCounter != true ||
        identity.user?.mustChangePassword != false ||
        value['cashierId'] != actor.id ||
        value['branchId'] != branchId) {
      throw const AuthenticationException(
        'Tài khoản hoặc chi nhánh đã thay đổi. Hãy đăng nhập lại.',
      );
    }
    final allowed = value['allowed'],
        required = value['requiresOpenShift'],
        status = value['shiftStatus'],
        reason = value['reasonCode'];
    if (allowed is! bool ||
        required is! bool ||
        (allowed
            ? reason != 'cashier.allowed' ||
                  status != (required ? 'OPEN' : 'NOT_REQUIRED')
            : !required ||
                  !(reason == 'cashier.open_shift_required' &&
                          {'MISSING', 'CLOSED'}.contains(status) ||
                      reason == 'cashier.shift_unavailable' &&
                          status == 'UNAVAILABLE'))) {
      throw const AuthenticationException(
        'Chưa xác minh được điều kiện thu tiền mặt. Vui lòng thử lại.',
      );
    }
    return CashPrecheckResult(
      allowed,
      !allowed && reason == 'cashier.open_shift_required',
    );
  }
}
