import '../models/main_operations.dart';
import '../models/session_discount.dart';
import 'main_session_discount_repository.dart';

/// The manual discount of one takeaway or counter order, through the Backend's order discount contract.
///
/// It is the table discount with another address: the same request key kept until an answer comes, the same checks before sending,
/// and amounts that are always read back from the Backend. The second constructor argument ([sessionId]) is the order id.
class MainOrderDiscountRepository extends MainSessionDiscountRepository {
  MainOrderDiscountRepository(
    super.operations,
    super.sessionId,
    super.branchId,
  );

  String get orderId => sessionId;

  @override
  String get path => '/api/v1/orders/$orderId/manual-discount';

  @override
  SessionDiscount parse(Object? value) {
    final json = jsonObject(value);
    if (json['orderId'] != orderId || json['branchId'] != branchId) {
      throw const FormatException('Giảm giá không khớp đơn hoặc chi nhánh.');
    }
    return SessionDiscount.fromOrderJson(json);
  }
}
