import 'dart:convert';
import 'dart:io' show FileSystemException;
import 'dart:typed_data';

import 'package:aicos_mobile/desktop/desktop_app.dart';
import 'package:aicos_mobile/models/cashier_dashboard_data.dart';
import 'package:aicos_mobile/utils/vietqr_payload.dart';
import 'package:aicos_mobile/desktop/desktop_auth.dart';
import 'package:aicos_mobile/desktop/desktop_session.dart';
import 'package:aicos_mobile/desktop/desktop_workbench.dart';
import 'package:aicos_mobile/desktop/realtime/realtime_link.dart';
import 'package:aicos_mobile/desktop/receipts/desktop_receipt_printer.dart';
import 'package:aicos_mobile/desktop/receipts/receipt_files.dart';
import 'package:aicos_mobile/desktop/recovery_journal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../fixtures/main_operations_fixtures.dart';
import '../main_identity_repository_test.dart'
    show authResponse, repository, userJson;
import 'desktop_test_helpers.dart' show setWindow;

String _f(String tag, String value) =>
    '$tag${value.length.toString().padLeft(2, '0')}$value';

/// A structurally valid dynamic VietQR (with the right CRC) for [amount].
String dynamicQr(int amount, {String description = 'AICOS1234'}) {
  final body =
      '${_f('00', '01')}${_f('01', '12')}'
      '${_f('38', _f('00', 'A000000727') + _f('01', _f('00', '970415') + _f('01', '0123456789')) + _f('02', 'QRIBFTTA'))}'
      '${_f('53', '704')}${_f('54', '$amount')}${_f('58', 'VN')}${_f('62', _f('08', description))}6304';
  return body + vietQrCrc(body);
}

/// A structurally valid fixed (static) VietQR of the branch account, with no amount.
String staticQr() {
  final body =
      '${_f('00', '01')}${_f('01', '11')}'
      '${_f('38', _f('00', 'A000000727') + _f('01', _f('00', '970415') + _f('01', '0123456789')) + _f('02', 'QRIBFTTA'))}'
      '${_f('53', '704')}${_f('58', 'VN')}6304';
  return body + vietQrCrc(body);
}

/// A fake Backend for the Cashier workspace, read side only. It records every request so the tests can prove that nothing but GETs left
/// the app.
class CashierApi {
  final writes = <String>[];
  final reads = <String>[];
  String role = 'Cashier';
  bool floorPlanFails = false;

  /// The floor plan carries places: S01 (0,0), S02 (1,0), S03 (0,1) and a bar; S04 has none. The bar entry without a size is ignored.
  bool placedTables = false;

  /// A plan like the design: a bar row, 3 rows of 4 tables, toilets and the entrance (for screenshots).
  bool mockupPlan = false;

  /// A plan as the website saves it (Quận 1, Tầng trệt on Railway): tables in layout units (40 to a cell), facilities in cells and
  /// served by their own route (the staff floor plan carries none).
  bool layoutUnitsPlan = false;

  /// A second area ('Tầng 2') with one table (T201) and no places.
  bool secondArea = false;
  bool unauthorizedSessions = false;
  bool hasOpenShift = true;

  /// A closed shift is listed too (the cashier's last shift) once the fake closed one.
  bool hasClosedShift = false;
  int openingCash = 100000;

  /// The open shift has a payment that needs reconciling before it can be closed.
  bool shiftNeedsReview = false;

  /// Cash/shift writes, with the Idempotency-Key the app sent.
  final cashPosts = <({String? key, Map<String, dynamic> body})>[];
  final shiftPosts =
      <({String path, String? key, Map<String, dynamic> body})>[];

  /// The discount already on the bill of every session (the subtotal is 90.000đ).
  int billDiscount = 0;

  /// The bill of session s1 has been paid in cash (the fake Backend recorded it).
  bool s1Paid = false;

  /// Every round of the session was paid on its own (online), so the Backend has nothing to bill for it.
  bool s1BillEmpty = false;
  int s1Tendered = 0;

  /// Bumped by a test to make the bill of s1 a different bill (new fingerprint), like a new order arriving.
  int billVersion = 0;

  /// The next cash / shift POST is applied but its answer is lost.
  bool loseNextCashAnswer = false;

  /// The next cash / order POST never reaches the Backend (nothing is recorded), and the app sees no answer.
  bool dropNextCashBeforeApply = false;
  bool dropNextOrderBeforeApply = false;
  bool loseNextShiftAnswer = false;
  int? refuseNextCashWith;
  int? refuseNextShiftWith;

  /// How the bill of s1 was paid (the method the Backend recorded).
  String s1Method = 'Cash';

  /// The QR channel of the branch: available or not, payOS or the test provider, with or without a bank payload.
  bool qrAvailable = true;
  bool mockProvider = false;
  bool omitBankQr = false;
  bool transferQrAvailable = true;

  /// The invoice read fails (the receipt preview then shows the error).
  bool invoiceFails = false;
  final invoiceReads = <String>[];

  /// The current QR attempt of s1: null, 'PENDING', 'FAILED' (payOS unreachable, no link) or 'RELEASED' (cancelled); and whether its time ran out.
  String? qrState;
  bool qrExpired = false;

  /// payOS says the QR was paid the next time the app asks.
  bool payosPaidOnQuery = false;

  /// The next cancel is refused by payOS with this error code.
  String? cancelRefuseCode;

  final transferPosts = <({String? key, Map<String, dynamic> body})>[];
  final qrPosts = <({String? key, Map<String, dynamic> body})>[];
  final queryPosts = <String>[];
  final cancelPosts = <String>[];
  bool loseNextTransferAnswer = false;
  bool dropNextTransferBeforeApply = false;
  bool loseNextQrAnswer = false;
  bool dropNextQrBeforeApply = false;
  int? refuseNextTransferWith;
  int? refuseNextQrWith;

  /// Answer of the cash-precheck: allowed, or a shift is required.
  bool precheckAllowed = true;

  /// Orders the fake Backend saved, by Idempotency-Key (a repeated key returns the same order, like the real one).
  final orders = <String, Map<String, dynamic>>{};
  final orderPosts = <({String? key, Map<String, dynamic> body})>[];

  /// Members the staff lookup (`GET /api/v1/customers/?search=`) knows, and what it was asked.
  final members = <Map<String, dynamic>>[];
  final customerQueries = <Map<String, String>>[];
  bool customerLookupFails = false;

  /// Voucher codes the Backend accepts (code to the discount in VND) and what it was asked to check.
  final voucherCodes = <String, int>{};
  final voucherChecks = <Map<String, dynamic>>[];

  /// The next order POST is saved but its answer is lost.
  bool loseNextOrderAnswer = false;

  /// The next order POST is refused with this status (nothing saved).
  int? refuseNextOrderWith;

  /// The order refusal names this Backend code (`errorCode`) instead of the generic `conflict`.
  String? refuseOrderCode;

  /// The Backend holds the bill of S01 (collection started or paid): `checkoutLocked` on the session bill.
  bool s1Locked = false;
  bool menuFails = false;

  /// Every order the fake Backend knows, by id (the seeded takeaway orders and the ones the app created).
  final allOrders = <String, Map<String, dynamic>>{};

  /// Money the fake Backend recorded for takeaway orders, by order id.
  final takeawayPayments = <String, List<Map<String, dynamic>>>{};
  final takeawayPayPosts =
      <({String path, String? key, Map<String, dynamic> body})>[];
  final deliverPosts = <String>[];
  bool loseNextTakeawayPayAnswer = false;
  bool dropNextTakeawayPayBeforeApply = false;
  int? refuseNextTakeawayPayWith;

  /// The next transfer is refused because the branch has no verified transfer channel (the Backend's 503, nothing written).
  bool transferChannelOff = false;

  /// The next money answer carries another amount than the one asked for (a wrong or foreign answer).
  bool mismatchNextTakeawayReceipt = false;
  bool loseNextDeliverAnswer = false;
  bool dropNextDeliverBeforeApply = false;
  int? refuseNextDeliverWith;
  bool takeawayListFails = false;
  bool settlementMissing = false;

  /// The Backend holds no payment on a table order paid on the bill of the whole table: its settlement still reads AwaitingPayment.
  bool tableOrdersHaveNoOwnPayment = false;

  /// The staff payOS QR of takeaway orders, by order id: 'Pending', 'Failed', 'Released' or 'Confirmed'; absent when none was made.
  final takeawayQr = <String, String>{};
  final takeawayQrPosts = <({String path, String? key, Object? amount})>[];

  /// How many QRs were made for an order (each has its own attempt id).
  final takeawayQrMade = <String, int>{};

  /// An older Backend: one QR per order, so a cancelled QR is never replaced. The newer one allows a new QR after a cancel.
  bool takeawayQrOnePerOrder = false;

  /// The channel is not configured: the Backend says no QR can be made, and a read answers 404 when [takeawayQrMissing].
  bool takeawayQrOff = false;
  bool takeawayQrMissing = false;

  /// The next QR the app asks about (a query) turns out paid; the next creation applies but its answer is lost.
  bool takeawayQrPaidOnQuery = false;
  bool loseNextTakeawayQrCreate = false;
  bool takeawayQrQueryFails = false;
  bool takeawayQrExpired = false;
  bool takeawayQrNoBank = false;

  /// Closing the session of s1: the Backend's answer on whether it can close (null: the Backend has no such answer, 404), and the close itself.
  Map<String, dynamic>? closeEligibilityBody;
  bool s1Closed = false;

  /// Table transfer of the session s1: the table it sits at now (it starts at t1), what the Backend was sent, and how it answers.
  String s1TableId = 't1';
  static const _tableCodes = {
    't1': 'S01',
    't2': 'S02',
    't3': 'S03',
    't4': 'S04',
    't5': 'T201',
  };
  String get s1Code => _tableCodes[s1TableId]!;
  bool durableTransfer = true;
  final tableTransferPosts =
      <({String? key, String session, Map<String, dynamic> body})>[];

  /// The next transfer is saved but Kitchen has not confirmed: the answer says PENDING_SYNC until [completeTransferSync].
  bool transferSyncPending = false;

  /// The next transfer is saved but its answer is lost.
  bool dropNextTransferAnswer = false;

  /// The next transfer is refused with this status (nothing is moved).
  int? refuseNextTableTransferWith;
  final transferOps = <String, Map<String, dynamic>>{};

  /// Moving served items to another table: the Backend has it on, what it was sent and how it answers.
  bool itemsEnabled = true;
  final itemPosts =
      <({String? key, String session, Map<String, dynamic> body})>[];
  final _itemsByKey = <String, Map<String, dynamic>>{};
  int? refuseNextItemsWith;
  String itemsRefusalCode = 'split.not_served';
  bool itemsSyncPending = false;
  bool dropNextItemsAnswer = false;

