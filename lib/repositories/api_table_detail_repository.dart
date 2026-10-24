import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/table_model.dart';
import '../services/authenticated_api_client.dart';
import 'table_detail_repository.dart';

class ApiTableDetailRepository extends ChangeNotifier
    implements TableDetailRepository {
  ApiTableDetailRepository({
    required TableModel initialTable,
    required AuthenticatedApiClient client,
  }) : _table = initialTable,
       _client = client;

  final AuthenticatedApiClient _client;
  TableModel _table;
  bool _isLoading = false;
  String? _loadError;

  @override
  TableModel get table => _table;

  @override
  bool get isLoading => _isLoading;

  @override
  String? get loadError => _loadError;

  @override
  bool get supportsMutations => false;

  @override
  Future<void> refresh() async {
    final sessionId = _table.activeSessionId;
    if (sessionId == null) {
      _loadError = 'Bàn chưa có phiên phục vụ đang mở.';
      notifyListeners();
      return;
    }
    _isLoading = true;
    _loadError = null;
    notifyListeners();
    try {
      final response = await _client.get(
        '/api/v1/orders/?sessionId=${Uri.encodeQueryComponent(sessionId)}',
      );
      if (response.statusCode != 200) {
        throw ApiRequestException(
          statusCode: response.statusCode,
          message: _problemMessage(response.body),
        );
      }
      _table = _table.copyWith(orders: _parseOrders(response.body));
    } on SessionExpiredException {
      rethrow;
    } on ApiRequestException catch (error) {
      _loadError = error.message;
    } on Object {
      _loadError = 'Dữ liệu chi tiết order không hợp lệ.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  static List<TableOrderRound> _parseOrders(String body) {
    final payload = jsonDecode(body);
    if (payload is! Map<String, dynamic> || payload['orders'] is! List) {
      throw const FormatException('Session orders are missing.');
    }
    return [for (final value in payload['orders'] as List) _parseOrder(value)];
  }

  static TableOrderRound _parseOrder(Object? value) {
    if (value is! Map<String, dynamic> || value['items'] is! List) {
      throw const FormatException('Invalid order.');
    }
    final code = value['orderCode'] as String?;
    final total = value['totalAmount'];
    final createdAt = DateTime.tryParse('${value['createdAt'] ?? ''}');
    if (code == null || total is! num) {
      throw const FormatException('Invalid order fields.');
    }
    final items = [for (final item in value['items'] as List) _parseItem(item)];
    final recordStatus = '${value['status']}'.toUpperCase() == 'CANCELLED'
        ? OrderRecordStatus.cancelled
        : OrderRecordStatus.active;
    return TableOrderRound(
      code: code.startsWith('#') ? code : '#$code',
      itemCount: items.fold(0, (sum, item) => sum + item.quantity),
      barStatus: _barStatus(items),
      amount: total.round(),
      orderedAt: _timeLabel(createdAt),
      sentToBarAt: _timeLabel(createdAt),
      items: items,
      recordStatus: recordStatus,
    );
  }

  static OrderItem _parseItem(Object? value) {
    if (value is! Map<String, dynamic> || value['options'] is! List) {
      throw const FormatException('Invalid order item.');
    }
    final name = value['productName'] as String?;
    final quantity = value['quantity'];
    final unitPrice = value['unitPrice'];
    if (name == null || quantity is! int || unitPrice is! num) {
      throw const FormatException('Invalid order item fields.');
    }
    final options = <String>[
      if (value['variantName'] case final String variant) 'Size $variant',
    ];
    var optionTotal = 0;
    for (final optionValue in value['options'] as List) {
      if (optionValue is! Map<String, dynamic>) {
        throw const FormatException('Invalid order option.');
      }
      final optionName = optionValue['name'] as String?;
      final extraPrice = optionValue['extraPrice'];
      if (optionName == null || extraPrice is! num) {
        throw const FormatException('Invalid order option fields.');
      }
      options.add(optionName);
      optionTotal += extraPrice.round();
    }
    return OrderItem(
      name: name,
      quantity: quantity,
      unitPrice: unitPrice.round() + optionTotal,
      options: options.join(' · '),
      status: _itemStatus('${value['status']}'),
      note: value['note'] as String?,
    );
  }

  static OrderItemStatus _itemStatus(String value) =>
      switch (value.toUpperCase()) {
        'PREPARING' => OrderItemStatus.preparing,
        'READY' => OrderItemStatus.ready,
        'SERVING' => OrderItemStatus.serving,
        'SERVED' => OrderItemStatus.served,
        'CANCELLED' => OrderItemStatus.cancelled,
        _ => OrderItemStatus.waiting,
      };

  static BarOrderStatus _barStatus(List<OrderItem> items) {
    final active = items
        .where((item) => item.status != OrderItemStatus.cancelled)
        .toList();
    if (active.isNotEmpty &&
        active.every(
          (item) =>
              item.status == OrderItemStatus.ready ||
              item.status == OrderItemStatus.serving ||
              item.status == OrderItemStatus.served,
        )) {
      return BarOrderStatus.completed;
    }
    if (active.any((item) => item.status == OrderItemStatus.preparing)) {
      return BarOrderStatus.preparing;
    }
    return BarOrderStatus.waiting;
  }

  static String _timeLabel(DateTime? value) {
    if (value == null) return '--:--';
    return '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
  }

  static String _problemMessage(String body) {
    try {
      final payload = jsonDecode(body);
      if (payload is Map<String, dynamic>) {
        return payload['detail'] as String? ??
            payload['title'] as String? ??
            'Không thể tải chi tiết order.';
      }
    } on FormatException {
      // Use fallback.
    }
    return 'Không thể tải chi tiết order.';
  }
}
