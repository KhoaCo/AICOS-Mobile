import 'package:flutter/foundation.dart';

import '../repositories/table_repository.dart';
import 'table_model.dart';

class DemoTableRepository extends ChangeNotifier implements TableRepository {
  DemoTableRepository._() : _tables = _buildTables();

  static final instance = DemoTableRepository._();

  final List<TableModel> _tables;

  @override
  bool get isLoading => false;

  @override
  String? get loadError => null;

  @override
  List<TableModel> get tables => List.unmodifiable(_tables);

  @override
  int countByStatus(TableStatus status) =>
      _tables.where((table) => table.status == status).length;

  void resetDemoData() {
    _tables
      ..clear()
      ..addAll(_buildTables());
    notifyListeners();
  }

  @override
  TableModel? findByCode(String code) {
    final normalized = code.trim().toUpperCase();
    for (final table in _tables) {
      if (table.code == normalized) return table;
    }
    return null;
  }

  @override
  Future<void> refresh() async {}

  @override
  Future<bool> markCleaningComplete(String code) async {
    final index = _tables.indexWhere((table) => table.code == code);
    if (index < 0) return false;
    final table = _tables[index];
    if (table.status != TableStatus.cleaning || table.hasActiveGuestSession) {
      return false;
    }
    _tables[index] = table.copyWith(
      status: TableStatus.vacant,
      description: 'Bàn sạch sẵn sàng',
      guestCount: 0,
      hasActiveGuestSession: false,
      orders: const [],
    );
    notifyListeners();
    return true;
  }

  @override
  bool saveSubmittedOrder({
    required String tableCode,
    required int guestCount,
    required TableOrderRound order,
  }) {
    final index = _tables.indexWhere((table) => table.code == tableCode);
    if (index < 0) return false;
    final table = _tables[index];
    if (table.status == TableStatus.cleaning) return false;
    final isNewSession = table.status == TableStatus.vacant;
    _tables[index] = table.copyWith(
      status: TableStatus.occupied,
      guestCount: isNewSession ? guestCount : table.guestCount,
      startedAt: isNewSession ? DateTime.now() : table.startedAt,
      servedBy: table.servedBy ?? 'Thùy Linh',
      description: 'Order ${order.code} · ${order.barStatus.label}',
      hasActiveGuestSession: true,
      orders: [...table.orders, order],
    );
    notifyListeners();
    return true;
  }

  @override
  bool updateOrderItemStatus({
    required String tableCode,
    required String orderCode,
    required int itemIndex,
    required OrderItemStatus expectedStatus,
    required OrderItemStatus nextStatus,
  }) {
    final tableIndex = _tables.indexWhere((table) => table.code == tableCode);
    if (tableIndex < 0) return false;
    final table = _tables[tableIndex];
    final orderIndex = table.orders.indexWhere(
      (order) => order.code == orderCode,
    );
    if (orderIndex < 0) return false;
    final order = table.orders[orderIndex];
    if (itemIndex < 0 || itemIndex >= order.items.length) return false;
    final item = order.items[itemIndex];
    if (item.status != expectedStatus) return false;

    final updatedItems = List<OrderItem>.of(order.items);
    updatedItems[itemIndex] = item.copyWith(status: nextStatus);
    final updatedOrders = List<TableOrderRound>.of(table.orders);
    updatedOrders[orderIndex] = order.copyWith(items: updatedItems);
    _tables[tableIndex] = table.copyWith(orders: updatedOrders);
    notifyListeners();
    return true;
  }

  @override
  bool updateOrderBill({
    required String tableCode,
    required String orderCode,
    required TableBill bill,
  }) {
    final tableIndex = _tables.indexWhere((table) => table.code == tableCode);
    if (tableIndex < 0) return false;
    final table = _tables[tableIndex];
    final orderIndex = table.orders.indexWhere(
      (order) => order.code == orderCode,
    );
    if (orderIndex < 0) return false;
    final orders = List<TableOrderRound>.of(table.orders);
    orders[orderIndex] = orders[orderIndex].copyWith(bill: bill);
    _tables[tableIndex] = table.copyWith(orders: orders);
    notifyListeners();
    return true;
  }

