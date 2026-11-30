import 'dart:async';

import 'package:aicos_mobile/models/session_bill_view.dart';
import 'package:aicos_mobile/models/table_model.dart';
import 'package:aicos_mobile/repositories/table_detail_repository.dart';
import 'package:aicos_mobile/screens/session_bill_detail_screen.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/billing/payment_method_sheet.dart';
import 'package:aicos_mobile/widgets/billing/session_bill_estimate_preview.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

TableModel billTable({String? session = 'session-1'}) => TableModel(
  code: 'S02',
  area: TableArea.groundFloor,
  areaName: 'Trong nhà',
  activeSessionId: session,
  status: session == null ? TableStatus.vacant : TableStatus.occupied,
  seatCount: 4,
  guestCount: 8,
  description: '',
  startedAt: session == null ? null : DateTime(2026, 11, 13, 9),
  orders: session == null
      ? []
      : [
          const TableOrderRound(
            code: 'OD-1',
            orderedAt: '09:16',
            itemCount: 3,
            barStatus: BarOrderStatus.completed,
            amount: 140000,
            items: [
              OrderItem(
                name: 'Cà phê sữa đá',
                quantity: 2,
                unitPrice: 45000,
                options: 'Size L · Đường 50% · Ít đá',
                note: 'Không ống hút',
                status: OrderItemStatus.served,
              ),
              OrderItem(
                name: 'Trà sữa trân châu',
                quantity: 1,
                unitPrice: 50000,
                options: 'Size M',
                status: OrderItemStatus.served,
              ),
            ],
          ),
          const TableOrderRound(
            code: 'OD-2',
            orderedAt: '09:25',
            itemCount: 2,
            barStatus: BarOrderStatus.preparing,
            amount: 95000,
            items: [
              OrderItem(
                name: 'Cà phê sữa đá',
                quantity: 1,
                unitPrice: 45000,
                options: 'Size L · Đường 70% · Đá vừa',
                status: OrderItemStatus.preparing,
              ),
              OrderItem(
                name: 'Matcha latte',
                quantity: 1,
                unitPrice: 50000,
                options: 'Size L · Không đường',
                status: OrderItemStatus.preparing,
              ),
            ],
          ),
        ],
);

class BillSource extends ChangeNotifier implements TableDetailRepository {
  BillSource(this.value);
  TableModel value;
  bool fail = false;
  VoidCallback? beforeReturn;
  Completer<void>? pending;
  int reads = 0;
  @override
  TableModel get table => value;
  @override
  bool isLoading = false;
  @override
  String? loadError;
  @override
  bool get supportsMutations => false;
  @override
  Future<void> refresh() async {
    if (isLoading) return;
    reads++;
    isLoading = true;
    notifyListeners();
    await (pending?.future ?? Future<void>.value());
    beforeReturn?.call();
    loadError = fail ? 'Offline' : null;
    isLoading = false;
    notifyListeners();
  }
}

const amounts = SessionBillAmounts(
  subtotal: 235000,
  discount: 3000,
  total: 232000,
  paid: 20000,
  due: 212000,
);

Future<void> showBill(
  WidgetTester tester,
  BillSource source, {
  bool manage = true,
  SessionBillAmounts Function(TableModel)? totals,
  Future<void> Function(TableOrderRound)? onOrder,
}) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(1.4)),
      child: child!,
    ),
    home: SessionBillDetailScreen(
      repository: source,
      canManageBill: manage,
      canPreviewEstimate: () => true,
      amountsBuilder: totals ?? (_) => amounts,
      onViewOrder: onOrder,
      staffName: 'Nguyễn Văn An',
      branchName: 'AICOS Tầng trệt',
    ),
  ),
);

