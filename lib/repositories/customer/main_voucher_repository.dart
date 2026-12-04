import '../../models/customer/customer_models.dart';
import '../../models/customer/voucher_models.dart';
import '../../models/main_operations.dart' show jsonObject, jsonObjects;
import '../../utils/display_formatters.dart';
import 'main_customer_repository.dart';

/// The member's vouchers, the voucher hunt and the voucher preview, through the same endpoints as the customer website. Every call uses the
/// member's own token ([MainCustomerRepository.memberJson]); a guest has no vouchers.
class MainVoucherRepository {
  MainVoucherRepository(this._customers);
  final MainCustomerRepository _customers;

  static const _base = '/api/v1/customers';
  static const _malformed = 'Dữ liệu ưu đãi không hợp lệ.';

  /// Same messages as the website (src/lib/promotionCode.ts).
  static const _messages = {
    'voucher.invalid': 'Mã giảm giá không tồn tại hoặc không dùng được.',
    'voucher.not_found': 'Mã giảm giá không tồn tại.',
    'voucher.expired': 'Mã giảm giá đã hết hạn.',
    'voucher.redeemed': 'Mã giảm giá đã được sử dụng.',
    'voucher.already_redeemed': 'Mã giảm giá đã được sử dụng.',
    'voucher.revoked': 'Mã giảm giá đã bị thu hồi.',
    'voucher.invalid_status': 'Mã giảm giá không còn dùng được.',
    'voucher.min_order_not_met':
        'Đơn chưa đạt giá trị tối thiểu để dùng mã này.',
    'voucher.wrong_branch': 'Mã này không dùng được ở chi nhánh này.',
    'voucher.sign_in_required': 'Đăng nhập để dùng mã giảm giá tại bàn.',
    'voucher.not_yours':
        'Mã này thuộc tài khoản khác. Hãy đăng nhập đúng tài khoản đã nhận voucher.',
  };

  /// A Vietnamese message for a refused voucher (preview, claim or an order that carried a code), the server's message otherwise.
  /// [codeSent]: a plain `not_found` only means "no such voucher" when a code went with the request.
  static CustomerApiException translate(
    CustomerApiException e, {
    bool codeSent = true,
  }) {
    final code = e.code ?? '';
    String? message;
    if (code.startsWith('voucher.')) {
      message = _messages[code] ?? 'Mã giảm giá không dùng được cho đơn này.';
    } else if (codeSent && code == 'not_found') {
      message = 'Mã giảm giá không tồn tại.';
    }
    return message == null
        ? e
        : CustomerApiException(
            message,
            code: e.code,
            outcomeUnknown: e.outcomeUnknown,
          );
  }

  Future<T> _call<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on CustomerApiException catch (e) {
      throw translate(e);
    } on FormatException {
      throw const CustomerApiException(_malformed);
    } on TypeError {
      throw const CustomerApiException(_malformed);
    }
  }

  static String _label(Map<String, dynamic> v) {
    final value = _int(v['value']);
    final percent = const ['Percent', 'Percentage'].contains(v['discountType']);
    if (percent) return 'Giảm $value%';
    return 'Giảm ${formatVnd(value)}';
  }

  static int _int(Object? value) => value is num ? value.round() : 0;

  static DateTime? _date(Object? value) =>
      value is String ? DateTime.tryParse(value)?.toLocal() : null;

  static List<Map<String, dynamic>> _items(Object? json) =>
      json is List ? jsonObjects(json) : jsonObjects(jsonObject(json)['items']);

  /// Vouchers the member owns and can still use. Expired or used ones are left out (the web shows "Voucher dùng được" the same way).
  Future<List<MemberVoucher>> mine() => _call(() async {
    final json = await _customers.memberJson(
      'GET',
      '$_base/me/vouchers?status=Active&pageSize=50',
    );
    final now = DateTime.now();
    return [
      for (final v in _items(json))
        if (v['id'] is String && v['code'] is String)
          MemberVoucher(
            id: v['id'] as String,
            code: (v['code'] as String).trim(),
            label: _label(v),
            minOrder: _int(v['minOrderAmount']),
            expiresAt: _date(v['expiresAtUtc']),
            usable:
                (v['status'] ?? 'Active') == 'Active' &&
                v['isExpired'] != true &&
                (_date(v['expiresAtUtc'])?.isAfter(now) ?? true),
          ),
    ].where((v) => v.usable).toList();
  });

  /// Vouchers to hunt at the brand in use, with the member's progress.
  Future<List<HuntVoucher>> hunts() => _call(() async {
    final json = await _customers.memberJson('GET', '$_base/vouchers/hunt');
    return [
      for (final h in _items(json))
        if (h['id'] is String)
          HuntVoucher(
            id: h['id'] as String,
            label: _label(h),
            minOrder: _int(h['minOrderAmount']),
            expiresAt: _date(h['expiresAtUtc']),
            requiredOrders: _int(h['requiredOrders']),
            perOrder: _int(h['requiredOrderAmount']),
            countFrom: _date(h['countOrdersFromUtc']),
            counted: _int(h['countedOrders']),
            claimed: h['claimed'] == true,
            claimedCode: (h['claimedCode'] as String?)?.trim().isEmpty ?? true
                ? null
                : (h['claimedCode'] as String).trim(),
            canClaim: h['canClaim'] == true,
          ),
    ];
  });

  /// Claims a hunted voucher; returns the personal code, now in [mine].
  Future<String> claim(String huntId) => _call(() async {
    final json = await _customers.memberJson(
      'POST',
      '$_base/vouchers/hunt/${Uri.encodeComponent(huntId)}/claim',
      body: const {},
    );
    return (jsonObject(json)['code'] as String).trim();
  });

  /// What [code] takes off [orderAmount] at [branchId]. Only a preview: the server checks the code again when the order is saved.
  Future<VoucherQuote> preview({
    required String code,
    required int orderAmount,
    String? branchId,
  }) => _call(() async {
    final json = jsonObject(
      await _customers.memberJson(
        'POST',
        '$_base/vouchers/validate',
        body: {'code': code, 'orderAmount': orderAmount, 'branchId': branchId},
      ),
    );
    return VoucherQuote(
      code: (json['code'] as String?) ?? code,
      discount: _int(json['discount']),
      amountToPay: json['amountToPay'] is num
          ? _int(json['amountToPay'])
          : orderAmount,
    );
  });
}
