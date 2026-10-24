import 'dart:convert';

import '../models/order_creation_models.dart';
import '../models/table_model.dart';
import '../services/authenticated_api_client.dart';
import 'order_repository.dart';
import 'table_repository.dart';

class ApiOrderRepository implements OrderRepository {
  const ApiOrderRepository({
    required AuthenticatedApiClient client,
    required TableMapRepository tables,
  }) : _client = client,
       _tables = tables;

  final AuthenticatedApiClient _client;
  final TableMapRepository _tables;

  @override
  Future<OrderSubmissionResult> submit({
    required String tableCode,
    required int guestCount,
    required List<CartItem> items,
    required String requestId,
  }) async {
    if (items.isEmpty) {
      throw const OrderSubmissionException('Giỏ hàng đang trống.');
    }
    var table = _tables.findByCode(tableCode);
    if (table == null || table.status == TableStatus.cleaning) {
      throw const OrderSubmissionException('Bàn không hợp lệ để tạo order.');
    }
    if (table.status == TableStatus.vacant &&
        (guestCount < 1 || guestCount > table.seatCount)) {
      throw const OrderSubmissionException(
        'Số khách không phù hợp sức chứa của bàn.',
      );
    }
    _validateItems(items);

    final sessionId = table.activeSessionId ?? await _openSession(table);
    if (sessionId == null) {
      throw const OrderSubmissionException(
        'Không lấy được phiên phục vụ vừa mở. Vui lòng tải lại sơ đồ bàn.',
      );
    }

    final response = await _client.post(
      '/api/v1/orders/',
      body: {
        'requestId': requestId,
        'orderType': 'DINE_IN',
        'sessionId': sessionId,
        'pickupTime': null,
        'items': [
          for (final item in items)
            {
              'variantId': item.size.id,
              'quantity': item.quantity,
              'note': item.note.trim().isEmpty ? null : item.note.trim(),
              'optionIds': item.selectedOptionIds,
            },
        ],
      },
    );
    if (response.statusCode != 201) {
      throw OrderSubmissionException(
        _problemMessage(response.body, fallback: 'Không thể tạo order.'),
      );
    }

    final payload = _decodeObject(response.body);
    final orderCode = payload['orderCode'] as String?;
    if (orderCode == null) {
      throw const OrderSubmissionException(
        'Backend đã phản hồi nhưng thiếu mã order.',
      );
    }
    await _tables.refresh();
    return OrderSubmissionResult(
      orderCode: orderCode.startsWith('#') ? orderCode : '#$orderCode',
      tableCode: tableCode,
    );
  }

  Future<String?> _openSession(TableModel table) async {
    if (table.id == null) {
      throw const OrderSubmissionException('Bàn chưa có ID Backend.');
    }
    final response = await _client.post(
      '/api/v1/tables/sessions',
      body: {'tableId': table.id},
    );
    if (response.statusCode == 409) {
      await _tables.refresh();
      return _tables.findByCode(table.code)?.activeSessionId;
    }
    if (response.statusCode != 201) {
      throw OrderSubmissionException(
        _problemMessage(
          response.body,
          fallback: 'Không thể mở phiên phục vụ cho bàn ${table.code}.',
        ),
      );
    }
    final sessionId = _decodeObject(response.body)['id'] as String?;
    await _tables.refresh();
    return sessionId;
  }

  static void _validateItems(List<CartItem> items) {
    for (final item in items) {
      if (item.size.id == null) {
        throw OrderSubmissionException(
          'Món ${item.product.name} chưa có variant ID từ Backend.',
        );
      }
      if (item.toppings.any((topping) => topping.quantity != 1)) {
        throw OrderSubmissionException(
          'Topping của ${item.product.name} chỉ được chọn một lần.',
        );
      }
      for (final group in item.product.optionGroups) {
        final selected = group.options
            .where((option) => item.selectedOptionIds.contains(option.id))
            .length;
        if (selected < group.minSelect || selected > group.maxSelect) {
          throw OrderSubmissionException(
            'Tùy chọn của ${item.product.name} chưa đúng yêu cầu.',
          );
        }
      }
    }
  }

  static Map<String, dynamic> _decodeObject(String body) {
    try {
      final value = jsonDecode(body);
      if (value is Map<String, dynamic>) return value;
    } on FormatException {
      // Handled by the caller as an invalid response.
    }
    return const {};
  }

  static String _problemMessage(String body, {required String fallback}) {
    final payload = _decodeObject(body);
    return payload['detail'] as String? ??
        payload['title'] as String? ??
        fallback;
  }
}
