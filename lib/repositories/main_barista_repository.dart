import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/authentication_models.dart';
import '../models/barista_ticket.dart';
import '../models/main_operations.dart';
import '../services/main_backend_client.dart';
import 'main_operations_repository.dart';
import 'main_order_actor_repository.dart';

class MainBaristaRepository extends ChangeNotifier {
  /// [pageSize] is how many tickets one read asks for (the Backend allows 1 to 100); the phone app keeps 30.
  MainBaristaRepository(this.operations, this.branchId, {this.pageSize = 30});
  final MainOperationsRepository operations;
  final String branchId;
  final int pageSize;
  List<BaristaTicket> tickets = [];
  JsonObject summary = {};
  List<JsonObject> tableCounts = [];
  bool loading = false, hasMore = false;
  String? error, metricsError;
  String status = 'All';
  bool history = false;
  String? table;
  int _offset = 0;
  bool _disposed = false;
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load({bool append = false}) async {
    if (loading || _disposed) return;
    loading = true;
    error = null;
    _notify();
    try {
      final page = jsonObject(
        await operations.identity.request(
          'GET',
          Uri(
            path: '/api/v1/kitchen/barista/tickets',
            queryParameters: {
              'branchId': branchId,
              'status': status,
              'history': '$history',
              'offset': '${append ? _offset : 0}',
              'limit': '$pageSize',
              'tableNumber': ?table,
            },
          ).toString(),
        ),
      );
      final rows = jsonObjects(
        page['items'],
      ).map(BaristaTicket.fromJson).toList();
      if (_disposed) return;
      tickets = append ? [...tickets, ...rows] : rows;
      _offset = (page['offset'] as int) + rows.length;
      hasMore = page['hasMore'] == true;
      metricsError = null;
      try {
        final totals = jsonObject(
          await operations.identity.request(
            'GET',
            '/api/v1/kitchen/barista/summary?branchId=$branchId',
          ),
        );
        final counts = jsonObjects(
          await operations.identity.request(
            'GET',
            '/api/v1/kitchen/barista/table-summary?branchId=$branchId',
          ),
        );
        if (_disposed) return;
        summary = totals;
        tableCounts = counts;
      } on SessionExpiredException {
        rethrow;
      } catch (_) {
        summary = {};
        tableCounts = [];
        metricsError =
            'Chưa tải được thống kê; danh sách phiếu vẫn sử dụng được.';
      }
    } on SessionExpiredException {
      rethrow;
    } catch (e) {
      error = e is MainBackendException && {404, 503}.contains(e.statusCode)
          ? 'Hệ thống chưa bật luồng tiếp nhận/in Barista. Không tự chuyển sang dữ liệu demo.'
          : 'Không tải được dữ liệu Barista. Kiểm tra kết nối và thử lại.';
    } finally {
      loading = false;
      _notify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class BaristaTicketRepository extends ChangeNotifier {
  BaristaTicketRepository(this.operations, this.ticketId);
  final MainOperationsRepository operations;
  final String ticketId;
  JsonObject? detail;
  String? completedName;
  String? error;
  bool loading = false, sending = false, _disposed = false;
  ({String path, String key, String actorId, JsonObject body})? _pending;
  bool get uncertain => _pending != null;
  BaristaTicket? get ticket =>
      detail == null ? null : BaristaTicket.fromJson(detail!);
  List<JsonObject> get jobs =>
      detail == null ? [] : jsonObjects(detail!['printJobs']);
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> refresh() async {
    if (loading || sending || _disposed) return;
    loading = true;
    error = null;
    _notify();
    try {
      final row = jsonObject(
        await operations.identity.request(
          'GET',
          '/api/v1/kitchen/barista/tickets/$ticketId',
        ),
      );
      if (jsonObject(row['ticket'])['id'] != ticketId) {
        throw const FormatException('Sai phiếu');
      }
      if (!_disposed) {
        detail = row;
        final acceptance = row['acceptance'];
        final actorId = acceptance is Map
            ? acceptance['completedBy'] as String?
            : null;
        completedName = actorId == null
            ? null
            : (await MainOrderActorRepository(
                operations.identity,
              ).names([actorId]))[actorId];
      }
    } on SessionExpiredException {
      rethrow;
    } catch (_) {
      error = 'Chưa xác minh được dữ liệu mới. Tải lại trước khi thao tác.';
    } finally {
      loading = false;
      _notify();
    }
  }

  Future<void> command(String action, JsonObject body) async {
    if (sending || loading || uncertain || error != null) return;
    if (operations.identity.user?.canPrepare != true ||
        operations.identity.user?.mustChangePassword != false) {
      throw const AuthenticationException(
        'Tài khoản chưa đủ quyền hoặc cần đổi mật khẩu trước.',
      );
    }
    final key = List.generate(
      24,
      (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    _pending = (
      path: '/api/v1/kitchen/barista/tickets/$ticketId/$action',
      key: key,
      actorId: operations.identity.user!.id,
      body: Map.unmodifiable(body),
    );
    await retry();
  }

  Future<void> retry() async {
    final pending = _pending;
    if (pending == null || sending || loading) return;
    final actor = operations.identity.user;
    if (actor?.id != pending.actorId ||
        actor?.canPrepare != true ||
        actor?.mustChangePassword != false) {
      throw const AuthenticationException(
        'Cần đăng nhập đúng nhân viên đã gửi yêu cầu để kiểm tra lại.',
      );
    }
    sending = true;
    error = null;
    _notify();
    try {
      await operations.identity.request(
        'POST',
        pending.path,
        body: pending.body,
        headers: {'Idempotency-Key': pending.key},
      );
      _pending = null;
    } on MainBackendException catch (e) {
      if ({400, 401, 403, 404, 409, 422}.contains(e.statusCode)) {
        _pending = null;
      }
      error = e.statusCode == 409
          ? 'Phiếu đã thay đổi hoặc người khác đã tiếp nhận. Tải lại để kiểm tra.'
          : 'Chưa xác minh được kết quả. Kiểm tra trạng thái hoặc gửi lại đúng yêu cầu cũ.';
    } on SessionExpiredException {
      rethrow;
    } catch (_) {
      error =
          'Mất kết nối. Không tạo yêu cầu in mới khi chưa xác minh yêu cầu cũ.';
    } finally {
      sending = false;
      _notify();
    }
    if (_pending == null) await refresh();
  }

  Future<JsonObject> preview(String jobId) async => jsonObject(
    await operations.identity.request(
      'GET',
      '/api/v1/kitchen/barista/print-jobs/$jobId/preview',
    ),
  );
  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