  /// Moving orders to another table: the Backend has it on, what it was sent and how it answers.
  bool moveEnabled = true;
  final movePosts =
      <({String? key, String session, Map<String, dynamic> body})>[];
  final _moveByKey = <String, Map<String, dynamic>>{};
  int? refuseNextMoveWith;
  String moveRefusalCode = 'move.all_orders';
  bool moveSyncPending = false;
  bool dropNextMoveAnswer = false;

  /// Table merge ("Gộp bàn"): the Backend has it on, whether S02 (session s2) was poured into S01 (s1), what it was sent and how it answers.
  bool mergeEnabled = true;
  bool s2Merged = false;
  int s2Due = 0;
  final mergeReasons = <String>[];
  final mergeChecks = <String>[];
  final mergePosts =
      <({String? key, String session, Map<String, dynamic> body})>[];
  final _mergeByKey = <String, Map<String, dynamic>>{};

  /// The next merge is refused with this status and error code (nothing is merged).
  int? refuseNextMergeWith;
  String mergeRefusalCode = 'billing.session_frozen';

  /// The next merge is saved but the Bar has not been told: the answer says PENDING_SYNC.
  bool mergeSyncPending = false;

  /// The next merge is saved but its answer is lost.
  bool dropNextMergeAnswer = false;

  /// Seating links ("Ghép bàn"): the Backend has the feature on, the sessions that sit together, and what it was sent.
  bool seatingEnabled = true;
  final seatingGroup = <String>{};
  final seatingCalls = <String>[];
  int? refuseNextSeatingWith;

  /// Split plan of the bill of s1: version, groups, whether it can be edited / is out of date, how the read is answered, what was saved.
  int splitVersion = 0;
  List<Map<String, dynamic>> splitGroups = [];
  bool splitEditable = true, splitStale = false;
  int splitReadStatus = 200;
  bool loseNextSplitAnswer = false;
  final splitPuts = <({String? key, Map<String, dynamic> body})>[];
  final splitHistoryRows = <Map<String, dynamic>>[];

  Map<String, dynamic> splitPlanJson() {
    final prices = {'item-1': 30000, 'item-2': 30000};
    final allocated = splitGroups
        .expand((g) => (g['items'] as List).cast<Map<String, dynamic>>())
        .fold<int>(
          0,
          (v, i) => v + (i['quantity'] as int) * prices[i['orderItemId']]!,
        );
    return {
      'billId': 'bill-s1',
      'sessionId': 's1',
      'branchId': 'branch-id',
      'tableCode': s1Code,
      'version': splitVersion,
      'fingerprint': 'f' * 64,
      'rootStatus': 'DRAFT',
      'rootTotal': 90000,
      'stale': splitStale,
      'editable': splitEditable,
      'paymentAvailable': false,
      'allocatedSubtotal': allocated,
      'unallocatedSubtotal': 90000 - allocated,
      'lines': [
        {
          'orderItemId': 'item-1',
          'orderId': 'o1',
          'orderCode': 'ORD-1',
          'name': 'Phin sữa',
          'quantity': 2,
          'unitPrice': 30000,
          'total': 60000,
          'options': '',
        },
        {
          'orderItemId': 'item-2',
          'orderId': 'o1',
          'orderCode': 'ORD-1',
          'name': 'Bạc xỉu',
          'quantity': 1,
          'unitPrice': 30000,
          'total': 30000,
          'options': 'Ít đá',
        },
      ],
      'groups': splitGroups,
    };
  }

  Map<String, dynamic> seatingJson(String session) {
    final linked = seatingGroup.contains(session) && seatingGroup.length > 1;
    return {
      'sessionId': session,
      'groupId': linked ? 'group-1' : null,
      'members': [
        if (linked)
          for (final id in seatingGroup)
            {
              'sessionId': id,
              'tableId': id == 's1' ? s1TableId : 't2',
              'tableCode': id == 's1' ? s1Code : 'S02',
            },
      ],
    };
  }

  final _transferByKey = <String, Map<String, dynamic>>{};

  void completeTransferSync() {
    for (final row in transferOps.values) {
      row['syncStatus'] = 'COMPLETED';
    }
  }

  /// The Backend's count of live orders of session s1 / s2 (cancelled ones are not counted); null leaves the field out.
  int? s1Orders = 1, s2Orders = 1;

  /// How the guest of S01 said they would pay when asking for the bill (`Cash` / `Transfer`); null when the Backend does not say.
  String? billMethod;
  final closePosts = <String>[];
  bool loseNextCloseAnswer = false;
  bool dropNextCloseBeforeApply = false;
  int? refuseNextCloseWith;
  bool ordersListFails = false;

  /// The shift on the first collection is one the shift list does not hold (an old one), so it is read by its id.
  bool collectionShiftUnlisted = false;
  bool paymentsListFails = false;

  /// The collections report says nothing was collected today, or fails.
  bool collectionsEmpty = false;
  bool collectionsFail = false;

  /// The collections the Backend reports (method, amount, paid at); null = a cash and a QR collection of 25.000đ and 50.000đ, paid now.
  List<(String, int, DateTime)>? collectionRows;

  /// What the days before today collected (asked for the comparison); null = the same as today.
  List<(String, int, DateTime)>? earlierCollectionRows;

  /// More collections than the 100 rows sent: the report is partial.
  int? collectionsMore;

  /// The from/to the Backend was asked for, in order.
  final collectionQueries = <Map<String, String>>[];

  /// The queries of every order list the app asked for.
  final orderListQueries = <Map<String, String>>[];

  /// Staff notifications the Backend lists, and whether the read fails.
  final notificationItems = <Map<String, dynamic>>[];
  bool notificationsFail = false;

  /// What the app told the Backend about reading notifications: "<id>/read" or "read-all"; and whether that is refused.
  final noticeReads = <String>[];
  bool noticeReadFails = false;

  /// Confirmed transactions of the shifts (by shift id), and whether that read fails.
  final shiftTransactions = <String, List<Map<String, dynamic>>>{};
  bool shiftTransactionsFail = false;

  void allowClose() => closeEligibilityBody = {
    'sessionId': 's1',
    'branchId': 'branch-id',
    'canClose': true,
    'reasons': <String>[],
  };

  void blockClose(List<String> reasons) => closeEligibilityBody = {
    'sessionId': 's1',
    'branchId': 'branch-id',
    'canClose': false,
    'reasons': reasons,
  };

  /// Cancellation requests the fake Backend knows, by order id; and the keys it answered (a repeated key returns the same request).
  final cancelOps = <String, Map<String, dynamic>>{};
  final cancelByKey = <String, Map<String, dynamic>>{};
  final orderCancelPosts = <({String? key, Map<String, dynamic> body})>[];
  final cancelRetries = <String>[];
  final lineCancelPosts = <({String? key, Map<String, dynamic> body})>[];
  final lineCancelChosen = <String, Map<String, int>>{};
  bool loseNextCancelAnswer = false;
  bool dropNextCancelBeforeApply = false;
  int? refuseNextCancelWith;

  Map<String, dynamic> cancelOperation(
    Map<String, dynamic> order, {
    String state = 'QUEUED',
    String reason = 'Khách đổi ý',
    int version = 0,
    String scope = 'ORDER',
  }) {
    final active = {
      'QUEUED',
      'RESERVED',
      'APPLIED',
      'ABORTING',
    }.contains(state);
    return {
      'id': 'op-${order['id']}',
      'orderId': order['id'],
      'sessionId': 's1',
      'branchId': 'branch-id',
      'state': state,
      'reason': reason,
      'reasonCode': null,
      'version': version,
      'active': active,
      'scope': scope,
      'completedAtUtc': active
          ? null
          : DateTime.now().toUtc().toIso8601String(),
    };
  }

  /// The manual discount of takeaway and counter orders (the order discount contract): the revision and kind of each order, the requests
  /// received, and how it can fail. Like the Backend, an order whose QR waits or failed cannot be discounted.
  final orderDiscount = <String, ({int revision, String mode, num value})>{};
  final orderDiscountByKey = <String, Map<String, dynamic>>{};
  final orderDiscountPuts = <({String? key, Map<String, dynamic> body})>[];
  bool loseNextOrderDiscountAnswer = false;
  String? orderDiscountBlockedWith;
  bool orderDiscountMissing = false;

  Map<String, dynamic> orderDiscountView(Map<String, dynamic> order) {
    final id = order['id'] as String;
    final held = orderDiscount[id];
    final discount = order['discountAmount'] as int? ?? 0;
    final original = order['originalAmount'] as int? ?? order['finalAmount'];
    final blocked =
        orderDiscountBlockedWith ??
        (order['paymentStatus'] != 'Unpaid'
            ? 'discount.order_locked'
            : {'Pending', 'Unknown', 'Failed'}.contains(takeawayQr[id])
            ? 'discount.payment_started'
            : null);
    return {
      'orderId': id,
      'branchId': 'branch-id',
      'orderCode': order['orderCode'],
      'fingerprint': 'd' * 64,
      'revision': held?.revision ?? 0,
      'subtotal': original,
      'discount': discount,
      'total': (original as int) - discount,
      'canEdit': blocked == null,
      'reasonCode': blocked,
      'mode': held?.mode,
      'value': held?.value,
      'operationId': held == null ? null : 'order-disc-${held.revision}-$id',
    };
  }

  /// The manual discount of session s1: what the Backend holds, the requests it received, and how it can fail.
  int discountRevision = 0;
  String? discountMode;
  num? discountValue;
  String? discountReasonCode;
  final discountByKey = <String, Map<String, dynamic>>{};
  final discountPuts = <({String? key, Map<String, dynamic> body})>[];
  bool loseNextDiscountAnswer = false;
  bool dropNextDiscountBeforeApply = false;
  int? refuseNextDiscountWith;

  Map<String, dynamic> discountView() {
    const subtotal = 90000;
    final discount = discountMode == null
        ? 0
        : discountMode == 'AMOUNT'
        ? discountValue!.toInt()
        : (subtotal * discountValue! / 100).floor();
    final blocked = s1Paid || s1Closed || discountReasonCode != null;
    return {
      'sessionId': 's1',
      'branchId': 'branch-id',
      'tableCode': 'S01',
      'fingerprint': 'c' * 64,
      'revision': discountRevision,
      'subtotal': subtotal,
      'discount': discount,
      'total': subtotal - discount,
      'canEdit': !blocked,
      'reviewRequired': false,
      'reasonCode': blocked ? (discountReasonCode ?? 'discount.locked') : null,
      'mode': discountMode,
      'value': discountValue,
      'operationId': discountRevision == 0 ? null : 'disc-op-$discountRevision',
    };
  }

