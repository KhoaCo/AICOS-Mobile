import '../../models/customer/customer_models.dart';
import '../../models/customer/pickup_models.dart';
import '../../models/main_operations.dart' show jsonObject, jsonObjects;
import 'main_customer_repository.dart';
import 'main_pickup_repository.dart' show MainPickupMappers;

/// A way the branch takes online payments (`GET /payments/merchant-settings/available`).
class TablePayMethod {
  const TablePayMethod({required this.code, required this.name});
  final String code, name;
}

/// One online payment for one unpaid order of the table.
class TableCharge {
  const TableCharge({required this.orderCode, required this.attempt});
  final String orderCode;
  final PickupPaymentAttempt attempt;
}

/// The bill of the table, the website's way: call staff to pay (`POST /orders/qr/session/bill-request`, cash or transfer), or pay the whole
/// bill online with the table's own short-lived token: one payment per unpaid order (`POST /payments/transactions`).
class MainTableBillRepository {
  MainTableBillRepository(this._customers);
  final MainCustomerRepository _customers;

  static const _qr = '/api/v1/orders/qr';
  static const _payments = '/api/v1/payments';
  static const _malformed = 'Dữ liệu thanh toán không hợp lệ.';

  static const _messages = {
    'payment.method_unavailable':
        'Chi nhánh chưa bật hình thức thanh toán này.',
    'payment.already_paid': 'Đơn này đã được thanh toán.',
    'payment.payos_failed':
        'Cổng payOS chưa tạo được mã QR. Hãy thử lại sau ít phút hoặc gọi nhân viên thanh toán.',
    'payment.online_pending':
        'Đang có một giao dịch chưa xử lý xong. Hãy bấm Kiểm tra thanh toán.',
    'payment.amount_mismatch':
        'Số tiền của bàn vừa thay đổi. Hãy mở lại để thanh toán đúng số tiền.',
    'billing.collecting':
        'Thu ngân đang tính tiền cả bàn. Vui lòng thanh toán với nhân viên.',
    'billing.session_required':
        'Bàn này thanh toán chung tại quầy. Hãy gọi nhân viên để thanh toán.',
  };

  Future<T> _call<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on CustomerApiException catch (e) {
      final message = _messages[e.code];
      throw message == null
          ? e
          : CustomerApiException(
              message,
              code: e.code,
              outcomeUnknown: e.outcomeUnknown,
            );
    } on FormatException {
      throw const CustomerApiException(_malformed);
    } on TypeError {
      throw const CustomerApiException(_malformed);
    }
  }

  static List<Map<String, dynamic>> _items(Object? json) =>
      json is List ? jsonObjects(json) : jsonObjects(jsonObject(json)['items']);

  /// Asks staff to come and collect the bill: [transfer] false = cash, true = bank transfer at the table.
  Future<void> requestBill(String sessionId, {required bool transfer}) =>
      _call(() async {
        await _customers.tableJson(
          'POST',
          '$_qr/session/bill-request',
          sessionId,
          body: {'method': transfer ? 'Transfer' : 'Cash'},
        );
      });

  /// The table's token to pay its own orders, asked for each time so an expired one is never used.
  Future<({String token, String branchId})> _access(String sessionId) async {
    final a = jsonObject(
      await _customers.tableJson(
        'POST',
        '$_qr/session/payment-access',
        sessionId,
        body: const {},
      ),
    );
    return (
      token: a['accessToken'] as String,
      branchId: a['branchId'] as String,
    );
  }

  Future<List<TablePayMethod>> methods(String sessionId) => _call(() async {
    final access = await _access(sessionId);
    final json = await _customers.tablePaymentJson(
      'GET',
      '$_payments/merchant-settings/available?branchId=${Uri.encodeQueryComponent(access.branchId)}',
      access.token,
    );
    return [
      // The platform's demo provider only draws a test code that no bank can pay: a real table never offers it.
      for (final m in _items(json))
        if (((m['providerCode'] as String?)?.isNotEmpty ?? false) &&
            m['providerCode'] != 'Mock' &&
            m['mode'] != 'Mock')
          TablePayMethod(
            code: m['providerCode'] as String,
            name: (m['displayName'] as String?)?.trim().isNotEmpty ?? false
                ? (m['displayName'] as String).trim()
                : m['providerCode'] as String,
          ),
    ];
  });

  /// Starts one payment with [provider] for every unpaid order of the table, like the website. Orders already paid, cancelled or
  /// impossible to make are left out; an empty list means there is nothing left to pay.
  Future<List<TableCharge>> payAll(String sessionId, String provider) =>
      _call(() async {
        final access = await _access(sessionId);
        final bill = jsonObject(
          await _customers.tableJson('GET', '$_qr/session/bill', sessionId),
        );
        final unpaid = [
          for (final o in jsonObjects(bill['orders']))
            if (o['paymentStatus'] == 'Unpaid' &&
                !const [
                  'Cancelled',
                  'NoShow',
                  'Unfulfillable',
                ].contains(o['status']))
              o,
        ];
        final charges = <TableCharge>[];
        for (final o in unpaid) {
          final tx = jsonObject(
            await _customers.tablePaymentJson(
              'POST',
              '$_payments/transactions',
              access.token,
              mayHaveApplied: true,
              body: {
                'orderId': o['orderId'],
                'branchId': access.branchId,
                'amount': o['finalAmount'],
                'providerCode': provider,
              },
            ),
          );
          charges.add(
            TableCharge(
              orderCode: (o['orderCode'] as String?) ?? '',
              attempt: MainPickupMappers.attempt(tx, provider),
            ),
          );
        }
        return charges;
      });

  /// Asks the provider again how [charge] stands (when the webhook is late).
  Future<TableCharge> check(
    String sessionId,
    TableCharge charge,
    String provider,
  ) => _call(() async {
    final id = charge.attempt.paymentId;
    if (id == null) return charge;
    final access = await _access(sessionId);
    final tx = jsonObject(
      await _customers.tablePaymentJson(
        'POST',
        '$_payments/transactions/${Uri.encodeComponent(id)}/query',
        access.token,
        body: const {},
      ),
    );
    return TableCharge(
      orderCode: charge.orderCode,
      attempt: MainPickupMappers.attempt(tx, provider),
    );
  });

  /// Cancels [charge] before it is paid (`POST /payments/transactions/{id}/cancel`).
  Future<TableCharge> cancel(
    String sessionId,
    TableCharge charge,
    String provider,
  ) => _call(() async {
    final id = charge.attempt.paymentId;
    if (id == null) return charge;
    final access = await _access(sessionId);
    final tx = jsonObject(
      await _customers.tablePaymentJson(
        'POST',
        '$_payments/transactions/${Uri.encodeComponent(id)}/cancel',
        access.token,
        body: const {},
      ),
    );
    return TableCharge(
      orderCode: charge.orderCode,
      attempt: MainPickupMappers.attempt(tx, provider),
    );
  });
}
