import '../models/order_creation_models.dart';
import '../models/order_draft.dart';

class OrderDraftRepository {
  OrderDraftRepository._();

  static final instance = OrderDraftRepository._();

  final Map<String, OrderDraft> _drafts = {};

  OrderDraft? findByTable(String tableCode) => _drafts[tableCode];

  void save({
    required String tableCode,
    required int guestCount,
    required List<CartItem> items,
    String? requestId,
    String? requestSignature,
    String? customerName,
  }) {
    if (items.isEmpty) {
      delete(tableCode);
      return;
    }
    _drafts[tableCode] = OrderDraft(
      tableCode: tableCode,
      guestCount: guestCount,
      items: List.unmodifiable(items),
      updatedAt: DateTime.now(),
      requestId: requestId,
      requestSignature: requestSignature,
      customerName: customerName,
    );
  }

  void delete(String tableCode) => _drafts.remove(tableCode);

  void reset() => _drafts.clear();
}
