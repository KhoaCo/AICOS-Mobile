import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/authentication_models.dart';

class MainBackendException extends AuthenticationException {
  const MainBackendException(super.message, {this.statusCode, this.errorCode});

  final int? statusCode;
  final String? errorCode;
}

/// No automatic retries: even some Backend GET handlers have side effects.
class MainBackendClient {
  MainBackendClient({required this.baseUrl, required http.Client client})
    : _client = client;

  final Uri baseUrl;
  final http.Client _client;

  Future<Map<String, dynamic>> request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    String? accessToken,
  }) async =>
      (await requestJson(method, path, body: body, accessToken: accessToken))
          as Map<String, dynamic>;

  Future<Object?> requestJson(
    String method,
    String path, {
    Map<String, dynamic>? body,
    String? accessToken,
    Map<String, String> headers = const {},
  }) async {
    try {
      final request = http.Request(method, baseUrl.resolve(path))
        ..followRedirects = false
        ..headers['Accept'] = 'application/json';
      request.headers.addAll(headers);
      if (body != null) {
        request.headers['Content-Type'] = 'application/json';
        request.body = jsonEncode(body);
      }
      if (accessToken != null) {
        request.headers['Authorization'] = 'Bearer $accessToken';
      }
      final response = await (() async {
        final streamed = await _client.send(request);
        return http.Response.fromStream(streamed);
      })().timeout(const Duration(seconds: 15));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        String? code;
        try {
          code =
              (jsonDecode(response.body) as Map<String, dynamic>)['errorCode']
                  as String?;
        } catch (_) {
          // Never echo raw server bodies, credentials or tokens to the UI/log.
        }
        throw MainBackendException(
          _message(response.statusCode, code),
          statusCode: response.statusCode,
          errorCode: code,
        );
      }
      if (response.statusCode == 204) return <String, dynamic>{};
      return jsonDecode(response.body);
    } on MainBackendException {
      rethrow;
    } on TimeoutException {
      throw const MainBackendException('Kết nối quá hạn. Vui lòng thử lại.');
    } on http.ClientException {
      throw const MainBackendException(
        'Không kết nối được hệ thống. Kiểm tra máy chủ và kết nối thiết bị.',
      );
    } on FormatException {
      throw const MainBackendException('Phản hồi hệ thống không hợp lệ.');
    } on TypeError {
      throw const MainBackendException(
        'Dữ liệu hệ thống không đúng định dạng.',
      );
    }
  }

  /// The answer for a refusal the app has no specific wording for; callers compare with it to add their own.
  static const genericRefusal = 'Yêu cầu chưa hợp lệ. Vui lòng kiểm tra lại.';

  String _message(int status, String? code) => switch (code) {
    'order.cancel_pending' =>
      'Đang xác minh hủy đơn với Bar. Chưa thể đổi Bill, thu tiền hoặc chuyển/đóng phiên.',
    'order.cancel_protocol_required' =>
      'Dùng mục Hủy / kiểm tra hủy đơn để Bar xác minh an toàn.',
    'order.cancel_stale' || 'order.cancel_key_conflict' =>
      'Đơn hoặc yêu cầu đã thay đổi. Tải lại trạng thái trước khi tiếp tục.',
    'order.cancel_bar_review_required' || 'order.cup_cancellation_required' =>
      'Đơn cần Bar hoặc quản lý kiểm tra; chưa được hủy trực tiếp.',
    'discount.review_required' =>
      'Bill đã đổi món. Thu ngân cần kiểm tra và lưu lại giảm giá trước khi thu tiền.',
    'discount.stale' =>
      'Nội dung Bill hoặc giảm giá đã thay đổi. Tải lại trước khi lưu.',
    'discount.locked' || 'discount.order_locked' =>
      'Bill đang thu tiền, đã thanh toán hoặc không còn hợp lệ để giảm giá.',
    'discount.promotion_exists' =>
      'Phiên đã có khuyến mãi. Không cộng dồn giảm giá thủ công.',
    'discount.zero_total' =>
      'Tổng Bill sau giảm phải lớn hơn 0đ. Chưa hỗ trợ giảm 100%.',
    'discount.actor_changed' =>
      'Quyền hoặc chi nhánh đã thay đổi. Vui lòng đăng nhập lại.',
    'discount.transfer_pending' =>
      'Chuyển bàn chưa đồng bộ xong. Kiểm tra lại sau.',
    'discount.key_conflict' || 'discount.reconciliation' =>
      'Dữ liệu giảm giá cần đối soát. Không gửi yêu cầu mới; liên hệ quản lý.',
    'transfer.legacy_session' =>
      'Không trộn đơn cũ hoặc QR PayFirst với phiên phục vụ từng ly. Hãy hoàn tất phiên hiện tại rồi mở phiên mới.',
    'transfer.protocol_required' =>
      'Luồng phục vụ từng ly đang tạm dừng. Liên hệ quản lý; không tạo lại đơn hoặc thu tiền riêng.',
    'transfer.capture_disabled' =>
      'Phiên phục vụ từng ly đang tạm dừng nhận món mới. Vui lòng liên hệ quản lý.',
    'transfer.route_stale' =>
      'Bàn nhận món đã thay đổi. Vui lòng tải lại trước khi pha hoặc giao ly.',
    'transfer.cup_reserved' || 'transfer.pending' =>
      'Ly đang chuyển bàn và chờ đồng bộ. Chưa thể nhận hoặc giao ly.',
    'transfer.bill_frozen' =>
      'Phiên đang thu tiền hoặc đã thanh toán. Không thể chuyển món.',
    'transfer.table_route_blocked' =>
      'Phiên phục vụ từng ly chưa hỗ trợ chuyển cả bàn. Vui lòng liên hệ quản lý.',
    'transfer.print_route_required' =>
      'Tem của ly đã chuyển bàn cần được kiểm tra. Chưa thể in lại theo phiếu cũ.',
    'cashier.actor_changed' =>
      'Quyền hoặc chi nhánh của tài khoản đã thay đổi. Vui lòng đăng nhập lại.',
    'cashier.open_shift_required' =>
      'Hãy mở ca thu ngân của bạn tại chi nhánh này trước khi thu tiền mặt.',
    'cashier.shift_unavailable' =>
      'Hệ thống chưa sẵn sàng kiểm tra ca thu ngân. Chưa thể thu tiền mặt.',
    'billing.session_frozen' =>
      'Phiên đang thu tiền hoặc đã thanh toán. Không thêm, sửa hoặc hủy món trong hóa đơn này.',
    'billing.stale' =>
      'Nội dung hóa đơn đã thay đổi. Vui lòng tải lại và kiểm tra số tiền trước khi xác nhận.',
    'billing.not_settled' =>
      'Hóa đơn chưa được thanh toán và đồng bộ đầy đủ. Không thu tiền lại.',
    'billing.not_collectible' =>
      'Hóa đơn đã thu tiền hoặc cần đối soát. Không thu thêm; kiểm tra tiền khách vừa đưa.',
    'billing.legacy_payment' =>
      'Có giao dịch hoặc đơn cũ cần đối soát. Liên hệ quản lý trước khi thu tiền.',
    'billing.not_served' =>
      'Cần pha chế xong và giao món ra bàn trước khi thu tiền. Vào Chi tiết đơn của bàn rồi bấm Giao món.',
    // `dependency_unavailable` has no wording here on purpose: it is a plain outage (503) for most screens. The Windows payment
    // controller words it for the transfer channel itself (`DesktopPaymentController.channelOffText`).
    'billing.empty' => 'Phiên chưa có món hợp lệ để lập hóa đơn.',
    'billing.session_required' =>
      'Cần phiên bàn đã được xác minh để gọi món và thanh toán tổng hợp.',
    'ticket.stale' =>
      'Phiếu pha chế đã thay đổi. Vui lòng tải lại trước khi thao tác.',
    'table.target_occupied' =>
      'Bàn đích đã có khách. Vui lòng chọn bàn trống khác.',
    'table.transfer_stale' =>
      'Phiên bàn đã thay đổi. Vui lòng tải lại sơ đồ bàn.',
    'table.transfer_paid' =>
      'Phiên có lượt đã thanh toán; cần xử lý điều chỉnh riêng trước khi chuyển.',
    'table.unavailable' => 'Bàn đích đang ngừng phục vụ.',
    'qr.session_changed' || 'qr.session_closed' =>
      'Phiên bàn đã thay đổi hoặc kết thúc. Vui lòng tải lại trước khi gọi món.',
    'qr.session_already_settled' =>
      'Phiên đã ghi nhận thanh toán đủ. Hãy phục vụ xong, đóng phiên rồi mở phiên mới để gọi thêm món.',
    'qr.session_verification_required' =>
      'Hệ thống chưa xác minh đủ hóa đơn, giao dịch và phục vụ để đóng phiên.',
    'qr.session_unsettled' => 'Còn lượt gọi món chưa thanh toán.',
    'qr.session_unserved' => 'Còn món chưa có xác nhận phục vụ.',
    'payment.online_pending' =>
      'Giao dịch online trước đó chưa được đối soát. Không tạo giao dịch mới hoặc thu thêm tiền.',
    'payment.reconciliation_required' =>
      'Có thông tin đã nhận tiền cần đối soát. Không thu thêm tiền từ khách.',
    'payment.order_closed' =>
      'Đơn đã đóng nhưng số liệu chưa khớp. Vui lòng liên hệ quản lý để đối soát.',
    'account.locked' => 'Tài khoản đã bị khóa. Vui lòng liên hệ quản lý.',
    'account.temporarily_locked' => 'Tài khoản tạm khóa. Vui lòng thử lại sau.',
    'auth.email_not_verified' => 'Tài khoản chưa xác minh email.',
    'tenant.pending_approval' => 'Thương hiệu đang chờ phê duyệt.',
    'tenant.awaiting_payment' =>
      'Thương hiệu đang chờ xác nhận thanh toán gói dịch vụ. Vui lòng liên hệ quản trị viên.',
    'tenant.deleted' =>
      'Thương hiệu đã ngừng hoạt động trên hệ thống. Vui lòng liên hệ quản trị viên.',
    'tenant.suspended' ||
    'branch.suspended' => 'Thương hiệu hoặc chi nhánh đang tạm ngưng.',
    'payment.already_paid' =>
      'Đơn đã được ghi nhận thanh toán. Không thu thêm tiền, vui lòng tải lại.',
    'payment.request_key_conflict' =>
      'Xác nhận trước có thông tin khác. Không thu lại tiền, vui lòng đối soát.',
    'payment.amount_mismatch' =>
      'Số tiền đơn đã thay đổi. Vui lòng tải lại trước khi thu tiền.',
    'payment.order_cancelled' => 'Đơn đã hủy hoặc không còn được thanh toán.',
    'shift.overlap' => 'Bạn đã có ca khác trùng giờ trong ngày này.',
    'shift.weekly_hours_exceeded' =>
      'Tổng giờ làm trong tuần sẽ vượt mức tối đa. Bỏ bớt ca rồi gửi lại.',
    'shift.over' => 'Ca này đã kết thúc, không đăng ký được nữa.',
    'shift.already_started' => 'Ca này đã bắt đầu, không thao tác được nữa.',
    'shift.invalid_status' =>
      'Ca không còn ở trạng thái này. Tải lại lịch rồi thử lại.',
    'shift.has_replacement' =>
      'Ca này đã có người nhận thay, không bỏ được nữa.',
    'replacement.already_replaced' => 'Ca này đã có người thay.',
    'replacement.shift_worked' =>
      'Bạn đã làm ca này rồi nên không nhờ người thay được.',
    'replacement.duplicate' =>
      'Ca này đã có yêu cầu nhờ thay đang mở. Xem ở lịch sử yêu cầu.',
    'replacement.not_open' => 'Yêu cầu nhờ thay này không còn mở.',
    'replacement.shift_over' => 'Ca này đã kết thúc.',
    'replacement.own_shift' => 'Bạn không thể nhận thay ca của chính mình.',
    'replacement.already_registered' => 'Bạn đã đăng ký nhận ca này rồi.',
    'replacement.role_mismatch' =>
      'Ca này chỉ nhân viên cùng vai trò mới nhận thay được.',
    _ => switch (status) {
      401 => 'Sai tài khoản, mật khẩu hoặc phiên đăng nhập đã hết hạn.',
      403 => 'Tài khoản chưa được phép thực hiện thao tác này.',
      429 => 'Quá nhiều yêu cầu. Vui lòng thử lại sau.',
      >= 500 => 'Hệ thống đang gặp sự cố. Vui lòng thử lại sau.',
      _ => genericRefusal,
    },
  };
}