  /// A dine-in order of the open session s1 at table t1.
  Map<String, dynamic> addDineIn({
    String id = 'di-1',
    String code = 'DI-001',
    String status = 'Ready',
    String paymentStatus = 'Unpaid',
    int amount = 90000,
    bool delivered = false,
    String mode = 'WholeOrder',
    DateTime? readyAt,
  }) => allOrders[id] = {
    'id': id,
    'orderCode': code,
    'branchId': 'branch-id',
    'status': status,
    'paymentStatus': paymentStatus,
    'type': 'DineIn',
    'fulfillmentMode': mode,
    'finalAmount': amount,
    'tableId': 't1',
    'tableNumber': 'S01',
    'tableSessionId': 's1',
    'createdAtUtc': DateTime.now().toUtc().toIso8601String(),
    if (delivered) 'deliveredAtUtc': DateTime.now().toUtc().toIso8601String(),
    // The Bar finished it: the order itself says when (the list does not).
    if (delivered || status == 'Ready' || status == 'Completed')
      'readyAtUtc': (readyAt ?? DateTime.now()).toUtc().toIso8601String(),
    'items': [
      {
        'id': '$id-i1',
        'productName': 'Phin Sữa Đá',
        'quantity': 2,
        'unitPrice': 45000,
      },
    ],
  };

  /// A takeaway order the customer named at the counter.
  Map<String, dynamic> addTakeaway({
    String id = 'ta-1',
    String code = 'TA-001',
    String name = 'Minh',
    String status = 'Ready',
    String paymentStatus = 'Unpaid',
    int amount = 90000,
    bool delivered = false,
    bool counter = false,
    DateTime? pickupAt,
    String? phone,
    String? customerId,
  }) => allOrders[id] = {
    'id': id,
    'orderCode': code,
    'branchId': 'branch-id',
    'status': status,
    'paymentStatus': paymentStatus,
    'type': 'Takeaway',
    'finalAmount': amount,
    'customerId': customerId,
    'note':
        '${counter ? 'Đơn tại quầy' : 'Tên nhận hàng: $name'}${phone == null ? '' : '\nSĐT: $phone'}',
    if (pickupAt != null)
      'pickupSlotStartUtc': pickupAt.toUtc().toIso8601String(),
    'createdAtUtc': DateTime.now().toUtc().toIso8601String(),
    if (delivered) 'deliveredAtUtc': DateTime.now().toUtc().toIso8601String(),
    'items': [
      {'productName': 'Phin Sữa Đá', 'quantity': 2},
    ],
  };

  Iterable<Map<String, dynamic>> get takeawayOrders =>
      allOrders.values.where((o) => o['type'] == 'Takeaway');

  /// What the Backend says about the payOS QR of a takeaway order (the staff takeaway QR contract, version 3).
  Map<String, dynamic> takeawayQrSnapshot(Map<String, dynamic> order) {
    final id = order['id'] as String;
    final amount = order['finalAmount'] as int;
    final state = takeawayQr[id] ?? 'None';
    final pending = state == 'Pending';
    final now = DateTime.now().toUtc();
    final attempt = state == 'None' || state == 'Released'
        ? null
        : {
            'id': 'tqr-$id-${takeawayQrMade[id] ?? 1}',
            'orderId': id,
            'branchId': 'branch-id',
            'method': 'PayOS',
            'status': switch (state) {
              'Confirmed' => 'Succeeded',
              'Failed' => 'Failed',
              _ => 'Pending',
            },
            'amount': amount,
            'transactionRef': 'AICOS-TA-$id',
            if (pending) 'checkoutUrl': 'https://pay.payos.vn/web/abc123',
            'expiresAtUtc': now
                .add(Duration(minutes: takeawayQrExpired ? -5 : 10))
                .toIso8601String(),
            if (state == 'Confirmed') 'paidAtUtc': now.toIso8601String(),
            'refundedAmount': 0,
          };
    return {
      'version': 3,
      'orderId': id,
      'branchId': 'branch-id',
      'amount': amount,
      'providerCode': 'PayOS',
      'providerIsTest': false,
      'available': !takeawayQrOff,
      'state': state,
      'canCreate':
          !takeawayQrOff &&
          (state == 'None' ||
              (state == 'Released' && !takeawayQrOnePerOrder)) &&
          order['paymentStatus'] == 'Unpaid',
      'attempt': attempt,
      'qrPayload': pending ? 'https://pay.payos.vn/web/abc123' : null,
      if (pending && !takeawayQrNoBank) 'bankQrPayload': dynamicQr(amount),
      if (pending && !takeawayQrNoBank) 'bankQrFormat': vietQrFormat,
    };
  }

  Map<String, dynamic> takeawayPayment(
    Map<String, dynamic> order,
    String method,
    int tendered,
  ) => {
    'id': 'tp-${order['id']}',
    'transactionRef': 'REF-TA-${order['id']}',
    'status': 'Succeeded',
    'method': method,
    'orderId': order['id'],
    'branchId': 'branch-id',
    'cashierUserId': 'user-id',
    'amount': order['finalAmount'],
    'amountTendered': tendered,
  };

  Map<String, dynamic> table(
    String id,
    String code,
    String status, {
    int? x,
    int? y,
  }) => {
    'positionX': ?x,
    'positionY': ?y,
    'id': id,
    'tableCode': code,
    'areaId': 'area-1',
    'areaName': 'Tầng trệt',
    'branchId': 'branch-id',
    'capacity': 4,
    // After a transfer of s1 the table it left is free and the one it went to has guests.
    'status': s2Merged && id == 't2'
        ? 'Available'
        : s1TableId == 't1'
        ? status
        : id == 't1'
        ? 'Available'
        : id == s1TableId
        ? 'Occupied'
        : status,
    'qrToken': 'token-$code',
  };

  Map<String, dynamic>? _payment(bool paid) {
    final now = DateTime.now().toUtc();
    if (paid) {
      return {
        'id': s1Method == 'QR' ? 'pay-qr' : 'pay-1',
        'method': s1Method,
        'status': 'SUCCEEDED',
        'transactionRef': 'REF-${s1Method.toUpperCase()}-0001',
        if (s1Method == 'QR') 'providerCode': 'PayOS',
        'amount': 90000,
        if (s1Method != 'QR') 'amountTendered': s1Tendered,
        if (s1Method != 'QR') 'change': s1Tendered - 90000,
        'cashierUserId': 'user-id',
        'paidAtUtc': now.toIso8601String(),
      };
    }
    if (qrState == 'PENDING') {
      return {
        'id': 'pay-qr',
        'method': 'QR',
        'status': 'PENDING',
        'transactionRef': 'AICOS-REF-12345678',
        'providerCode': mockProvider ? 'Mock' : 'PayOS',
        if (!mockProvider) 'checkoutUrl': 'https://pay.payos.vn/web/abc123',
        if (!mockProvider && !omitBankQr) 'bankQrPayload': dynamicQr(90000),
        if (!mockProvider && !omitBankQr) 'bankQrFormat': vietQrFormat,
        'amount': 90000,
        'cashierUserId': 'user-id',
        'expiresAtUtc': now
            .add(Duration(minutes: qrExpired ? -5 : 10))
            .toIso8601String(),
      };
    }
    if (qrState == 'FAILED') {
      // payOS could not be reached: the attempt failed and no link ever existed.
      return {
        'id': 'pay-qr',
        'method': 'QR',
        'status': 'FAILED',
        'transactionRef': 'AICOS-REF-12345678',
        'providerCode': 'PayOS',
        'amount': 90000,
        'cashierUserId': 'user-id',
      };
    }
    if (qrState == 'RELEASED') {
      return {
        'id': 'pay-qr',
        'method': 'QR',
        'status': 'FAILED',
        'transactionRef': 'AICOS-REF-12345678',
        'providerCode': 'PayOS',
        'amount': 90000,
        'released': true,
        'cashierUserId': 'user-id',
      };
    }
    return null;
  }

  Map<String, dynamic> bill(String sessionId, String tableId, String code) {
    if (sessionId == 's1') {
      tableId = s1TableId;
      code = s1Code;
    }
    final fingerprint =
        'abcdefabcdefabcdefabcdefabcdefabcdefabcdefabcdefabcdefabcdefabc$billVersion';
    final paid = sessionId == 's1' && s1Paid;
    return {
      'id': 'bill-$sessionId',
      'sessionId': sessionId,
      'branchId': 'branch-id',
      'status': s1Closed && sessionId == 's1'
          ? 'CLOSED'
          : paid
          ? 'PAID'
          : 'UNPAID',
      'fingerprint': fingerprint,
      'needsReconciliation': false,
      'orderingAcknowledged': true,
      'qrAvailable': sessionId == 's1' && qrAvailable,
      'qrProviderCode': sessionId == 's1' && qrAvailable
          ? (mockProvider ? 'Mock' : 'PayOS')
          : null,
      'payment': sessionId != 's1' ? null : _payment(paid),
      'quote': {
        'sessionId': sessionId,
        'branchId': 'branch-id',
        'fingerprint': fingerprint,
        'tableId': tableId,
        'tableCode': code,
        'subtotal': 90000,
        'discount': billDiscount,
        'tax': 0,
        'serviceFee': 0,
        'total': 90000 - billDiscount,
        'orders': <Object>[],
        'lines': [
          {
            'orderCode': 'ORD-1',
            'name': 'Phin Sữa Đá',
            'options': 'Size M · 50% đường',
            'note': null,
            'quantity': 2,
            'unitPrice': 45000,
            'total': 90000,
          },
        ],
      },
    };
  }

  Map<String, dynamic> shiftRow({required bool open}) => {
    'id': open ? 'shift-1' : 'shift-0',
    'branchId': 'branch-id',
    'cashierId': 'user-id',
    'code': open ? 'CA-TEST' : 'CA-OLD',
    'status': open ? 'OPEN' : 'CLOSED',
    'openedAtUtc': DateTime.now()
        .toUtc()
        .subtract(const Duration(hours: 1))
        .toIso8601String(),
    'closedAtUtc': open ? null : DateTime.now().toUtc().toIso8601String(),
    'openingCash': openingCash,
    'cashCollected': open ? 25000 : 0,
    'expectedCash': open ? openingCash + 25000 : openingCash,
    'paidBills': open ? 1 : 0,
    'version': 1,
    'canClose': open && !shiftNeedsReview,
    'needsReconciliation': open && shiftNeedsReview,
    if (!open) 'countedCash': openingCash - 5000,
    if (!open) 'difference': -5000,
  };

  /// A test that needs routes the fake does not know (a service of its own) answers them here; null means "not mine".
  Future<http.Response?> Function(http.Request request)? extraRoutes;

