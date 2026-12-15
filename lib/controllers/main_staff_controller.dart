import 'package:flutter/foundation.dart';

import '../models/authentication_models.dart';
import '../models/main_identity.dart';
import '../models/main_operations.dart';
import '../models/main_takeaway_summary.dart';
import '../repositories/main_operations_repository.dart';

class MainStaffController extends ChangeNotifier {
  MainStaffController(this.repository);
  final MainOperationsRepository repository;
  MainIdentity? user;
  List<JsonObject> branches = [];
  String? branchId;
  List<MainTableArea> areas = [];
  List<MainTableSession> sessions = [];
  MainTakeawaySummary? takeawaySummary;
  List<MainOrder> takeawayOrders = [];
  String? takeawayError;
  bool takeawayHasMore = false, takeawayLoading = false;
  int _takeawayOffset = 0;
  List<MainOrder> orders = [];
  List<MainKitchenTicket> kitchen = [];
  List<JsonObject> notifications = [];
  String? orderType;
  String? error;
  String? ordersError, kitchenError;
  bool busy = false, expired = false, canLoadMore = false;
  int _version = 0;

  String get branchName =>
      branches
          .where((b) => b['id'] == branchId)
          .map((b) => b['name'] as String)
          .firstOrNull ??
      'Chọn chi nhánh';

  Future<void> initialize(int tab) async {
    final version = ++_version;
    busy = true;
    error = null;
    expired = false;
    notifyListeners();
    try {
      final me = await repository.identity.currentUser();
      final choices = me.branchId == null
          ? await repository.branches()
          : [await repository.branch(me.branchId!)];
      if (version != _version) return;
      if (user?.id != me.id) {
        _clearData();
        branchId = null;
      }
      user = me;
      branches = choices;
      branchId =
          me.branchId ??
          (choices.any((b) => b['id'] == branchId) ? branchId : null) ??
          (choices.any((b) => b['id'] == repository.identity.selectedBranchId)
              ? repository.identity.selectedBranchId
              : choices.firstOrNull?['id'] as String?);
    } catch (failure) {
      if (version == _version) _failure(failure);
    } finally {
      if (version == _version) {
        busy = false;
        notifyListeners();
      }
    }
    if (version == _version && error == null && !expired) await load(tab);
  }

  Future<void> selectBranch(String id, int tab) async {
    if (user?.hasRole('BrandAdmin') != true ||
        !branches.any((b) => b['id'] == id)) {
      return;
    }
    ++_version;
    branchId = id;
    _clearData();
    await load(tab);
  }

  Future<void> load(int tab, {bool append = false}) async {
    final branch = branchId;
    if (branch == null) return;
    final version = ++_version;
    busy = true;
    error = null;
    takeawayLoading = false;
    notifyListeners();
    try {
      if (tab == 0 || tab == 1) {
        final takeawayRead = tab == 1
            ? _capture(repository.takeawaySummary(branch))
            : null;
        final takeawayPage = tab == 1
            ? _capture(repository.orders(branch, type: 'Takeaway'))
            : null;
        final result = await Future.wait<Object>([
          repository.floorPlan(branch),
          repository.sessions(branch),
        ]);
        if (version != _version) return;
        areas = result[0] as List<MainTableArea>;
        sessions = result[1] as List<MainTableSession>;
        if (takeawayRead != null) {
          final summary = await takeawayRead;
          if (version != _version) return;
          if (summary.failure is SessionExpiredException) {
            throw summary.failure!;
          }
          takeawaySummary = summary.value;
        }
        if (takeawayPage != null) {
          final result = await takeawayPage;
          if (version != _version) return;
          if (result.failure is SessionExpiredException) throw result.failure!;
          takeawayError = result.failure == null
              ? null
              : 'Chưa tải được đơn mang về.';
          if (result.value case final page?) {
            takeawayOrders = page;
            _takeawayOffset = page.length;
            takeawayHasMore = page.length == 30;
          }
        }
      } else if (tab == 2) {
        final offset = append ? orders.length : 0;
        final orderRead = _capture(
          repository.orders(branch, offset: offset, type: orderType),
        );
        final kitchenRead = _capture(repository.kitchen(branch));
        final pageResult = await orderRead;
        final ticketResult = await kitchenRead;
        if (version != _version) return;
        for (final failure in [pageResult.failure, ticketResult.failure]) {
          if (failure is SessionExpiredException) {
            _failure(failure);
            return;
          }
        }
        ordersError = pageResult.failure == null
            ? null
            : 'Chưa tải được danh sách đơn. Vui lòng thử lại.';
        kitchenError = ticketResult.failure == null
            ? null
            : 'Chưa tải được Quầy Bar. Dữ liệu cũ chỉ để xem; vui lòng thử lại.';
        if (pageResult.value case final page?) {
          orders = append
              ? [
                  ...orders,
                  ...page.where((o) => !orders.any((p) => p.id == o.id)),
                ]
              : page;
          canLoadMore = page.length == 30;
        }
        if (ticketResult.value case final tickets?) kitchen = tickets;
      } else if (tab == 3) {
        final result = await repository.notifications();
        if (version != _version) return;
        notifications = jsonObjects(result['items']);
      }
    } catch (failure) {
      if (version == _version) _failure(failure);
    } finally {
      if (version == _version) {
        busy = false;
        notifyListeners();
      }
    }
  }

  Future<void> filterOrders(String? type) async {
    orderType = type;
    orders = [];
    canLoadMore = false;
    await load(2);
  }

  Future<void> loadMoreTakeaway() async {
    final branch = branchId;
    if (branch == null || busy || takeawayLoading || !takeawayHasMore) return;
    final version = _version;
    takeawayLoading = true;
    notifyListeners();
    final result = await _capture(
      repository.orders(branch, type: 'Takeaway', offset: _takeawayOffset),
    );
    if (version != _version) return;
    takeawayLoading = false;
    if (result.failure is SessionExpiredException) {
      _failure(result.failure!);
    } else {
      takeawayError = result.failure == null
          ? null
          : 'Chưa tải được đơn mang về.';
      if (result.value case final page?) {
        _takeawayOffset += page.length;
        takeawayHasMore = page.length == 30;
        final byId = {for (final order in takeawayOrders) order.id: order};
        for (final order in page) {
          byId[order.id] = order;
        }
        takeawayOrders = byId.values.toList();
      }
    }
    notifyListeners();
  }

  Future<({T? value, Object? failure})> _capture<T>(Future<T> request) async {
    try {
      return (value: await request, failure: null);
    } catch (failure) {
      return (value: null, failure: failure);
    }
  }

  void _failure(Object failure) {
    if (failure is SessionExpiredException) {
      expired = true;
      _clearData();
    }
    error = failure is AuthenticationException
        ? failure.message
        : 'Không tải được dữ liệu hệ thống. Vui lòng thử lại.';
  }

  void _clearData() {
    areas = [];
    sessions = [];
    takeawaySummary = null;
    takeawayOrders = [];
    takeawayError = null;
    takeawayHasMore = false;
    takeawayLoading = false;
    _takeawayOffset = 0;
    orders = [];
    kitchen = [];
    notifications = [];
    orderType = null;
    canLoadMore = false;
    ordersError = null;
    kitchenError = null;
  }

  void clear() {
    ++_version;
    _clearData();
    user = null;
    branchId = null;
    branches = [];
    busy = false;
    expired = false;
    error = null;
    notifyListeners();
  }

  @override
  void dispose() {
    ++_version;
    super.dispose();
  }
}
