import 'dart:convert';
import '../models/order_creation_models.dart';
import '../services/request_id_generator.dart';

/// One request identity per unchanged cart, restorable from the local draft.
class OrderRequestIdentity {
  OrderRequestIdentity({String? id, String? signature})
    : _id = id,
      _signature = signature;
  String? _id, _signature;
  String? get id => _id;
  String? get signature => _signature;

  String forCart({
    required String scope,
    required int guests,
    required String customerName,
    required List<CartItem> items,
    String customer = '',
  }) {
    final lines =
        items
            .map((item) => jsonEncode([item.configurationKey, item.quantity]))
            .toList()
          ..sort();
    // `customer` (phone, linked member, voucher) joins the signature only when given, so the phone app's identities stay as they were.
    final next = jsonEncode([
      scope,
      guests,
      customerName,
      lines,
      if (customer.isNotEmpty) customer,
    ]);
    if (_id == null || _signature != next) {
      _id = RequestIdGenerator.next();
      _signature = next;
    }
    return _id!;
  }

  void clear() {
    _id = null;
    _signature = null;
  }
}