  Future<http.Response> handle(http.Request request) async {
    final path = request.url.path;
    final extra = await extraRoutes?.call(request);
    if (extra != null) return extra;
    if (request.method == 'POST' &&
        path.contains('/customers/staff/notifications/')) {
      if (noticeReadFails) return http.Response('{}', 503);
      final what = path.split('/customers/staff/notifications/').last;
      noticeReads.add(what);
      for (final n in notificationItems) {
        if (what == 'read-all' || what == '${n['id']}/read') n['isRead'] = true;
      }
      return http.Response('', 204);
    }
    if (path.endsWith('/login') || path.endsWith('/active-branch')) {
      return authResponse(role: role);
    }
    if (path.endsWith('/me')) return jsonResponse(userJson(role: role));
    if (request.method == 'POST' &&
        path.contains('/orders/qr/sessions/') &&
        path.endsWith('/transfer')) {
      final session = path.split('/').reversed.elementAt(1);
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final key = request.headers['Idempotency-Key'];
      writes.add('POST $path');
      tableTransferPosts.add((key: key, session: session, body: body));
      // The same key is the same transfer: the saved one is returned again.
      final saved = key == null ? null : _transferByKey[key];
      if (saved != null) {
        return http.Response(
          jsonEncode(saved),
          saved['syncStatus'] == 'COMPLETED' ? 200 : 202,
          headers: {'content-type': 'application/json'},
        );
      }
      if (refuseNextTableTransferWith case final code?) {
        refuseNextTableTransferWith = null;
        return http.Response(
          jsonEncode({'errorCode': 'table.target_occupied'}),
          code,
          headers: {'content-type': 'application/json'},
        );
      }
      final target = _tableCodes.entries
          .where((e) => 'token-${e.value}' == body['targetQrToken'])
          .firstOrNull;
      if (session != 's1' ||
          body['expectedTableId'] != s1TableId ||
          target == null ||
          !{'t3', 't5'}.contains(target.key)) {
        return http.Response(
          jsonEncode({'errorCode': 'table.transfer_stale'}),
          409,
          headers: {'content-type': 'application/json'},
        );
      }
      final id = 'op-${transferOps.length + 1}';
      final sourceId = s1TableId;
      final row = {
        'id': id,
        'operationId': id,
        'sessionId': session,
        'branchId': 'branch-id',
        'sourceTableId': sourceId,
        'sourceCode': _tableCodes[sourceId],
        'tableId': target.key,
        'tableCode': target.value,
        'orders': 1,
        'actorId': 'user-id',
        'createdAtUtc': DateTime.now().toUtc().toIso8601String(),
        'syncStatus': transferSyncPending ? 'PENDING_SYNC' : 'COMPLETED',
      };
      transferSyncPending = false;
      s1TableId = target.key;
      transferOps[id] = row;
      if (key != null) _transferByKey[key] = row;
      if (dropNextTransferAnswer) {
        dropNextTransferAnswer = false;
        throw http.ClientException('answer lost');
      }
      return http.Response(
        jsonEncode(row),
        row['syncStatus'] == 'COMPLETED' ? 200 : 202,
        headers: {'content-type': 'application/json'},
      );
    }
    if (request.method == 'POST' &&
        path.contains('/orders/qr/sessions/') &&
        path.endsWith('/move-items')) {
      final session = path.split('/').reversed.elementAt(1);
      if (!itemsEnabled) return http.Response('{}', 503);
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final key = request.headers['Idempotency-Key'];
      writes.add('POST $path');
      itemPosts.add((key: key, session: session, body: body));
      final saved = key == null ? null : _itemsByKey[key];
      if (saved != null) {
        return http.Response(
          jsonEncode(saved),
          saved['syncStatus'] == 'COMPLETED' ? 200 : 202,
          headers: {'content-type': 'application/json'},
        );
      }
      if (refuseNextItemsWith case final code?) {
        refuseNextItemsWith = null;
        return http.Response(
          jsonEncode({'errorCode': itemsRefusalCode}),
          code,
          headers: {'content-type': 'application/json'},
        );
      }
      final lines = (body['lines'] as List).cast<Map<String, dynamic>>();
      final onTable = allOrders.values
          .where((o) => o['tableSessionId'] == 's1')
          .toList();
      Map<String, dynamic>? orderOf(String itemId) => onTable
          .where((o) => (o['items'] as List).any((i) => i['id'] == itemId))
          .firstOrNull;
      final freeToken = body['targetQrToken'] as String?;
      final freeCode = _tableCodes.entries
          .where((e) => 'token-${e.value}' == freeToken)
          .firstOrNull;
      final toS2 =
          body['targetSessionId'] == 's2' &&
          body['expectedTargetTableId'] == 't2' &&
          !s2Merged;
      final cups = lines.fold<int>(0, (a, l) => a + (l['quantity'] as int));
      final all = onTable.fold<int>(
        0,
        (a, o) =>
            a +
            (o['items'] as List).fold<int>(
              0,
              (s, i) => s + (i['quantity'] as int),
            ),
      );
      if (session != 's1' ||
          body['expectedSourceTableId'] != s1TableId ||
          lines.any((l) => orderOf(l['itemId'] as String) == null) ||
          cups >= all ||
          !(toS2 ||
              (freeCode != null && {'t3', 't5'}.contains(freeCode.key)))) {
        return http.Response(
          jsonEncode({'errorCode': 'table.merge_stale'}),
          409,
          headers: {'content-type': 'application/json'},
        );
      }
      final targetSession = toS2 ? 's2' : 's-new';
      final targetTable = toS2 ? 't2' : freeCode!.key;
      final targetCode = toS2 ? 'S02' : freeCode!.value;
      for (final l in lines) {
        final order = orderOf(l['itemId'] as String)!;
        final item = (order['items'] as List).firstWhere(
          (i) => i['id'] == l['itemId'],
        );
        final moved = l['quantity'] as int;
        if (moved >= (item['quantity'] as int) &&
            (order['items'] as List).length == 1) {
          order['tableSessionId'] = targetSession;
          order['tableId'] = targetTable;
          order['tableNumber'] = targetCode;
        } else {
          item['quantity'] = (item['quantity'] as int) - moved;
          final copyId = '${order['id']}-split-${allOrders.length}';
          allOrders[copyId] = {
            ...order,
            'id': copyId,
            'orderCode': '${order['orderCode']}-B',
            'tableSessionId': targetSession,
            'tableId': targetTable,
            'tableNumber': targetCode,
            'items': [
              {...item, 'id': '$copyId-i1', 'quantity': moved},
            ],
          };
        }
      }
      final row = {
        'sourceSessionId': 's1',
        'sourceTableCode': s1Code,
        'targetSessionId': targetSession,
        'tableId': targetTable,
        'tableCode': targetCode,
        'units': cups,
        'orders': lines.length,
        'openedTarget': !toS2,
        'operationId': 'items-op-1',
        'syncStatus': itemsSyncPending ? 'PENDING_SYNC' : 'COMPLETED',
      };
      itemsSyncPending = false;
      if (key != null) _itemsByKey[key] = row;
      if (dropNextItemsAnswer) {
        dropNextItemsAnswer = false;
        throw http.ClientException('answer lost');
      }
      return http.Response(
        jsonEncode(row),
        row['syncStatus'] == 'COMPLETED' ? 200 : 202,
        headers: {'content-type': 'application/json'},
      );
    }
    if (request.method == 'POST' &&
        path.contains('/orders/qr/sessions/') &&
        path.endsWith('/move-orders')) {
      final session = path.split('/').reversed.elementAt(1);
      if (!moveEnabled) return http.Response('{}', 503);
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final key = request.headers['Idempotency-Key'];
      writes.add('POST $path');
      movePosts.add((key: key, session: session, body: body));
      final saved = key == null ? null : _moveByKey[key];
      if (saved != null) {
        return http.Response(
          jsonEncode(saved),
          saved['syncStatus'] == 'COMPLETED' ? 200 : 202,
          headers: {'content-type': 'application/json'},
        );
      }
      if (refuseNextMoveWith case final code?) {
        refuseNextMoveWith = null;
        return http.Response(
          jsonEncode({'errorCode': moveRefusalCode}),
          code,
          headers: {'content-type': 'application/json'},
        );
      }
      final ids = (body['orderIds'] as List).cast<String>();
      final onTable = allOrders.values
          .where((o) => o['tableSessionId'] == 's1')
          .toList();
      final freeToken = body['targetQrToken'] as String?;
      final freeCode = _tableCodes.entries
          .where((e) => 'token-${e.value}' == freeToken)
          .firstOrNull;
      final toS2 =
          body['targetSessionId'] == 's2' &&
          body['expectedTargetTableId'] == 't2' &&
          !s2Merged;
      if (session != 's1' ||
          body['expectedSourceTableId'] != s1TableId ||
          ids.any((i) => !onTable.any((o) => o['id'] == i)) ||
          ids.length >= onTable.length ||
          !(toS2 ||
              (freeCode != null && {'t3', 't5'}.contains(freeCode.key)))) {
        return http.Response(
          jsonEncode({'errorCode': 'table.merge_stale'}),
          409,
          headers: {'content-type': 'application/json'},
        );
      }
      final targetSession = toS2 ? 's2' : 's-new';
      final targetTable = toS2 ? 't2' : freeCode!.key;
      final targetCode = toS2 ? 'S02' : freeCode!.value;
      for (final o in allOrders.values.where((o) => ids.contains(o['id']))) {
        o['tableSessionId'] = targetSession;
        o['tableId'] = targetTable;
        o['tableNumber'] = targetCode;
      }
      final row = {
        'sourceSessionId': 's1',
        'sourceTableCode': s1Code,
        'targetSessionId': targetSession,
        'tableId': targetTable,
        'tableCode': targetCode,
        'orders': ids.length,
        'openedTarget': !toS2,
        'operationId': 'move-op-1',
        'syncStatus': moveSyncPending ? 'PENDING_SYNC' : 'COMPLETED',
      };
      moveSyncPending = false;
      if (key != null) _moveByKey[key] = row;
      if (dropNextMoveAnswer) {
        dropNextMoveAnswer = false;
        throw http.ClientException('answer lost');
      }
      return http.Response(
        jsonEncode(row),
        row['syncStatus'] == 'COMPLETED' ? 200 : 202,
        headers: {'content-type': 'application/json'},
      );
    }
    if (path.contains('/orders/qr/sessions/') && path.endsWith('/merge')) {
      final session = path.split('/').reversed.elementAt(1);
      if (!mergeEnabled) return http.Response('{}', 503);
      if (request.method == 'GET') {
        final source = request.url.queryParameters['sourceSessionId'];
        mergeChecks.add('$session<$source');
        return jsonResponse({
          'sessionId': session,
          'sourceSessionId': source,
          'eligible': mergeReasons.isEmpty,
          'reasons': mergeReasons,
          'sourceOrders': 2,
          'sourceAmount': s2Due,
        });
      }
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final key = request.headers['Idempotency-Key'];
      writes.add('POST $path');
      mergePosts.add((key: key, session: session, body: body));
      final saved = key == null ? null : _mergeByKey[key];
      if (saved != null) {
        return http.Response(
          jsonEncode(saved),
          saved['syncStatus'] == 'COMPLETED' ? 200 : 202,
          headers: {'content-type': 'application/json'},
        );
      }
      if (refuseNextMergeWith case final code?) {
        refuseNextMergeWith = null;
        return http.Response(
          jsonEncode({'errorCode': mergeRefusalCode}),
          code,
          headers: {'content-type': 'application/json'},
        );
      }
      if (session != 's1' ||
          body['sourceSessionId'] != 's2' ||
          s2Merged ||
          body['expectedSourceTableId'] != 't2' ||
          body['expectedTargetTableId'] != s1TableId) {
        return http.Response(
          jsonEncode({'errorCode': 'table.merge_stale'}),
          409,
          headers: {'content-type': 'application/json'},
        );
      }
      s2Merged = true;
      final row = {
        'sessionId': 's1',
        'tableId': s1TableId,
        'tableCode': s1Code,
        'sourceSessionId': 's2',
        'sourceTableCode': 'S02',
        'orders': 2,
        'operationId': 'merge-op-1',
        'syncStatus': mergeSyncPending ? 'PENDING_SYNC' : 'COMPLETED',
      };
      mergeSyncPending = false;
      transferOps['merge-op-1'] = {
        ...row,
        'id': 'merge-op-1',
        'branchId': 'branch-id',
        'sourceTableId': 't2',
        'sourceCode': 'S02',
        'actorId': 'user-id',
        'createdAtUtc': DateTime.now().toUtc().toIso8601String(),
        'kind': 'MERGE',
      };
      if (key != null) _mergeByKey[key] = row;
      if (dropNextMergeAnswer) {
        dropNextMergeAnswer = false;
        throw http.ClientException('answer lost');
      }
      return http.Response(
        jsonEncode(row),
        row['syncStatus'] == 'COMPLETED' ? 200 : 202,
        headers: {'content-type': 'application/json'},
      );
    }
    if (path.contains('/orders/qr/sessions/') &&
        path.endsWith('/seating-link')) {
      final session = path.split('/').reversed.elementAt(1);
      seatingCalls.add('${request.method} $session');
      if (!seatingEnabled) return http.Response('{}', 503);
      if (request.method == 'POST' && refuseNextSeatingWith != null) {
        final code = refuseNextSeatingWith!;
        refuseNextSeatingWith = null;
        return http.Response(
          jsonEncode({'errorCode': 'seating.conflict'}),
          code,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.method == 'POST') {
        final target =
            (jsonDecode(request.body) as Map)['targetSessionId'] as String;
        if (target == session || !{'s1', 's2'}.contains(target)) {
          return http.Response(
            jsonEncode({'errorCode': 'seating.invalid'}),
            409,
            headers: {'content-type': 'application/json'},
          );
        }
        seatingGroup
          ..add(session)
          ..add(target);
      } else if (request.method == 'DELETE') {
        seatingGroup.remove(session);
        if (seatingGroup.length < 2) seatingGroup.clear();
      }
      return jsonResponse(seatingJson(session));
    }
    if (path.endsWith('/payments/bills/bill-s1/split-plan')) {
      if (request.method == 'GET') {
        return splitReadStatus == 200
            ? jsonResponse(splitPlanJson())
            : http.Response('{}', splitReadStatus);
      }
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      writes.add('PUT $path');
      splitPuts.add((key: request.headers['Idempotency-Key'], body: body));
      // The same key is the same save: the Backend answers again with what it saved.
      if (request.headers['Idempotency-Key'] case final key?) {
        if (splitPuts.where((p) => p.key == key).length > 1) {
          return jsonResponse(splitPlanJson());
        }
      }
      if (body['version'] != splitVersion || !splitEditable) {
        return http.Response(
          jsonEncode({'errorCode': 'split.stale'}),
          409,
          headers: {'content-type': 'application/json'},
        );
      }
      splitGroups = [
        for (final g in (body['groups'] as List).cast<Map<String, dynamic>>())
          {...g},
      ];
      splitVersion++;
      splitHistoryRows.insert(0, {
        'createdAtUtc': DateTime.now().toUtc().toIso8601String(),
        'actorId': 'user-id',
      });
      if (loseNextSplitAnswer) {
        loseNextSplitAnswer = false;
        throw http.ClientException('answer lost');
      }
      return jsonResponse(splitPlanJson());
    }
    if (path.endsWith('/payments/bills/bill-s1/split-plan/history')) {
      return jsonResponse(splitHistoryRows);
    }
    if (request.method == 'GET' && path.endsWith('/orders/qr/transfers')) {
      final tableId = request.url.queryParameters['tableId'];
      return jsonResponse([
        for (final row in transferOps.values.toList().reversed)
          if (row['tableId'] == tableId || row['sourceTableId'] == tableId) row,
      ]);
    }
    if (request.method == 'GET' && path.contains('/orders/qr/transfers/')) {
      final row = transferOps[path.split('/').last];
      return row == null ? http.Response('{}', 404) : jsonResponse(row);
    }
    if (request.method == 'GET' && path.endsWith('/api/v1/customers/')) {
      customerQueries.add({...request.url.queryParameters});
      if (customerLookupFails) return http.Response('{}', 503);
      final term = request.url.queryParameters['search'] ?? '';
      return jsonResponse({
        'items': [
          for (final m in members)
            if (((m['phone'] as String?) ?? '').contains(term) ||
                ((m['email'] as String?) ?? '').toLowerCase().contains(term))
              m,
        ],
      });
    }
    if (request.method == 'POST' &&
        path.endsWith('/api/v1/customers/vouchers/validate')) {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      voucherChecks.add(body);
      final discount = voucherCodes[body['code']];
      if (discount == null) {
        return http.Response(
          jsonEncode({'errorCode': 'not_found'}),
          404,
          headers: {'content-type': 'application/json'},
        );
      }
      final amount = body['orderAmount'] as int;
      return jsonResponse({
        'code': body['code'],
        'orderAmount': amount,
        'discount': discount,
        'amountToPay': amount - discount,
      });
    }
    if (request.method == 'POST' && path.endsWith('/api/v1/orders/')) {
      writes.add('POST $path');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final key = request.headers['Idempotency-Key'];
      orderPosts.add((key: key, body: body));
      if (dropNextOrderBeforeApply) {
        dropNextOrderBeforeApply = false;
        throw http.ClientException('request lost');
      }
      if (refuseNextOrderWith case final code?) {
        refuseNextOrderWith = null;
        return http.Response(
          jsonEncode({'errorCode': refuseOrderCode ?? 'conflict'}),
          code,
          headers: {'content-type': 'application/json'},
        );
      }
      final order = orders.putIfAbsent(key ?? 'none', () {
        final n = orders.length + 1;
        final takeaway = body['type'] == 'Takeaway';
        final lines = (body['items'] as List).cast<Map<String, dynamic>>();
        final prices = {'prod-1': 45000, 'prod-2': 49000};
        return {
          'id': 'order-$n',
          'orderCode': 'ORD-NEW$n',
          'branchId': 'branch-id',
          'status': 'Confirmed',
          'paymentStatus': 'Unpaid',
          'type': takeaway ? 'Takeaway' : 'DineIn',
          'finalAmount': takeaway
              ? lines.fold<int>(
                  0,
                  (s, l) =>
                      s + prices[l['productId']]! * (l['quantity'] as int),
                )
              : 45000,
          'tableId': body['tableId'],
          'tableNumber': body['tableNumber'],
          'note': body['note'],
          'customerId': body['customerId'],
          'createdAtUtc': DateTime.now().toUtc().toIso8601String(),
          'items': takeaway
              ? [
                  for (final l in lines)
                    {
                      'productName': l['productId'] == 'prod-1'
                          ? 'Phin Sữa Đá'
                          : 'Trà đào',
                      'quantity': l['quantity'],
                    },
                ]
              : <Object>[],
        };
      });
      allOrders[order['id'] as String] = order;
      if (loseNextOrderAnswer) {
        loseNextOrderAnswer = false;
        throw http.ClientException('answer lost');
      }
      return jsonResponse(order);
    }
    if (request.method == 'POST' && path.contains('/payments/bills/')) {
      if (path.endsWith('/payments/transfer')) {
        writes.add('POST $path');
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        transferPosts.add((
          key: request.headers['Idempotency-Key'],
          body: body,
        ));
        if (dropNextTransferBeforeApply) {
          dropNextTransferBeforeApply = false;
          throw http.ClientException('request lost');
        }
        if (refuseNextTransferWith case final code?) {
          refuseNextTransferWith = null;
          return http.Response(
            jsonEncode({'errorCode': 'conflict'}),
            code,
            headers: {'content-type': 'application/json'},
          );
        }
        if (!s1Paid) {
          s1Paid = true;
          s1Method = 'Transfer';
          s1Tendered = body['amountTendered'] as int;
        }
        if (loseNextTransferAnswer) {
          loseNextTransferAnswer = false;
          throw http.ClientException('answer lost');
        }
        return jsonResponse(bill('s1', 't1', 'S01'));
      }
      if (path.endsWith('/payments/qr')) {
        writes.add('POST $path');
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        qrPosts.add((key: request.headers['Idempotency-Key'], body: body));
        if (dropNextQrBeforeApply) {
          dropNextQrBeforeApply = false;
          throw http.ClientException('request lost');
        }
        if (refuseNextQrWith case final code?) {
          refuseNextQrWith = null;
          return http.Response(
            jsonEncode({'errorCode': 'conflict'}),
            code,
            headers: {'content-type': 'application/json'},
          );
        }
        qrState ??= 'PENDING';
        if (loseNextQrAnswer) {
          loseNextQrAnswer = false;
          throw http.ClientException('answer lost');
        }
        return jsonResponse(bill('s1', 't1', 'S01'));
      }
      if (path.endsWith('/payments/pay-qr/query')) {
        queryPosts.add(path);
        if (payosPaidOnQuery && !s1Paid) {
          s1Paid = true;
          s1Method = 'QR';
          qrState = null;
        }
        return jsonResponse(bill('s1', 't1', 'S01'));
      }
      if (path.endsWith('/payments/pay-qr/cancel')) {
        writes.add('POST $path');
        cancelPosts.add(path);
        if (cancelRefuseCode case final code?) {
          return http.Response(
            jsonEncode({'errorCode': code}),
            409,
            headers: {'content-type': 'application/json'},
          );
        }
        qrState = 'RELEASED';
        return jsonResponse(bill('s1', 't1', 'S01'));
      }
    }
    if (request.method == 'POST' &&
        path.contains('/payments/bills/') &&
        path.endsWith('/payments/cash')) {
      writes.add('POST $path');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      cashPosts.add((key: request.headers['Idempotency-Key'], body: body));
      if (dropNextCashBeforeApply) {
        dropNextCashBeforeApply = false;
        throw http.ClientException('request lost');
      }
      if (refuseNextCashWith case final code?) {
        refuseNextCashWith = null;
        return http.Response(
          jsonEncode({'errorCode': 'conflict'}),
          code,
          headers: {'content-type': 'application/json'},
        );
      }
      // A repeated key answers the same payment; the cash is recorded once.
      if (!s1Paid) {
        s1Paid = true;
        s1Tendered = body['amountTendered'] as int;
      }
      if (loseNextCashAnswer) {
        loseNextCashAnswer = false;
        throw http.ClientException('answer lost');
      }
      return jsonResponse(bill('s1', 't1', 'S01'));
    }
    if (request.method == 'POST' && path.contains('/payments/cashier-shifts')) {
      writes.add('POST $path');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      shiftPosts.add((
        path: path,
        key: request.headers['Idempotency-Key'],
        body: body,
      ));
      if (refuseNextShiftWith case final code?) {
        refuseNextShiftWith = null;
        return http.Response(
          jsonEncode({'errorCode': 'conflict'}),
          code,
          headers: {'content-type': 'application/json'},
        );
      }
      final closing = path.endsWith('/close');
      if (closing) {
        hasOpenShift = false;
        hasClosedShift = true;
      } else {
        hasOpenShift = true;
        openingCash = body['openingCash'] as int;
      }
      if (loseNextShiftAnswer) {
        loseNextShiftAnswer = false;
        throw http.ClientException('answer lost');
      }
      return jsonResponse(shiftRow(open: !closing));
    }
    final qrRoute = RegExp(
      r'/payments/staff/takeaway/([^/]+)/payos(?:/([^/]+)/(query|cancel))?$',
    ).firstMatch(path);
    if (qrRoute != null) {
      final order = allOrders[Uri.decodeComponent(qrRoute.group(1)!)];
      if (order == null || takeawayQrMissing) {
        return http.Response('{}', 404);
      }
      final id = order['id'] as String;
      if (request.method == 'GET') {
        return jsonResponse(takeawayQrSnapshot(order));
      }
      writes.add('POST $path');
      if (qrRoute.group(3) == null) {
        takeawayQrPosts.add((
          path: path,
          key: request.headers['Idempotency-Key'],
          amount: (jsonDecode(request.body) as Map<String, dynamic>)['amount'],
        ));
        // One live QR per order: a repeated key answers the same QR. A cancelled one is replaced by a new one (newer Backend).
        final now = takeawayQr[id];
        if (now == null || (now == 'Released' && !takeawayQrOnePerOrder)) {
          takeawayQr[id] = 'Pending';
          takeawayQrMade[id] = (takeawayQrMade[id] ?? 0) + 1;
        }
        if (loseNextTakeawayQrCreate) {
          loseNextTakeawayQrCreate = false;
          throw http.ClientException('answer lost');
        }
      } else if (qrRoute.group(3) == 'query') {
        if (takeawayQrQueryFails) return http.Response('{}', 503);
        if (takeawayQrPaidOnQuery && takeawayQr[id] == 'Pending') {
          takeawayQr[id] = 'Confirmed';
          order['paymentStatus'] = 'Paid';
        }
      } else if (takeawayQr[id] == 'Pending') {
        takeawayQr[id] = 'Released';
      }
      return jsonResponse(takeawayQrSnapshot(order));
    }
    if (request.method == 'POST' &&
        (path.endsWith('/payments/transactions/cash') ||
            path.endsWith('/payments/transactions/transfer'))) {
      writes.add('POST $path');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final key = request.headers['Idempotency-Key'];
      takeawayPayPosts.add((path: path, key: key, body: body));
      if (dropNextTakeawayPayBeforeApply) {
        dropNextTakeawayPayBeforeApply = false;
        throw http.ClientException('request lost');
      }
      if (transferChannelOff && path.endsWith('/transfer')) {
        return http.Response(
          jsonEncode({'errorCode': 'dependency_unavailable'}),
          503,
          headers: {'content-type': 'application/json'},
        );
      }
      if (refuseNextTakeawayPayWith case final code?) {
        refuseNextTakeawayPayWith = null;
        return http.Response(
          jsonEncode({'errorCode': 'conflict'}),
          code,
          headers: {'content-type': 'application/json'},
        );
      }
      final order = allOrders[body['orderId']]!;
      final method = path.endsWith('/cash') ? 'Cash' : 'Transfer';
      final tendered = body['amountTendered'] as int;
      // A repeated key answers the same payment; the money is recorded once.
      if (order['paymentStatus'] != 'Paid') {
        order['paymentStatus'] = 'Paid';
        takeawayPayments[order['id'] as String] = [
          takeawayPayment(order, method, tendered),
        ];
      }
      if (loseNextTakeawayPayAnswer) {
        loseNextTakeawayPayAnswer = false;
        throw http.ClientException('answer lost');
      }
      final answer = takeawayPayment(order, method, tendered);
      if (mismatchNextTakeawayReceipt) {
        mismatchNextTakeawayReceipt = false;
        answer['amount'] = 1;
      }
      return jsonResponse({
        'payment': answer,
        'change': tendered - (order['finalAmount'] as int),
      });
    }
    if (request.method == 'POST' &&
        path.contains('/qr/sessions/') &&
        path.endsWith('/close')) {
      writes.add('POST $path');
      closePosts.add(path);
      if (dropNextCloseBeforeApply) {
        dropNextCloseBeforeApply = false;
        throw http.ClientException('request lost');
      }
      if (refuseNextCloseWith case final code?) {
        refuseNextCloseWith = null;
        return http.Response(
          jsonEncode({'errorCode': 'conflict'}),
          code,
          headers: {'content-type': 'application/json'},
        );
      }
      s1Closed = true;
      if (loseNextCloseAnswer) {
        loseNextCloseAnswer = false;
        throw http.ClientException('answer lost');
      }
      return jsonResponse({});
    }
    final orderDiscountPath = RegExp(
      r'/api/v1/orders/([^/]+)/manual-discount$',
    ).firstMatch(path);
    if (orderDiscountPath != null) {
      final order = allOrders[orderDiscountPath.group(1)];
      if (order == null || orderDiscountMissing) {
        return http.Response('{}', 404);
      }
      if (request.method == 'PUT') {
        writes.add('PUT $path');
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final key = request.headers['Idempotency-Key'];
        orderDiscountPuts.add((key: key, body: body));
        final view = orderDiscountView(order);
        if (view['canEdit'] != true) {
          return http.Response(
            jsonEncode({'errorCode': view['reasonCode']}),
            409,
            headers: {'content-type': 'application/json'},
          );
        }
        final answer = orderDiscountByKey.putIfAbsent(key ?? 'none', () {
          final original = view['subtotal'] as int;
          final value = body['value'] as num;
          final mode = body['mode'] as String;
          final discount = mode == 'AMOUNT'
              ? value.toInt()
              : (original * value / 100).floor();
          order['originalAmount'] = original;
          order['discountAmount'] = discount;
          order['finalAmount'] = original - discount;
          orderDiscount[order['id'] as String] = (
            revision: (view['revision'] as int) + 1,
            mode: mode,
            value: value,
          );
          return orderDiscountView(order);
        });
        if (loseNextOrderDiscountAnswer) {
          loseNextOrderDiscountAnswer = false;
          throw http.ClientException('answer lost');
        }
        return jsonResponse(answer);
      }
      return jsonResponse(orderDiscountView(order));
    }
    if (request.method == 'PUT' && path.endsWith('/manual-discount')) {
      writes.add('PUT $path');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final key = request.headers['Idempotency-Key'];
      discountPuts.add((key: key, body: body));
      if (dropNextDiscountBeforeApply) {
        dropNextDiscountBeforeApply = false;
        throw http.ClientException('request lost');
      }
      if (refuseNextDiscountWith case final code?) {
        refuseNextDiscountWith = null;
        return http.Response(
          jsonEncode({'errorCode': 'conflict'}),
          code,
          headers: {'content-type': 'application/json'},
        );
      }
      final answer = discountByKey.putIfAbsent(key ?? 'none', () {
        discountRevision += 1;
        final value = body['value'] as num;
        // A removed discount is kept as a revision with value 0, like the real Backend's history.
        discountMode = body['mode'] as String;
        discountValue = value;
        return discountView();
      });
      if (loseNextDiscountAnswer) {
        loseNextDiscountAnswer = false;
        throw http.ClientException('answer lost');
      }
      return jsonResponse(answer);
    }
    final linePost = RegExp(
      r'/api/v1/orders/([^/]+)/line-cancellation$',
    ).firstMatch(path);
    if (request.method == 'POST' && linePost != null) {
      writes.add('POST $path');
      final order = allOrders[linePost.group(1)]!;
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final key = request.headers['Idempotency-Key'];
      lineCancelPosts.add((key: key, body: body));
      if (dropNextCancelBeforeApply) {
        dropNextCancelBeforeApply = false;
        throw http.ClientException('request lost');
      }
      if (refuseNextCancelWith case final code?) {
        refuseNextCancelWith = null;
        return http.Response(
          jsonEncode({'errorCode': 'conflict'}),
          code,
          headers: {'content-type': 'application/json'},
        );
      }
      final op = cancelByKey.putIfAbsent(key ?? 'none', () {
        final created = cancelOperation(
          order,
          reason: body['reason'] as String,
          scope: 'LINES',
        );
        cancelOps[order['id'] as String] = created;
        lineCancelChosen[order['id'] as String] = {
          for (final l in (body['lines'] as List).cast<Map>())
            l['itemId'] as String: l['quantity'] as int,
        };
        return created;
      });
      if (loseNextCancelAnswer) {
        loseNextCancelAnswer = false;
        throw http.ClientException('answer lost');
      }
      return jsonResponse(op);
    }
    final cancelPost = RegExp(
      r'/api/v1/orders/([^/]+)/cancellation(?:/([^/]+)/retry)?$',
    ).firstMatch(path);
    if (request.method == 'POST' && cancelPost != null) {
      writes.add('POST $path');
      final order = allOrders[cancelPost.group(1)]!;
      if (cancelPost.group(2) != null) {
        cancelRetries.add(order['id'] as String);
        final op = cancelOps[order['id']]!;
        final lines = op['scope'] == 'LINES';
        cancelOps[order['id'] as String] = cancelOperation(
          order,
          state: 'COMPLETED',
          reason: op['reason'] as String,
          version: (op['version'] as int) + 1,
          scope: lines ? 'LINES' : 'ORDER',
        );
        if (lines) {
          for (final e in (lineCancelChosen[order['id']] ?? {}).entries) {
            for (final item in (order['items'] as List).cast<Map>()) {
              if ((item['itemId'] ?? 'item-${order['id']}') == e.key) {
                item['originalQuantity'] ??= item['quantity'];
                item['quantity'] = (item['quantity'] as int) - e.value;
              }
            }
          }
        } else {
          order['status'] = 'Cancelled';
        }
        return jsonResponse(cancelOps[order['id']]!);
      }
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final key = request.headers['Idempotency-Key'];
      orderCancelPosts.add((key: key, body: body));
      if (dropNextCancelBeforeApply) {
        dropNextCancelBeforeApply = false;
        throw http.ClientException('request lost');
      }
      if (refuseNextCancelWith case final code?) {
        refuseNextCancelWith = null;
        return http.Response(
          jsonEncode({'errorCode': 'conflict'}),
          code,
          headers: {'content-type': 'application/json'},
        );
      }
      final op = cancelByKey.putIfAbsent(key ?? 'none', () {
        final created = cancelOperation(
          order,
          reason: body['reason'] as String,
        );
        cancelOps[order['id'] as String] = created;
        return created;
      });
      if (loseNextCancelAnswer) {
        loseNextCancelAnswer = false;
        throw http.ClientException('answer lost');
      }
      return jsonResponse(op);
    }
    if (request.method == 'POST' && path.endsWith('/deliver')) {
      writes.add('POST $path');
      final id = path.split('/').reversed.elementAt(1);
      deliverPosts.add(id);
      if (dropNextDeliverBeforeApply) {
        dropNextDeliverBeforeApply = false;
        throw http.ClientException('request lost');
      }
      if (refuseNextDeliverWith case final code?) {
        refuseNextDeliverWith = null;
        return http.Response(
          jsonEncode({'errorCode': 'conflict'}),
          code,
          headers: {'content-type': 'application/json'},
        );
      }
      allOrders[id]!['deliveredAtUtc'] ??= DateTime.now()
          .toUtc()
          .toIso8601String();
      if (loseNextDeliverAnswer) {
        loseNextDeliverAnswer = false;
        throw http.ClientException('answer lost');
      }
      return jsonResponse({});
    }
    if (request.method != 'GET') {
      writes.add('${request.method} $path');
      return jsonResponse({});
    }
    reads.add('$path${request.url.hasQuery ? '?${request.url.query}' : ''}');
    if (path.endsWith('/branches/active')) {
      return jsonResponse([
        {'id': 'branch-id', 'name': 'Chi nhánh thử', 'status': 'Active'},
      ]);
    }
    if (path.contains('/identity/branches/')) {
      return jsonResponse({
        'id': 'branch-id',
        'name': 'Chi nhánh thử',
        'status': 'Active',
      });
    }
    if (path.contains('/payments/bills/') && path.endsWith('/invoice')) {
      invoiceReads.add(path);
      if (invoiceFails) return http.Response('{}', 503);
      return jsonResponse(bill('s1', 't1', 'S01'));
    }
    if (path.endsWith('/staff/transfer-qr')) {
      return jsonResponse(
        transferQrAvailable
            ? {'available': true, 'payload': staticQr()}
            : {'available': false},
      );
    }
    if (path.endsWith('/cashier-shifts/cash-precheck')) {
      return jsonResponse({
        'cashierId': 'user-id',
        'branchId': 'branch-id',
        'allowed': precheckAllowed,
        'requiresOpenShift': true,
        'shiftStatus': precheckAllowed ? 'OPEN' : 'MISSING',
        'reasonCode': precheckAllowed
            ? 'cashier.allowed'
            : 'cashier.open_shift_required',
      });
    }
    if (path.endsWith('/close-eligibility')) {
      final body = closeEligibilityBody;
      if (body == null) return http.Response('{}', 404);
      return jsonResponse({
        ...body,
        'canClose': s1Closed ? false : body['canClose'],
        'reasons': s1Closed ? ['qr.session_closed'] : body['reasons'],
      });
    }
    if (path.endsWith('/orders/qr/sessions/s1/bill')) {
      if (ordersListFails) return http.Response('{}', 503);
      return jsonResponse({
        'sessionId': 's1',
        'status': s1Closed ? 'Closed' : 'Open',
        'due': 0,
        'checkoutLocked': s1Locked,
        // The rounds of the session (as the real bill names its orders); the order list itself carries no session.
        'orders': [
          for (final o in allOrders.values)
            if (o['tableSessionId'] == 's1')
              {
                'orderId': o['id'],
                'orderCode': o['orderCode'],
                'status': o['status'],
                'finalAmount': o['finalAmount'],
                'createdAtUtc': o['createdAtUtc'],
                'deliveredAtUtc': o['deliveredAtUtc'],
                'items': o['items'],
              },
        ],
      });
    }
    if (path.endsWith('/customers/staff/notifications')) {
      if (notificationsFail) return http.Response('{}', 503);
      return jsonResponse({'items': notificationItems});
    }
    final shiftRead = RegExp(
      r'/cashier-shifts/([^/]+?)(/transactions)?$',
    ).firstMatch(path);
    if (shiftRead != null && shiftRead.group(1) != 'cash-precheck') {
      final id = shiftRead.group(1)!;
      final open = id == 'shift-1';
      if (shiftRead.group(2) != null) {
        if (shiftTransactionsFail) return http.Response('{}', 503);
        return jsonResponse([
          for (final row in shiftTransactions[id] ?? <Map<String, dynamic>>[])
            {...row, 'shiftId': id, 'branchId': 'branch-id'},
        ]);
      }
      return jsonResponse({...shiftRow(open: open), 'id': id});
    }
    if (path.endsWith('/cashier-shifts')) {
      return jsonResponse([
        if (hasOpenShift) shiftRow(open: true),
        if (hasClosedShift) shiftRow(open: false),
      ]);
    }
    if (path.endsWith('/reporting/collections')) {
      if (collectionsFail) return http.Response('{}', 503);
      final q = request.url.queryParameters;
      collectionQueries.add(q);
      final earlier =
          earlierCollectionRows != null &&
          !DateTime.parse(q['to']!).isAfter(CashierPeriod.today().from);
      final rows = collectionsEmpty
          ? <(String, int, DateTime)>[]
          : (earlier ? earlierCollectionRows : collectionRows) ??
                [
                  ('Cash', 25000, DateTime.now()),
                  ('QR', 50000, DateTime.now()),
                ];
      int sum(bool Function(String) isMethod) =>
          rows.where((r) => isMethod(r.$1)).fold<int>(0, (s, r) => s + r.$2);
      final cash = sum((m) => m == 'Cash');
      final qr = sum({'QR', 'VietQR', 'Mock'}.contains);
      final other = sum(
        (m) => m != 'Cash' && !{'QR', 'VietQR', 'Mock'}.contains(m),
      );
      final more = collectionsMore;
      return jsonResponse({
        'branchId': 'branch-id',
        'from': q['from'],
        'to': q['to'],
        'confirmedCollected': cash + qr + other + (more == null ? 0 : 1000000),
        'cashCollected': cash + (more == null ? 0 : 1000000),
        'qrCollected': qr,
        'otherCollected': other,
        'transactions': more ?? rows.length,
        'metric': 'CONFIRMED_COLLECTIONS_NOT_NET_SALES',
        'hasMore': more != null,
        'rows': [
          for (final (i, row) in rows.indexed)
            {
              'eventId': 'event-$i',
              'branchId': 'branch-id',
              'method': row.$1,
              'amount': row.$2,
              'reference': 'REF-$i',
              'paidAtUtc':
                  (earlier
                          ? DateTime.parse(
                              q['from']!,
                            ).add(const Duration(hours: 1))
                          : row.$3)
                      .toUtc()
                      .toIso8601String(),
              'status': 'SUCCEEDED',
              // Event 0 is a table bill, 1 an order, 2 is neither and was recovered by the reconciliation.
              if (i % 3 == 0) 'billId': 'bill-$i',
              if (i % 3 == 0)
                'shiftId': collectionShiftUnlisted ? 'shift-9' : 'shift-1',
              if (i % 3 == 0 || i % 3 == 2) 'cashierId': 'user-id',
              if (i % 3 == 1) 'orderId': 'order-$i',
              if (i % 3 == 2) 'recovered': true,
            },
        ],
      });
    }
    if (request.method == 'GET' && path.endsWith('/tables/facilities')) {
      return jsonResponse([
        if (layoutUnitsPlan)
          for (final (type, x, y, w, h) in const [
            ('Bar', 8, 5, 2, 1),
            ('Outdoor', 0, 1, 6, 4),
            ('Outdoor', 0, 5, 11, 4),
            ('Stairs', 1, 4, 1, 1),
            ('Wc', 9, 7, 1, 1),
          ])
            {
              'id': 'f-$type-$x-$y',
              'branchId': 'branch-id',
              'areaId': 'area-1',
              'type': type,
              'positionX': x,
              'positionY': y,
              'width': w,
              'height': h,
            },
      ]);
    }
    if (path.endsWith('/floor-plan')) {
      if (floorPlanFails) return http.Response('{}', 503);
      return jsonResponse({
        'branchId': 'branch-id',
        'areas': [
          if (layoutUnitsPlan)
            {
              'id': 'area-1',
              'name': 'Tầng trệt',
              'tables': [
                for (final (i, (code, x, y)) in const [
                  ('A01', 200, 210),
                  ('A02', 200, 300),
                  ('A03', 30, 210),
                  ('A04', 30, 300),
                  ('A05', 120, 300),
                  ('A06', 120, 210),
                  ('T1', 140, 40),
                  ('T2', 140, 110),
                  ('T3', 60, 40),
                ].indexed)
                  table('t${i + 1}', code, 'Available', x: x, y: y),
              ],
            }
          else if (mockupPlan)
            {
              'id': 'area-1',
              'name': 'Tầng 1',
              'tables': [
                for (var i = 0; i < 12; i++)
                  table(
                    't${i + 1}',
                    'S${(i + 1).toString().padLeft(2, '0')}',
                    [0, 1, 3, 5, 7, 8].contains(i) ? 'Occupied' : 'Available',
                    x: i % 4,
                    y: 1 + i ~/ 4,
                  ),
              ],
              'facilities': [
                {
                  'type': 'Bar',
                  'positionX': 0,
                  'positionY': 0,
                  'width': 4,
                  'height': 1,
                },
                {
                  'type': 'AirConditioned',
                  'positionX': 0,
                  'positionY': 1,
                  'width': 4,
                  'height': 3,
                },
                {
                  'type': 'Wc',
                  'positionX': 4,
                  'positionY': 1,
                  'width': 1,
                  'height': 2,
                },
                {
                  'type': 'Entrance',
                  'positionX': 1,
                  'positionY': 4,
                  'width': 2,
                  'height': 1,
                },
              ],
            }
          else
            {
              'id': 'area-1',
              'name': 'Tầng trệt',
              'tables': [
                table(
                  't1',
                  'S01',
                  'Occupied',
                  x: placedTables ? 0 : null,
                  y: placedTables ? 0 : null,
                ),
                table(
                  't2',
                  'S02',
                  'Occupied',
                  x: placedTables ? 1 : null,
                  y: placedTables ? 0 : null,
                ),
                table(
                  't3',
                  'S03',
                  'Available',
                  x: placedTables ? 0 : null,
                  y: placedTables ? 1 : null,
                ),
                table('t4', 'S04', 'OutOfService'),
              ],
              if (placedTables)
                'facilities': [
                  {
                    'type': 'Bar',
                    'positionX': 2,
                    'positionY': 0,
                    'width': 1,
                    'height': 2,
                  },
                  {'type': 'Wc', 'positionX': 3, 'positionY': 0},
                ],
            },
          if (secondArea)
            {
              'id': 'area-2',
              'name': 'Tầng 2',
              'tables': [
                {
                  ...table('t5', 'T201', 'Available'),
                  'areaId': 'area-2',
                  'areaName': 'Tầng 2',
                },
              ],
            },
        ],
      });
    }
    if (path.endsWith('/qr/sessions')) {
      if (unauthorizedSessions) return http.Response('{}', 401);
      return jsonResponse([
        if (!s1Closed)
          {
            'id': 's1',
            'tableId': s1TableId,
            'tableCode': s1Code,
            'openedAtUtc': DateTime.now()
                .toUtc()
                .subtract(const Duration(minutes: 30))
                .toIso8601String(),
            'due': 90000 + (s2Merged ? s2Due : 0),
            'orders': ?s1Orders,
            'billRequestedAtUtc': DateTime.now().toUtc().toIso8601String(),
            'billRequestedMethod': ?billMethod,
          },
        if (!s2Merged)
          {
            'id': 's2',
            'tableId': 't2',
            'tableCode': 'S02',
            'openedAtUtc': DateTime.now()
                .toUtc()
                .subtract(const Duration(minutes: 5))
                .toIso8601String(),
            'due': s2Due,
            'orders': ?s2Orders,
            'billRequestedAtUtc': null,
          },
      ]);
    }
    if (path.endsWith('/payments/bills')) {
      final id = request.url.queryParameters['sessionId'];
      if (id == 's1' && !s1BillEmpty) {
        return jsonResponse(bill('s1', 't1', 'S01'));
      }
      return http.Response(
        jsonEncode({'errorCode': 'billing.empty'}),
        409,
        headers: {'content-type': 'application/json'},
      );
    }
    if (path.endsWith('/orders/staff/takeaway-summary')) {
      final open = takeawayOrders.where(
        (o) =>
            !{'Completed', 'Cancelled', 'NoShow'}.contains(o['status']) &&
            !(o['paymentStatus'] == 'Paid' && o['deliveredAtUtc'] != null),
      );
      return jsonResponse({
        'branchId': 'branch-id',
        'activeOrders': open.length,
        'readyOrders': open.where((o) => o['status'] == 'Ready').length,
        'readyOrdersKnown': true,
      });
    }
    if (path.endsWith('/payments/staff/capabilities')) {
      return jsonResponse({
        'cashCollectionVersion': 1,
        'cashIdempotency': true,
        'cashBlocksPendingOnline': true,
      });
    }
    if (path.endsWith('/api/v1/orders/')) {
      orderListQueries.add({...request.url.queryParameters});
      if (takeawayListFails) return http.Response('{}', 503);
      if (ordersListFails) return http.Response('{}', 503);
      final type = request.url.queryParameters['type'];
      final tableId = request.url.queryParameters['tableId'];
      final limit = int.parse(request.url.queryParameters['limit'] ?? '30');
      final offset = int.parse(request.url.queryParameters['offset'] ?? '0');
      final rows = [
        for (final o in allOrders.values.toList().reversed)
          if ((type == null || o['type'] == type) &&
              (tableId == null || o['tableId'] == tableId))
            {...o}
              ..remove('tableSessionId')
              ..remove('note'),
      ];
      return jsonResponse(rows.skip(offset).take(limit).toList());
    }
    if (path.endsWith('/manual-discount')) {
      return jsonResponse(discountView());
    }
    final lineView = RegExp(
      r'/api/v1/orders/([^/]+)/line-cancellation$',
    ).firstMatch(path);
    if (lineView != null) {
      final order = allOrders[lineView.group(1)];
      if (order == null) return http.Response('{}', 404);
      final op = cancelOps[order['id']];
      final items = (order['items'] as List).cast<Map<String, dynamic>>();
      final units = items.fold<int>(0, (s, i) => s + (i['quantity'] as int));
      final can =
          {'Pending', 'Confirmed'}.contains(order['status']) &&
          (op == null || op['active'] != true) &&
          units >= 2;
      return jsonResponse({
        'orderId': order['id'],
        'branchId': 'branch-id',
        'sessionId': 's1',
        'orderCode': order['orderCode'],
        'fingerprint': 'b' * 64,
        'canRequest': can,
        'reasonCode': can ? null : 'cancel.order_in_progress',
        'items': [
          for (final i in items)
            {
              'itemId': i['itemId'] ?? 'item-${order['id']}',
              'productName': i['productName'],
              'quantity': i['quantity'],
              'originalQuantity': i['originalQuantity'],
              'unitPrice': i['unitPrice'] ?? 45000,
            },
        ],
        'operation': op?['scope'] == 'LINES' ? op : null,
      });
    }
    final cancelView = RegExp(
      r'/api/v1/orders/([^/]+)/cancellation$',
    ).firstMatch(path);
    if (cancelView != null) {
      final order = allOrders[cancelView.group(1)];
      if (order == null) return http.Response('{}', 404);
      final op = cancelOps[order['id']];
      final can =
          {'Pending', 'Confirmed'}.contains(order['status']) &&
          (op == null || op['active'] != true) &&
          op?['state'] != 'COMPLETED';
      return jsonResponse({
        'orderId': order['id'],
        'branchId': 'branch-id',
        'sessionId': 's1',
        'orderCode': order['orderCode'],
        'fingerprint': 'a' * 64,
        'canRequest': can,
        'reasonCode': can ? null : 'cancel.order_in_progress',
        'operation': op,
      });
    }
    final orderRead = RegExp(r'/api/v1/orders/([^/]+)$').firstMatch(path);
    if (orderRead != null && orderRead.group(1) != 'staff') {
      final order = allOrders[orderRead.group(1)];
      if (order == null) return http.Response('{}', 404);
      return jsonResponse(order);
    }
    final settlementRead = RegExp(
      r'/payments/orders/([^/]+)/settlement$',
    ).firstMatch(path);
    if (settlementRead != null) {
      if (settlementMissing) return http.Response('{}', 404);
      final order = allOrders[settlementRead.group(1)]!;
      final paid =
          order['paymentStatus'] == 'Paid' &&
          !(tableOrdersHaveNoOwnPayment && order['tableSessionId'] != null);
      return jsonResponse({
        'orderId': order['id'],
        'branchId': 'branch-id',
        'state': paid ? 'Settled' : 'AwaitingPayment',
        'hasPendingPayments': false,
        'hasUnresolvedRefunds': false,
        'netReceived': paid ? order['finalAmount'] : 0,
      });
    }
    if (path.endsWith('/payments/transactions/')) {
      if (paymentsListFails) return http.Response('{}', 503);
      return jsonResponse(
        takeawayPayments[request.url.queryParameters['orderId']] ?? <Object>[],
      );
    }
    if (path.endsWith('/orders/staff/capabilities')) {
      return jsonResponse({
        'durableTableTransfer': durableTransfer,
        'counterIdempotency': true,
        'counterTableSessions': true,
        'tableOrderFilter': true,
        'expectedTableSession': true,
      });
    }
    if (path.endsWith('/menu')) {
      if (menuFails) return http.Response('{}', 503);
      return jsonResponse({
        'branchId': 'branch-id',
        'categories': [
          {
            'id': 'cat-coffee',
            'name': 'Cà phê',
            'products': [
              {
                'id': 'prod-1',
                'name': 'Phin Sữa Đá',
                'description': '',
                'price': 45000,
                'isAvailable': true,
                'tags': <Object>[],
                'optionGroups': <Object>[],
              },
            ],
          },
          {
            'id': 'cat-tea',
            'name': 'Trà',
            'products': [
              {
                'id': 'prod-2',
                'name': 'Trà đào',
                'description': '',
                'price': 49000,
                'isAvailable': true,
                'tags': <Object>[],
                'optionGroups': <Object>[],
              },
            ],
          },
        ],
      });
    }
    if (path.endsWith('/staff/display-names')) return jsonResponse(<Object>[]);
    throw StateError('Unexpected GET $path');
  }
}

Future<(CashierApi, DesktopSession)> pumpCashier(
  WidgetTester tester, {
  CashierApi? api,
  Size size = const Size(1366, 768),
  double textScale = 1.0,
  bool payments = false,
  RecoveryJournal? journal,
  RealtimeSetup? realtime,
  DesktopReceiptPrinter? receiptPrinter,
  ReceiptFileSaver? receiptFiles,
}) async {
  setWindow(tester, size, textScale: textScale);
  final fake = api ?? CashierApi();
  // A run without its own journal gets an empty in-memory one; a test that restarts passes the journal of its disk.
  final recovery = journal ?? RecoveryJournal(MemoryJournalStore());
  await recovery.load();
  final auth = MainDesktopAuth(
    repository(MockClient(fake.handle)),
    tenantCode: 't',
  );
  final session = DesktopSession(auth);
  addTearDown(session.dispose);
  await session.loadBranches();
  expect(
    await session.signIn(account: 'a', password: 'b', branchId: 'branch-id'),
    isTrue,
  );
  await tester.pumpWidget(
    DesktopApp(
      session: session,
      journal: recovery,
      realtime: realtime,
      receiptPrinter: receiptPrinter ?? const UnavailableReceiptPrinter(),
      // The money features are off in a default build; these tests turn them on for the workbench they open.
      workbenchFor: (user) => DesktopWorkbench.main(
        user,
        auth.operations,
        journal: recovery,
        realtime: realtime,
        receiptPrinter: receiptPrinter ?? const UnavailableReceiptPrinter(),
        receiptFiles: receiptFiles ?? MemoryReceiptSaver(),
        onExpired: session.expire,
        paymentsEnabled: payments,
      ),
    ),
  );
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
  return (fake, session);
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

Future<(CashierApi, DesktopSession)> pumpCashierAt(
  WidgetTester tester,
  Size size,
  double textScale,
) => pumpCashier(tester, size: size, textScale: textScale);

/// Opens a tab of the table detail ("overview", "orders" or "history") when the detail is on screen.
Future<void> showDetailTab(WidgetTester tester, String tab) async {
  final chip = find.byKey(Key('cashier-detail-tab-$tab'));
  if (chip.evaluate().isEmpty) return;
  await tester.ensureVisible(chip);
  await tester.pump();
  await tester.tap(chip);
  await tester.pumpAndSettle();
}

/// The ways to collect are items of the "Thanh toán" menu.
const payMenuItems = {
  'cashier-collect-cash',
  'cashier-collect-transfer',
  'cashier-create-qr',
};

/// Opens the "Thanh toán" menu unless it is open already, so its items can be found and tapped.
Future<void> openPayMenu(WidgetTester tester) async {
  if (find.byKey(const Key('cashier-collect-cash')).evaluate().isNotEmpty) {
    return;
  }
  final menu = find.byKey(const Key('cashier-pay-menu'));
  await tester.ensureVisible(menu);
  await tester.pump();
  await tester.tap(menu);
  await tester.pumpAndSettle();
}

/// Taps a table of the map, scrolling the map first when the table is below the visible part (a short window).
Future<void> tapTable(WidgetTester tester, Key key) async {
  final table = find.byKey(key);
  await tester.ensureVisible(table);
  await tester.pump();
  await tester.tap(table);
}

/// Keeps the saved receipts in memory (name → bytes) so a test never writes to the disk of the machine.
class MemoryReceiptSaver implements ReceiptFileSaver {
  final saved = <String, Uint8List>{};
  bool fail = false;

  @override
  Future<String> savePdf(String fileName, Uint8List bytes) async {
    if (fail) throw const FileSystemException('disk full');
    saved[fileName] = bytes;
    return 'C:/Memory/$fileName.pdf';
  }
}