  @override
  bool replaceOrder({
    required String tableCode,
    required String orderCode,
    required TableOrderRound updatedOrder,
  }) {
    final tableIndex = _indexOf(tableCode);
    if (tableIndex < 0 || updatedOrder.code != orderCode) return false;
    final table = _tables[tableIndex];
    final orderIndex = table.orders.indexWhere(
      (order) => order.code == orderCode,
    );
    if (orderIndex < 0) return false;
    final orders = List<TableOrderRound>.of(table.orders);
    orders[orderIndex] = updatedOrder;
    _tables[tableIndex] = table.copyWith(orders: orders);
    notifyListeners();
    return true;
  }

  @override
  bool endGuestSession(String tableCode) {
    final index = _tables.indexWhere((table) => table.code == tableCode);
    if (index < 0) return false;
    final table = _tables[index];
    if (table.status != TableStatus.occupied || table.unpaidAmount > 0) {
      return false;
    }
    _tables[index] = table.copyWith(
      status: TableStatus.cleaning,
      description: 'Khách vừa rời · Cần dọn bàn',
      hasActiveGuestSession: false,
    );
    notifyListeners();
    return true;
  }

  @override
  bool moveGuestSession({
    required String sourceCode,
    required String targetCode,
  }) {
    final sourceIndex = _indexOf(sourceCode);
    final targetIndex = _indexOf(targetCode);
    if (sourceIndex < 0 || targetIndex < 0 || sourceIndex == targetIndex) {
      return false;
    }
    final source = _tables[sourceIndex];
    final target = _tables[targetIndex];
    if (source.status != TableStatus.occupied ||
        !source.hasActiveGuestSession ||
        target.status != TableStatus.vacant ||
        target.hasActiveGuestSession ||
        source.guestCount > target.seatCount) {
      return false;
    }

    _tables[targetIndex] = _withSession(
      physicalTable: target,
      sessionTable: source,
      description: 'Chuyển từ ${source.code} · ${source.guestCount} khách',
    );
    _tables[sourceIndex] = _clearedTable(
      source,
      status: TableStatus.cleaning,
      description: 'Đã chuyển sang ${target.code} · Cần dọn bàn',
    );
    notifyListeners();
    return true;
  }

  @override
  bool mergeGuestSessions({
    required String sourceCode,
    required String targetCode,
  }) {
    final sourceIndex = _indexOf(sourceCode);
    final targetIndex = _indexOf(targetCode);
    if (sourceIndex < 0 || targetIndex < 0 || sourceIndex == targetIndex) {
      return false;
    }
    final source = _tables[sourceIndex];
    final target = _tables[targetIndex];
    final totalGuests = source.guestCount + target.guestCount;
    if (source.status != TableStatus.occupied ||
        target.status != TableStatus.occupied ||
        !source.hasActiveGuestSession ||
        !target.hasActiveGuestSession ||
        totalGuests > target.seatCount) {
      return false;
    }

    final startedAt = _earliest(source.startedAt, target.startedAt);
    _tables[targetIndex] = TableModel(
      code: target.code,
      area: target.area,
      status: TableStatus.occupied,
      seatCount: target.seatCount,
      description: 'Ghép ${source.code} · $totalGuests khách',
      guestCount: totalGuests,
      startedAt: startedAt,
      servedBy: target.servedBy ?? source.servedBy,
      hasActiveGuestSession: true,
      orders: [...target.orders, ...source.orders],
    );
    _tables[sourceIndex] = _clearedTable(
      source,
      status: TableStatus.cleaning,
      description: 'Đã ghép vào ${target.code} · Cần dọn bàn',
    );
    notifyListeners();
    return true;
  }

  int _indexOf(String code) {
    final normalized = code.trim().toUpperCase();
    return _tables.indexWhere((table) => table.code == normalized);
  }

  static TableModel _withSession({
    required TableModel physicalTable,
    required TableModel sessionTable,
    required String description,
  }) {
    return TableModel(
      code: physicalTable.code,
      area: physicalTable.area,
      status: TableStatus.occupied,
      seatCount: physicalTable.seatCount,
      description: description,
      guestCount: sessionTable.guestCount,
      startedAt: sessionTable.startedAt,
      servedBy: sessionTable.servedBy,
      hasActiveGuestSession: true,
      orders: sessionTable.orders,
    );
  }

  static TableModel _clearedTable(
    TableModel table, {
    required TableStatus status,
    required String description,
  }) {
    return TableModel(
      code: table.code,
      area: table.area,
      status: status,
      seatCount: table.seatCount,
      description: description,
    );
  }

