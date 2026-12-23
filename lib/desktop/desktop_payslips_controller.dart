import 'package:flutter/foundation.dart';

import '../models/authentication_models.dart';
import '../models/payslip.dart';
import '../repositories/main_workforce_repository.dart';
import '../services/main_backend_client.dart';

/// Bảng lương: the signed-in employee's payslips (one per payroll period the manager finalized), the detail of the one picked, the
/// confirmation that the money arrived, and the account the salary is sent to. The same data as the website's "Phiếu lương" page; the
/// figures are the Backend's, frozen when the period was finalized.
class DesktopPayslipsController extends ChangeNotifier {
  DesktopPayslipsController({required this.repository, this.onExpired});

  final MainWorkforceRepository repository;
  final VoidCallback? onExpired;

  List<Payslip> slips = const [];
  PayAccount? account;
  bool loading = false, loaded = false, busy = false;
  String? error, notice;
  bool noticeIsError = false;

  /// The account could not be read (the page still shows the payslips).
  String? accountError;
  String? selectedId;
  bool _disposed = false;
  int _generation = 0;

  /// The payslip shown in detail: the one picked, else the newest.
  Payslip? get selected =>
      slips.where((s) => s.periodId == selectedId).firstOrNull ??
      slips.firstOrNull;

  /// The newest period.
  Payslip? get latest => slips.firstOrNull;

  /// What is owed or not yet confirmed: every period with money in it that the employee has not said arrived.
  List<Payslip> get notReceived => [
    for (final s in slips)
      if (s.receivedAt == null && s.netPay > 0) s,
  ];
  int get notReceivedTotal => notReceived.fold(0, (sum, s) => sum + s.netPay);

  /// The periods whose money was sent and waits for the employee's confirmation (the number on the menu).
  int get toConfirm => slips.where((s) => s.waitingForMe).length;

  void select(String periodId) {
    if (selectedId == periodId) return;
    selectedId = periodId;
    _notify();
  }

  void clearNotice() {
    notice = null;
    _notify();
  }

  Future<void> load({bool quiet = false}) async {
    if (_disposed) return;
    final generation = ++_generation;
    if (!quiet) {
      loading = true;
      error = null;
      _notify();
    }
    try {
      final read = await repository.payslips();
      PayAccount? mine;
      String? problem;
      try {
        mine = await repository.payAccount();
      } catch (e) {
        if (e is SessionExpiredException) rethrow;
        problem = _failure(e);
      }
      if (_disposed || generation != _generation) return;
      slips = read;
      account = mine ?? account;
      accountError = mine == null ? problem : null;
      loaded = true;
      error = null;
    } catch (e) {
      if (e is SessionExpiredException) onExpired?.call();
      if (!quiet && !_disposed && generation == _generation) {
        error = _failure(e);
      }
    } finally {
      if (!_disposed && generation == _generation) {
        loading = false;
        _notify();
      }
    }
  }

  /// Says the money of [slip] arrived. True when the Backend took it.
  Future<bool> confirmReceived(Payslip slip) async {
    if (busy || !slip.waitingForMe) return false;
    busy = true;
    notice = null;
    _notify();
    try {
      await repository.confirmPayReceived(slip.periodId);
      notice = 'Đã xác nhận bạn nhận được tiền lương.';
      noticeIsError = false;
      busy = false;
      await load(quiet: true);
      return true;
    } catch (e) {
      if (e is SessionExpiredException) onExpired?.call();
      notice = _failure(e);
      noticeIsError = true;
      return false;
    } finally {
      busy = false;
      _notify();
    }
  }

  /// Saves the salary account (all three empty clears it). Returns null when saved, else what to fix.
  Future<String?> saveAccount(PayAccount next) async {
    final problem = payAccountProblem(next);
    if (problem != null) return problem;
    if (busy) return 'Đang lưu, chờ một chút.';
    busy = true;
    _notify();
    try {
      await repository.setPayAccount(next);
      account = next;
      accountError = null;
      notice = next.isSet
          ? 'Đã lưu tài khoản nhận lương. Áp dụng từ kỳ lương chốt sau.'
          : 'Đã xóa tài khoản nhận lương.';
      noticeIsError = false;
      return null;
    } catch (e) {
      if (e is SessionExpiredException) onExpired?.call();
      return _failure(e);
    } finally {
      busy = false;
      _notify();
    }
  }

  static const _codes = {
    'payroll.period_reopened':
        'Kỳ lương đang mở lại để sửa nên chưa xác nhận được. Chờ quản lý chốt lại.',
    'payroll.not_paid_yet':
        'Quản lý chưa ghi nhận đã trả kỳ này nên chưa xác nhận được.',
    'payroll.already_received': 'Bạn đã xác nhận nhận tiền kỳ này rồi.',
  };

  String _failure(Object e) {
    if (e is SessionExpiredException) return 'Phiên đăng nhập đã hết hạn.';
    if (e is MainBackendException) {
      final known = _codes[e.errorCode];
      if (known != null) return known;
      if (e.statusCode == 404) {
        return 'Tài khoản này chưa có hồ sơ nhân viên nên chưa có bảng lương. Nhờ quản lý thêm hồ sơ.';
      }
      if (e.statusCode == 403) {
        return 'Tài khoản không đủ quyền xem bảng lương.';
      }
      if (e.statusCode == 503) {
        return 'Backend chưa bật bảng lương. Thử lại sau.';
      }
      return e.message;
    }
    if (e is AuthenticationException) return e.message;
    if (e is FormatException) return 'Dữ liệu bảng lương chưa đúng định dạng.';
    return 'Không tải được bảng lương. Kiểm tra kết nối rồi thử lại.';
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
