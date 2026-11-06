import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/authentication_models.dart';

class MainBackendException extends AuthenticationException {
  const MainBackendException(super.message, {this.statusCode});

  final int? statusCode;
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
        'Không kết nối được Backend. Kiểm tra máy chủ và kết nối thiết bị.',
      );
    } on FormatException {
      throw const MainBackendException('Phản hồi Backend không hợp lệ.');
    } on TypeError {
      throw const MainBackendException('Dữ liệu Backend không đúng định dạng.');
    }
  }

  String _message(int status, String? code) => switch (code) {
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
    'payment.reconciliation_required' =>
      'Có thông tin đã nhận tiền cần đối soát. Không thu thêm tiền từ khách.',
    'payment.order_closed' =>
      'Đơn đã đóng nhưng số liệu chưa khớp. Vui lòng liên hệ quản lý để đối soát.',
    'account.locked' => 'Tài khoản đã bị khóa. Vui lòng liên hệ quản lý.',
    'account.temporarily_locked' => 'Tài khoản tạm khóa. Vui lòng thử lại sau.',
    'auth.email_not_verified' => 'Tài khoản chưa xác minh email.',
    'tenant.pending_approval' => 'Thương hiệu đang chờ phê duyệt.',
    'tenant.suspended' ||
    'branch.suspended' => 'Thương hiệu hoặc chi nhánh đang tạm ngưng.',
    'payment.already_paid' =>
      'Đơn đã được ghi nhận thanh toán. Không thu thêm tiền, vui lòng tải lại.',
    'payment.online_pending' =>
      'Còn giao dịch online chờ xử lý. Vui lòng đối soát trước khi nhận tiền mặt.',
    'payment.request_key_conflict' =>
      'Xác nhận trước có thông tin khác. Không thu lại tiền, vui lòng đối soát.',
    'payment.amount_mismatch' =>
      'Số tiền đơn đã thay đổi. Vui lòng tải lại trước khi thu tiền.',
    'payment.order_cancelled' => 'Đơn đã hủy hoặc không còn được thanh toán.',
    _ => switch (status) {
      401 => 'Sai tài khoản, mật khẩu hoặc phiên đăng nhập đã hết hạn.',
      403 => 'Tài khoản chưa được phép thực hiện thao tác này.',
      429 => 'Quá nhiều yêu cầu. Vui lòng thử lại sau.',
      >= 500 => 'Backend đang gặp sự cố. Vui lòng thử lại sau.',
      _ => 'Yêu cầu chưa hợp lệ. Vui lòng kiểm tra lại.',
    },
  };
}