  static DateTime? _earliest(DateTime? first, DateTime? second) {
    if (first == null) return second;
    if (second == null) return first;
    return first.isBefore(second) ? first : second;
  }

  static List<TableModel> _buildTables() {
    return [
      _vacant('S01', TableArea.groundFloor, 4, 'Bàn sạch sẵn sàng'),
      TableModel(
        code: 'S02',
        area: TableArea.groundFloor,
        status: TableStatus.occupied,
        seatCount: 4,
        guestCount: 3,
        startedAt: _todayAt(14, 15),
        servedBy: 'Thùy Linh',
        hasActiveGuestSession: true,
        description: 'Gọi lượt 2 · Còn 55.000đ',
        orders: const [
          TableOrderRound(
            code: '#BK-881',
            itemCount: 2,
            barStatus: BarOrderStatus.completed,
            amount: 110000,
            orderedAt: '14:15',
            orderedBy: 'Thùy Linh',
            sentToBarAt: '14:16',
            barCompletedAt: '14:24',
            items: [
              OrderItem(
                name: 'Cà phê Phin Sữa Kem',
                quantity: 1,
                unitPrice: 60000,
                options: 'Size L · 50% đường · 70% đá',
                note: 'Kem béo để riêng',
                status: OrderItemStatus.served,
              ),
              OrderItem(
                name: 'Trà Đào Cam Sả',
                quantity: 1,
                unitPrice: 50000,
                options: 'Size M · 70% đường · Bình thường',
                status: OrderItemStatus.served,
              ),
            ],
            bill: TableBill(
              code: '#BL-881',
              amount: 110000,
              printStatus: BillPrintStatus.succeeded,
              paymentStatus: PaymentStatus.paid,
            ),
          ),
          TableOrderRound(
            code: '#BK-885',
            itemCount: 1,
            barStatus: BarOrderStatus.preparing,
            amount: 55000,
            orderedAt: '14:38',
            orderedBy: 'Thùy Linh',
            sentToBarAt: '14:39',
            items: [
              OrderItem(
                name: 'Bạc Xỉu Hạnh Nhân Latte',
                quantity: 1,
                unitPrice: 55000,
                options: 'Size M · 50% đường · Ít đá',
                note: 'Làm ngọt nhẹ, thêm hạnh nhân',
                status: OrderItemStatus.preparing,
              ),
            ],
            bill: TableBill(
              code: '#BL-885',
              amount: 55000,
              printStatus: BillPrintStatus.notIssued,
              paymentStatus: PaymentStatus.unpaid,
            ),
          ),
        ],
      ),
      _occupied(
        'S03',
        TableArea.groundFloor,
        4,
        4,
        20,
        'Chờ phục vụ · 2 món',
        orderCode: '#BK-887',
        itemCount: 2,
        barStatus: BarOrderStatus.waiting,
      ),
      _cleaning('S04', TableArea.groundFloor, 2, 'Khách vừa rời · Cần lau'),
      _occupied(
        'S05',
        TableArea.groundFloor,
        4,
        2,
        55,
        'Đã thanh toán · Khách vẫn ngồi',
        paymentStatus: PaymentStatus.paid,
      ),
      _vacant('S06', TableArea.groundFloor, 2, 'Bàn cạnh S01'),
      _occupied('S07', TableArea.groundFloor, 4, 3, 30, '1 bill · Đang dùng'),
      _vacant('S08', TableArea.groundFloor, 6, 'Sẵn sàng đón đoàn'),
      _occupied('S09', TableArea.groundFloor, 2, 2, 15, 'Đã lên đủ món'),
      _vacant('S10', TableArea.groundFloor, 4, 'Bàn sạch sẵn sàng'),
      _vacant('L01', TableArea.firstFloor, 2, 'Gần quầy pha chế'),
      _occupied('L02', TableArea.firstFloor, 6, 2, 25, 'Chuyển từ L05'),
      _vacant('L03', TableArea.firstFloor, 4, 'Bàn sạch sẵn sàng'),
      _occupied('L04', TableArea.firstFloor, 2, 2, 35, 'Đã phục vụ xong'),
      _vacant('L05', TableArea.firstFloor, 4, 'Khu vực yên tĩnh'),
      _occupied(
        'L06',
        TableArea.firstFloor,
        4,
        3,
        10,
        'Bar đang pha chế',
        barStatus: BarOrderStatus.preparing,
      ),
      _cleaning('L07', TableArea.firstFloor, 4, 'Chờ thu ly & gạt tàn'),
      _vacant('L08', TableArea.firstFloor, 2, 'Gần cửa sổ'),
      _occupied('L09', TableArea.firstFloor, 2, 2, 50, 'Đã ra đủ nước'),
      _vacant('L10', TableArea.firstFloor, 6, 'Bàn họp nhóm lớn'),
      _occupied('B01', TableArea.balcony, 2, 2, 18, 'View góc phố'),
      _vacant('B02', TableArea.balcony, 4, 'View thoáng cây xanh'),
      _occupied('B03', TableArea.balcony, 10, 8, 40, 'Đoàn lớn · 8 ly nước'),
      _vacant('B04', TableArea.balcony, 2, 'Bàn sạch sẵn sàng'),
      _occupied('B05', TableArea.balcony, 4, 3, 22, '1 bill · Đang ngồi'),
      _vacant('B06', TableArea.balcony, 4, 'Bàn sạch sẵn sàng'),
      _cleaning('B07', TableArea.balcony, 4, 'Khách vừa tính tiền'),
      _vacant('B08', TableArea.balcony, 2, 'View ngắm cảnh'),
      _occupied('B09', TableArea.balcony, 2, 2, 30, 'Đang uống nước'),
      _vacant('B10', TableArea.balcony, 4, 'Bàn sạch sẵn sàng'),
    ];
  }