void main() {
  testWidgets(
    'unavailable bill totals stay unknown and cannot produce a receipt',
    (tester) async {
      final source = BillSource(billTable());
      addTearDown(source.dispose);
      await showBill(tester, source, totals: (_) => const SessionBillAmounts());
      await tester.pumpAndSettle();
      expect(find.text('Chưa xác minh'), findsOneWidget);
      expect(find.text('Chưa có dữ liệu'), findsWidgets);
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'In bill tạm tính'),
            )
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Thanh toán'),
            )
            .onPressed,
        isNull,
      );
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('receipt captures fresh totals without claiming a paid invoice', (
    tester,
  ) async {
    final source = BillSource(billTable());
    addTearDown(source.dispose);
    var total = 232000;
    await showBill(
      tester,
      source,
      totals: (_) => SessionBillAmounts(total: total, paid: total, due: 0),
    );
    await tester.pumpAndSettle();
    expect(find.text('Chưa xác minh'), findsOneWidget);
    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'In hóa đơn'),
          )
          .onPressed,
      isNull,
    );
    source.beforeReturn = () => total = 230000;
    await tester.tap(find.text('In bill tạm tính'));
    await tester.pumpAndSettle();
    final preview = tester.widget<SessionBillEstimatePreview>(
      find.byType(SessionBillEstimatePreview),
    );
    expect(preview.amounts.total, 230000);
    source.beforeReturn = () => total = 200000;
    await source.refresh();
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<SessionBillEstimatePreview>(
            find.byType(SessionBillEstimatePreview),
          )
          .amounts
          .total,
      230000,
    );
    expect(
      find.descendant(
        of: find.byType(SessionBillEstimatePreview),
        matching: find.text('Còn phải thu'),
      ),
      findsNothing,
    );
    await tester.pumpWidget(const SizedBox());
  });

  test(
    'bill lines preserve customizations, quantities and exclude cancelled records',
    () {
      final table = billTable();
      expect(sessionBillLines(table), hasLength(4));
      expect(sessionBillQuantity(table), 5);
      final cancelled = table.copyWith(
        orders: [
          table.orders.first.copyWith(
            recordStatus: OrderRecordStatus.cancelled,
          ),
          table.orders.last,
        ],
      );
      expect(sessionBillQuantity(cancelled), 2);
      expect(sessionBillLines(cancelled), hasLength(2));
    },
  );

  for (final width in [360.0, 393.0, 430.0]) {
    testWidgets('bill layout and draft receipt fit $width with large text', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final source = BillSource(billTable());
      addTearDown(source.dispose);
      await showBill(tester, source);
      await tester.pumpAndSettle();
      expect(find.text('Tổng hợp đơn trong phiên (2)'), findsOneWidget);
      expect(find.text('Danh sách món (5)'), findsOneWidget);
      expect(find.text('Cà phê sữa đá'), findsNWidgets(2));
      expect(find.text('Size L · Đường 50% · Ít đá'), findsOneWidget);
      expect(find.text('Size L · Đường 70% · Đá vừa'), findsOneWidget);
      expect(
        find.text('232.000đ'),
        findsOneWidget,
      ); // Official total is not the 235k line sum.
      expect(find.text('Chưa xác minh'), findsOneWidget);
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Thanh toán'),
            )
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'In hóa đơn'),
            )
            .onPressed,
        isNull,
      );
      await tester.ensureVisible(find.text('Thanh toán QR'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Thanh toán QR'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<SegmentedButton<PaymentMethod>>(
              find.byType(SegmentedButton<PaymentMethod>),
            )
            .selected,
        {PaymentMethod.cash},
      );
      expect(
        tester
            .widget<SegmentedButton<PaymentMethod>>(
              find.byType(SegmentedButton<PaymentMethod>),
            )
            .segments
            .singleWhere((segment) => segment.value == PaymentMethod.qr)
            .enabled,
        isFalse,
      );
      final beforePreview = source.reads;
      final action = tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'In bill tạm tính'),
          )
          .onPressed!;
      action();
      action();
      await tester.pumpAndSettle();
      expect(source.reads, beforePreview + 2);
      expect(find.byType(SessionBillEstimatePreview), findsOneWidget);
      final receipt = find.byType(SessionBillEstimatePreview);
      expect(
        find.descendant(of: receipt, matching: find.text('Còn phải thu')),
        findsNothing,
      );
      expect(
        find.descendant(of: receipt, matching: find.text('Đã thanh toán')),
        findsNothing,
      );
      expect(find.text('PHIẾU TẠM TÍNH – CHƯA THANH TOÁN'), findsOneWidget);
      expect(find.text('CHƯA THANH TOÁN'), findsNothing);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'In hóa đơn'),
            )
            .onPressed,
        isNotNull,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets(
    'order row invokes the matching order callback after a fresh read',
    (tester) async {
      final source = BillSource(billTable());
      addTearDown(source.dispose);
      final opened = <String>[];
      final pending = Completer<void>();
      await showBill(
        tester,
        source,
        onOrder: (order) async {
          opened.add(order.code);
          await pending.future;
        },
      );
      await tester.pumpAndSettle();
      final tile = tester.widget<ListTile>(
        find.widgetWithText(ListTile, 'Đơn OD-2'),
      );
      tile.onTap!();
      tile.onTap!();
      await tester.pump();
      expect(opened, ['OD-2']);
      expect(source.reads, 2);
      pending.complete();
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'preview rechecks the session and cannot print after it changes',
    (tester) async {
      final source = BillSource(billTable());
      addTearDown(source.dispose);
      await showBill(tester, source);
      await tester.pumpAndSettle();
      source.beforeReturn = () =>
          source.value = billTable(session: 'replacement');
      await tester.tap(find.text('In bill tạm tính'));
      await tester.pumpAndSettle();
      expect(find.byType(SessionBillEstimatePreview), findsNothing);
      expect(find.textContaining('Phiên bàn đã thay đổi'), findsOneWidget);
      expect(find.text('Thanh toán QR'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'loading and read failures block financial actions; retry reloads',
    (tester) async {
      final source = BillSource(billTable())..pending = Completer<void>();
      addTearDown(source.dispose);
      await showBill(tester, source);
      await tester.pump();
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'In bill tạm tính'),
            )
            .onPressed,
        isNull,
      );
      source.fail = true;
      source.pending!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Chưa tải được hóa đơn mới nhất.'), findsOneWidget);
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'In bill tạm tính'),
            )
            .onPressed,
        isNull,
      );
      source.fail = false;
      source.pending = null;
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();
      expect(find.text('Chưa tải được hóa đơn mới nhất.'), findsNothing);
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'In bill tạm tính'),
            )
            .onPressed,
        isNotNull,
      );
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('no active session is not an empty payable bill', (tester) async {
    final source = BillSource(billTable(session: null));
    addTearDown(source.dispose);
    await showBill(tester, source);
    await tester.pumpAndSettle();
    expect(find.text('Bàn chưa có phiên đang hoạt động.'), findsOneWidget);
    expect(find.text('In bill tạm tính'), findsNothing);
    expect(find.text('Thanh toán QR'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('read-only staff has no payment selector or print controls', (
    tester,
  ) async {
    final source = BillSource(billTable());
    addTearDown(source.dispose);
    await showBill(tester, source, manage: false);
    await tester.pumpAndSettle();
    expect(find.text('Chi tiết thanh toán'), findsOneWidget);
    expect(find.text('Thanh toán QR'), findsNothing);
    expect(find.text('Còn phải thu'), findsNothing);
    expect(find.text('In bill tạm tính'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
