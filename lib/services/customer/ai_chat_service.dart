import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../config/main_backend_config.dart';
import '../../models/customer/ai_models.dart';
import '../main_backend_client.dart';

/// Customer Smart Barista (UC-52): `POST /api/v1/ai/chat` on the Gateway (same contract as web).
class AiChatService {
  AiChatService({
    http.Client? client,
    Uri? baseUrl,
    this.accessToken,
    this.tenantCode,
  })  : _client = client ?? http.Client(),
        _baseUrl = baseUrl ?? MainBackendConfig.endpoint;

  final http.Client _client;
  final Uri _baseUrl;

  /// Optional member JWT; anonymous chat is allowed. Bad tokens must not be sent (AI returns 401).
  final Future<String?> Function()? accessToken;
  final String? Function()? tenantCode;

  static const greeting =
      'Xin chào! Mình gợi ý món theo menu chi nhánh bạn đang xem. Bạn muốn uống gì?';

  static const quickPrompts = [
    'Món ít ngọt?',
    'Cà phê không đắng?',
    'Đồ uống mát?',
    'Có gì ăn kèm?',
  ];

  Future<AiReply> chat({
    required String message,
    required List<AiMenuItem> menuItems,
    String? branchId,
    String? branchName,
    List<String> history = const [],
    String? tenantOverride,
  }) async {
    final tenant =
        (tenantOverride ?? tenantCode?.call() ?? MainBackendConfig.tenantCode)
            .trim()
            .toLowerCase();
    final body = <String, dynamic>{
      'message': message,
      'history': history,
      if (tenant.isNotEmpty) 'tenantCode': tenant,
      if (branchId != null && branchId.isNotEmpty) 'branchId': branchId,
      if (branchName != null && branchName.isNotEmpty) 'branchName': branchName,
      'menuItems': menuItems.map((m) => m.toJson()).toList(),
    };

    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };
    final token = await accessToken?.call();
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    if (tenant.isNotEmpty) headers['X-Tenant'] = tenant;

    final uri = _baseUrl.resolve('/api/v1/ai/chat');
    late http.Response response;
    try {
      response = await _client
          .post(uri, headers: headers, body: jsonEncode(body))
          .timeout(const Duration(seconds: 60));
    } on TimeoutException {
      throw const MainBackendException('Kết nối quá hạn. Vui lòng thử lại.');
    } on http.ClientException {
      throw const MainBackendException('Không kết nối được dịch vụ AI');
    }

    if (response.statusCode == 429) {
      throw const MainBackendException(
        'Bạn hỏi quá nhanh. Vui lòng thử lại sau ít phút.',
        statusCode: 429,
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw MainBackendException(
        'Trợ lý AI tạm thời không khả dụng',
        statusCode: response.statusCode,
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map) {
      throw const MainBackendException('Phản hồi AI không hợp lệ.');
    }
    return AiReply.fromJson(Map<String, dynamic>.from(decoded));
  }
}
