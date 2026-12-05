import 'package:flutter/foundation.dart';

import '../controllers/create_order_controller.dart';
import '../models/demo_table_repository.dart';
import '../models/order_creation_models.dart';
import '../models/table_model.dart';
import '../repositories/mock_order_repository.dart';
import '../repositories/mock_product_repository.dart';
import '../utils/request_id.dart';
import 'demo/demo_kitchen.dart';

/// The panel a narrow window shows (a wide window shows all three at once).
enum PosSection {
  tables('Bàn'),
  menu('Menu'),
  cart('Giỏ & bill');

  const PosSection(this.label);
  final String label;
}

/// State of the Cashier workspace in Demo Mode: the table being served, the cart (the same controller the mobile order screen uses) and
/// the order being sent. It lives above the layout, so resizing, maximising and restoring keep the cart, the table and the filters.
class DesktopPosController extends ChangeNotifier {
  DesktopPosController({
    required this.tables,
    required this.kitchen,
    required this.staffName,
    MockOrderRepository? orders,
  }) : orders = orders ?? MockOrderRepository(tables: tables),
       menu = CreateOrderController(products: const MockProductRepository());

  final DemoTableRepository tables;
  final DemoKitchen kitchen;
  final String staffName;
  final MockOrderRepository orders;
  final CreateOrderController menu;

  PosSection section = PosSection.tables;
  String? tableCode;
  int guests = 1;
  bool submitting = false;
  bool paying = false;
  String? notice;
  String? problem;

  /// A send that failed keeps its id for the same table, guests and cart, so sending again cannot create a second order.
  String? _requestId;
  String? _requestFingerprint;
  bool _disposed = false;

  TableModel? get table =>
      tableCode == null ? null : tables.findByCode(tableCode!);

  bool get canOrder {
    final t = table;
    return t != null &&
        t.status != TableStatus.cleaning &&
        menu.cart.isNotEmpty &&
        !submitting &&
        !paying &&
        menu.cartValidationError == null;
  }

  bool get canPay {
    final t = table;
    return t != null && t.unpaidAmount > 0 && !submitting && !paying;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void showSection(PosSection next) {
    if (section == next) return;
    section = next;
    _notify();
  }

  void selectTable(TableModel next) {
    tableCode = next.code;
    guests = next.guestCount > 0 ? next.guestCount : 1;
    notice = null;
    problem = null;
    _notify();
  }

  void setGuests(int value) {
    guests = value.clamp(1, 99);
    _notify();
  }

  void dismissMessages() {
    notice = null;
    problem = null;
    _notify();
  }

  String _fingerprint() => [
    tableCode,
    guests,
    for (final item in menu.cart) '${item.configurationKey}x${item.quantity}',
  ].join('|');

  /// Sends the cart to the Bar. One send at a time; the order is also what the Barista workspace then reads as a new ticket.
  Future<bool> submit() async {
    if (!canOrder) return false;
    final t = table!;
    final fingerprint = _fingerprint();
    if (_requestId == null || _requestFingerprint != fingerprint) {
      _requestId = newRequestId();
      _requestFingerprint = fingerprint;
    }
    final items = List<CartItem>.of(menu.cart);
    submitting = true;
    notice = null;
    problem = null;
    _notify();
    try {
      final result = await orders.submit(
        tableCode: t.code,
        guestCount: guests,
        items: items,
        requestId: _requestId!,
      );
      kitchen.addOrder(
        orderCode: result.orderCode.replaceFirst('#', ''),
        tableCode: t.code,
        areaName: t.area.label,
        items: [
          for (final item in items)
            (
              name: item.product.name,
              quantity: item.quantity,
              note: item.note.trim().isEmpty ? null : item.note.trim(),
            ),
        ],
      );
      menu.clearCart();
      _requestId = null;
      _requestFingerprint = null;
      notice = 'Đã gửi ${result.orderCode} đến Bar cho bàn ${t.code}.';
      return true;
    } catch (e) {
      problem = e is Exception && e.toString().isNotEmpty
          ? e.toString()
          : 'Chưa gửi được đơn. Giỏ hàng được giữ nguyên; kiểm tra rồi gửi lại.';
      return false;
    } finally {
      submitting = false;
      _notify();
    }
  }

  /// Demo cash payment of every unpaid order of the table. The real rules (one aggregate bill, Backend eligibility) arrive with D4.
  Future<bool> payCash() async {
    if (!canPay) return false;
    final t = table!;
    paying = true;
    notice = null;
    problem = null;
    _notify();
    try {
      var ok = true;
      for (final order in t.orders) {
        if (order.isPaymentLocked || order.isCancelled) continue;
        ok &= tables.updateOrderBill(
          tableCode: t.code,
          orderCode: order.code,
          bill: TableBill(
            code: '#BL-${order.code.replaceAll(RegExp(r'\D'), '')}',
            amount: order.amount,
            printStatus: BillPrintStatus.succeeded,
            paymentStatus: PaymentStatus.paid,
          ),
        );
      }
      if (ok) {
        notice = 'Đã ghi nhận thu tiền mặt (Demo) cho bàn ${t.code}.';
      } else {
        problem = 'Không ghi nhận được thanh toán. Kiểm tra bàn rồi thử lại.';
      }
      return ok;
    } finally {
      paying = false;
      _notify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    menu.dispose();
    super.dispose();
  }
}