  static TableModel _vacant(
    String code,
    TableArea area,
    int seats,
    String description,
  ) {
    return TableModel(
      code: code,
      area: area,
      status: TableStatus.vacant,
      seatCount: seats,
      description: description,
    );
  }

  static TableModel _cleaning(
    String code,
    TableArea area,
    int seats,
    String description,
  ) {
    return TableModel(
      code: code,
      area: area,
      status: TableStatus.cleaning,
      seatCount: seats,
      description: description,
    );
  }

  static TableModel _occupied(
    String code,
    TableArea area,
    int seats,
    int guests,
    int minutes,
    String description, {
    String? orderCode,
    int itemCount = 2,
    BarOrderStatus barStatus = BarOrderStatus.completed,
    PaymentStatus paymentStatus = PaymentStatus.unpaid,
  }) {
    final numericCode = code.codeUnits.fold<int>(0, (sum, item) => sum + item);
    final amount = itemCount * 45000;
    final orderedTime = DateTime.now().subtract(Duration(minutes: minutes));
    return TableModel(
      code: code,
      area: area,
      status: TableStatus.occupied,
      seatCount: seats,
      guestCount: guests,
      startedAt: DateTime.now().subtract(Duration(minutes: minutes)),
      servedBy: 'Thùy Linh',
      hasActiveGuestSession: true,
      description: description,
      orders: [
        TableOrderRound(
          code: orderCode ?? '#BK-${800 + numericCode % 100}',
          itemCount: itemCount,
          barStatus: barStatus,
          amount: amount,
          orderedAt: _timeLabel(orderedTime),
          orderedBy: 'Thùy Linh',
          sentToBarAt: _timeLabel(orderedTime.add(const Duration(minutes: 1))),
          barCompletedAt: barStatus == BarOrderStatus.completed
              ? _timeLabel(orderedTime.add(const Duration(minutes: 8)))
              : null,
          items: [
            OrderItem(
              name: itemCount > 1 ? 'Đồ uống tổng hợp' : 'Đồ uống tại Bar',
              quantity: itemCount,
              unitPrice: 45000,
              options: 'Cấu hình theo order',
              status: paymentStatus == PaymentStatus.paid
                  ? OrderItemStatus.served
                  : switch (barStatus) {
                      BarOrderStatus.waiting => OrderItemStatus.waiting,
                      BarOrderStatus.preparing => OrderItemStatus.preparing,
                      BarOrderStatus.completed => OrderItemStatus.ready,
                    },
            ),
          ],
          bill: barStatus == BarOrderStatus.completed
              ? TableBill(
                  code: '#BL-${800 + numericCode % 100}',
                  amount: amount,
                  printStatus: BillPrintStatus.succeeded,
                  paymentStatus: paymentStatus,
                )
              : null,
        ),
      ],
    );
  }

  static DateTime _todayAt(int hour, int minute) {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day, hour, minute);
  }

  static String _timeLabel(DateTime value) {
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}
