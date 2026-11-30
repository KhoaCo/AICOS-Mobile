import '../services/request_id_generator.dart';
import 'main_operations.dart';

class MainCashAttempt {
  MainCashAttempt({
    required this.orderId,
    required this.branchId,
    required this.cashierId,
    required this.amount,
    required this.tendered,
    this.transfer = false,
  }) : requestId = RequestIdGenerator.next();
  final String orderId, branchId, cashierId, requestId;
  final int amount, tendered;

  /// A bank transfer the cashier confirmed in the bank app (no cash drawer), not cash handed over.
  final bool transfer;
}

class MainCashReceipt {
  MainCashReceipt.fromJson(JsonObject json, MainCashAttempt attempt)
    : payment = jsonObject(json['payment']),
      change = money(json['change']),
      tendered = attempt.tendered {
    if (payment['id'] is! String ||
        payment['transactionRef'] is! String ||
        payment['status'] != 'Succeeded' ||
        payment['method'] != (attempt.transfer ? 'Transfer' : 'Cash') ||
        payment['orderId'] != attempt.orderId ||
        payment['branchId'] != attempt.branchId ||
        payment['cashierUserId'] != attempt.cashierId ||
        payment['amount'] != attempt.amount ||
        json['change'] != attempt.tendered - attempt.amount) {
      throw const FormatException('Kết quả ghi nhận tiền mặt không khớp.');
    }
  }
  final JsonObject payment;
  final int change, tendered;
}
