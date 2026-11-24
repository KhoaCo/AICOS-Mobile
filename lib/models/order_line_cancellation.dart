import 'main_operations.dart';
import 'order_cancellation.dart';

/// One order line as Backend reports it for line cancellation. `quantity` is the effective quantity.
class LineCancellationItem {
  LineCancellationItem.fromJson(JsonObject json)
    : id = json['itemId'] as String,
      name = json['productName'] as String,
      optionsText = json['optionsText'] as String?,
      note = json['note'] as String?,
      quantity = json['quantity'] as int,
      originalQuantity = json['originalQuantity'] as int?,
      unitPrice = wholeVnd(json['unitPrice']) {
    if (id.isEmpty ||
        name.isEmpty ||
        quantity < 1 ||
        unitPrice < 0 ||
        originalQuantity != null && originalQuantity! <= quantity) {
      throw const FormatException('Dòng món không hợp lệ.');
    }
  }

  final String id, name;
  final String? optionsText, note;
  final int quantity, unitPrice;
  final int? originalQuantity;

  /// "đã hủy bớt từ 3" when this line was reduced before.
  bool get reduced => originalQuantity != null;
}

class LineCancellationView {
  LineCancellationView.fromJson(JsonObject json)
    : orderId = json['orderId'] as String,
      branchId = json['branchId'] as String,
      sessionId = json['sessionId'] as String?,
      code = json['orderCode'] as String,
      fingerprint = json['fingerprint'] as String,
      canRequest = json['canRequest'] as bool,
      reasonCode = json['reasonCode'] as String?,
      items = [
        for (final i in (json['items'] as List? ?? const []))
          LineCancellationItem.fromJson(jsonObject(i)),
      ],
      operation = json['operation'] == null
          ? null
          : OrderCancellationOperation.fromJson(jsonObject(json['operation'])) {
    if (!RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(fingerprint) ||
        items.map((i) => i.id).toSet().length != items.length ||
        canRequest &&
            (sessionId == null ||
                reasonCode != null ||
                items.fold<int>(0, (sum, i) => sum + i.quantity) < 2 ||
                operation?.active == true)) {
      throw const FormatException('Chưa xác minh được điều kiện hủy bớt món.');
    }
  }

  final String orderId, branchId, code, fingerprint;
  final String? sessionId, reasonCode;
  final bool canRequest;
  final List<LineCancellationItem> items;
  final OrderCancellationOperation? operation;

  int get totalQuantity => items.fold(0, (sum, i) => sum + i.quantity);
}
