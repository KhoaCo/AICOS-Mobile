import 'package:flutter/foundation.dart';

import '../models/authentication_models.dart';
import '../models/main_operations.dart';
import '../models/table_model.dart';
import '../utils/display_formatters.dart';
import 'main_operations_repository.dart';
import 'table_detail_repository.dart';

class MainTableDetailRepository extends ChangeNotifier
    implements TableDetailRepository {
  MainTableDetailRepository(this.source, this.diningTable)
    : _table = diningTable.presentation();
  final MainOperationsRepository source;
  MainDiningTable diningTable;
  TableModel _table;
  final Map<String, String> orderIds = {};
  int? total, due, paid;

  /// Derived only when the lines add up to the Ordering total: the sum of the line prices, and what the discount took off it.
  int? subtotal, discount;
  final Map<String, MainOrder> operationOrders = {};
  String? sessionId;
  bool sessionVerified = false;
  bool checkoutLocked = false;
  bool _disposed = false;
  @override
  TableModel get table => _table;
  @override
  bool isLoading = false;
  @override
  String? loadError;
  @override
  bool get supportsMutations => false;

  Future<void> serveRound(String orderCode) async {
    if (source.identity.user?.canOperateCounter != true ||
        source.identity.user?.mustChangePassword != false) {
      throw const AuthenticationException(
        'Tài khoản chưa đủ quyền xác nhận phục vụ.',
      );
    }
    final expectedSession = sessionId;
    final expectedOrder = orderIds[orderCode];
    if (expectedSession == null ||
        expectedOrder == null ||
        isLoading ||
        !sessionVerified) {
      throw const AuthenticationException(
        'Phiên bàn chưa sẵn sàng. Vui lòng tải lại.',
      );
    }
    await refresh();
    if (loadError != null ||
        sessionId != expectedSession ||
        orderIds[orderCode] != expectedOrder) {
      throw const AuthenticationException(
        'Phiên bàn hoặc lượt gọi món đã thay đổi. Vui lòng tải lại.',
      );
    }
    final current = await source.order(expectedOrder, resolveActor: false);
    if (current.tableId != diningTable.id ||
        current.branchId != diningTable.branchId ||
        current.fulfillmentMode != 'WholeOrder') {
      throw const AuthenticationException(
        'Cần xử lý theo đúng phiên bàn và luồng từng ly.',
      );
    }
    if (current.deliveredAt != null && !current.isVoid) return;
    if (!current.canDeliver) {
      throw const AuthenticationException(
        'Món chưa sẵn sàng hoặc đã được xử lý.',
      );
    }
    try {
      await source.deliver(expectedOrder);
    } finally {
      await refresh();
    }
  }

  @override
  Future<void> refresh() async {
    if (_disposed || isLoading) return;
    isLoading = true;
    loadError = null;
    notifyListeners();
    try {
      final currentTable = await source.table(
        diningTable.id,
        diningTable.branchId,
      );
      final sessions = await source.sessions(diningTable.branchId);
      final session = sessions
          .where((s) => s.tableId == diningTable.id)
          .firstOrNull;
      final bill = session == null ? null : await source.bill(session.id);
      if (bill?['sessionId'] != null && bill!['sessionId'] != session?.id) {
        throw const AuthenticationException(
          'Dữ liệu hóa đơn không khớp phiên bàn.',
        );
      }
      final rounds = bill == null
          ? <JsonObject>[]
          : jsonObjects(bill['orders']);
      final names = await source.actors.names(
        rounds.map((r) => r['cashierId']).whereType<String>(),
      );
      final metadata = <String, MainOrder>{};
      // Optional notes are absent in older session-bill DTOs. Bound concurrent reads.
      for (var i = 0; i < rounds.length; i += 5) {
        await Future.wait(
          rounds.skip(i).take(5).map((round) async {
            try {
              final order = await source.order(
                round['orderId'] as String,
                resolveActor: false,
              );
              if (order.tableId == diningTable.id &&
                  (order.branchId == null ||
                      order.branchId == diningTable.branchId)) {
                metadata[order.id] = order;
              }
            } on SessionExpiredException {
              rethrow;
            } catch (_) {
              /* Optional metadata must not hide the actual table/session. */
            }
          }),
        );
      }
      if (_disposed) return;
      diningTable = currentTable;
      sessionId = session?.id;
      sessionVerified = session != null && bill?['sessionId'] == session.id;
      checkoutLocked = bill?['checkoutLocked'] == true;
      orderIds.clear();
      operationOrders
        ..clear()
        ..addAll(metadata);
      final orders = rounds.map((round) {
        final code = round['orderCode'] as String;
        orderIds[code] = round['orderId'] as String;
        final status = round['status'] as String;
        final cancelled = {
          'Cancelled',
          'NoShow',
          'Unfulfillable',
        }.contains(status);
        final delivered = round['deliveredAtUtc'] != null;
        final items = jsonObjects(round['items']);
        return TableOrderRound(
          cancellationPending: round['cancellationPending'] == true,
          createdAt: DateTime.tryParse(round['createdAtUtc']?.toString() ?? ''),
          readyAt: DateTime.tryParse(round['readyAtUtc']?.toString() ?? ''),
          deliveredAt: DateTime.tryParse(
            round['deliveredAtUtc']?.toString() ?? '',
          ),
          sourceLabel: round['cashierId'] != null
              ? 'Nhân viên'
              : round['customerId'] != null
              ? 'QR'
              : 'Chưa rõ nguồn',
          fulfillmentMode:
              metadata[round['orderId']]?.fulfillmentMode ?? 'WholeOrder',
          servingLabel:
              (metadata[round['orderId']]?.fulfillmentMode ?? 'WholeOrder') !=
                  'WholeOrder'
              ? 'Theo dõi từng ly'
              : delivered
              ? 'Đã phục vụ'
              : status == 'Ready'
              ? 'Chờ phục vụ'
              : 'Chưa sẵn sàng',
          code: code,
          itemCount: items.fold(
            0,
            (sum, item) => sum + (item['quantity'] as int),
          ),
          barStatus: switch (status) {
            'Preparing' => BarOrderStatus.preparing,
            'Ready' || 'Completed' => BarOrderStatus.completed,
            _ => BarOrderStatus.waiting,
          },
          amount: money(round['finalAmount']),
          orderedAt: mainTime(
            DateTime.parse(round['createdAtUtc'] as String).toLocal(),
          ),
          orderedBy: round['cashierId'] == null
              ? null
              : names[round['cashierId']] ?? 'Chưa có tên nhân viên',
          barCompletedAt: round['readyAtUtc'] == null
              ? null
              : mainTime(
                  DateTime.parse(round['readyAtUtc'] as String).toLocal(),
                ),
          recordStatus: cancelled
              ? OrderRecordStatus.cancelled
              : OrderRecordStatus.active,
          items: items
              .map(
                (item) => OrderItem(
                  name: item['productName'] as String,
                  quantity: item['quantity'] as int,
                  unitPrice: money(item['unitPrice']),
                  options: jsonObjects(
                    item['options'] ?? [],
                  ).map((o) => o['name']).join(' · '),
                  note: item['note'] as String?,
                  imageUrl: item['imageUrl'] as String?,
                  statusKnown: cancelled || delivered,
                  status: cancelled
                      ? OrderItemStatus.cancelled
                      : delivered
                      ? OrderItemStatus.served
                      : switch (status) {
                          'Preparing' => OrderItemStatus.preparing,
                          'Ready' => OrderItemStatus.ready,
                          'Completed' => OrderItemStatus.ready,
                          'Cancelled' => OrderItemStatus.cancelled,
                          _ => OrderItemStatus.waiting,
                        },
                ),
              )
              .toList(),
        );
      }).toList();
      _table = diningTable
          .presentation(session: session)
          .copyWith(orders: orders, guestCount: _guestCount(rounds, metadata));
      total = bill?['total'] == null ? null : money(bill!['total']);
      due = bill?['due'] == null ? null : money(bill!['due']);
      paid = bill?['paid'] == null ? null : money(bill!['paid']);
      subtotal = discount = null;
      if (total != null) {
        var lines = 0, finals = 0;
        for (final round in rounds) {
          if ({
            'Cancelled',
            'NoShow',
            'Unfulfillable',
          }.contains(round['status'])) {
            continue;
          }
          finals += money(round['finalAmount']);
          for (final item in jsonObjects(round['items'])) {
            lines += item['totalPrice'] == null
                ? money(item['unitPrice']) * (item['quantity'] as int)
                : money(item['totalPrice']);
          }
        }
        if (finals == total && lines >= total!) {
          subtotal = lines;
          discount = lines - total!;
        }
      }
    } on SessionExpiredException {
      rethrow;
    } catch (failure) {
      if (!_disposed) {
        loadError = failure is AuthenticationException
            ? failure.message
            : 'Không tải được chi tiết bàn.';
      }
    } finally {
      if (!_disposed) {
        isLoading = false;
        notifyListeners();
      }
    }
  }

  static int _guestCount(
    List<JsonObject> rounds,
    Map<String, MainOrder> metadata,
  ) {
    final newest = [...rounds]
      ..sort(
        (a, b) => DateTime.parse(
          b['createdAtUtc'] as String,
        ).compareTo(DateTime.parse(a['createdAtUtc'] as String)),
      );
    for (final round in newest) {
      if ({'Cancelled', 'NoShow', 'Unfulfillable'}.contains(round['status'])) {
        continue;
      }
      final note = metadata[round['orderId']]?.note;
      final match = RegExp(
        r'^Số khách thông báo: ([1-9][0-9]*)$',
      ).firstMatch(note?.trim() ?? '');
      if (match != null) return int.tryParse(match.group(1)!) ?? 0;
    }
    return 0; // Capacity is never substituted for the actual number of guests.
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
