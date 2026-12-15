import 'package:flutter/material.dart';

import '../../desktop/desktop_auth.dart';
import '../../desktop/desktop_cashier_controller.dart';
import '../../desktop/desktop_settings_info.dart';
import '../../desktop/realtime/realtime_coordinator.dart';
import '../../desktop/receipts/desktop_receipt_printer.dart';
import '../../utils/display_formatters.dart';
import 'settings_card.dart';

/// Cài đặt: who is signed in, how the app reaches the Backend, the printer, the money features and the version. It only shows facts the
/// app already has; nothing here changes the Backend, and there is no password change because the Backend flow for it is not in the
/// mobile app either.
class CashierSettingsView extends StatelessWidget {
  const CashierSettingsView({
    required this.controller,
    required this.info,
    this.realtime,
    this.user,
    this.onSignOut,
    super.key,
  });
  final DesktopCashierController controller;
  final DesktopSettingsInfo info;
  final RealtimeCoordinator? realtime;
  final DesktopUser? user;
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([controller, ?realtime]),
    builder: (context, _) {
      final cards = [_account(), _connection(), _devices(), _app()];
      return LayoutBuilder(
        builder: (context, box) {
          // Two columns need room for a label, a value and the text growth; below that one column reads better.
          final growth = MediaQuery.textScalerOf(context).scale(1);
          final twoColumns = box.maxWidth >= 760 * growth;
          const gap = 12.0;
          final width = twoColumns
              ? (box.maxWidth - 24 - gap) / 2
              : box.maxWidth - 24;
          return Scrollbar(
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final card in cards)
                      SizedBox(width: width, child: card),
                  ],
                ),
              ],
            ),
          );
        },
      );
    },
  );

  Widget _account() {
    final u = user;
    return SettingsCard(
      title: 'Tài khoản',
      icon: Icons.person_outline,
      children: [
        SettingsRow('Họ tên', u?.name ?? 'Chưa đăng nhập'),
        SettingsRow('Vai trò', u?.roleLabel ?? '—'),
        SettingsRow('Chi nhánh', u?.branchName ?? '—'),
        SettingsRow(
          'Màn làm việc',
          u == null ? '—' : u.orderedWorkspaces.map((w) => w.label).join(', '),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            key: const Key('settings-sign-out'),
            onPressed: onSignOut,
            icon: const Icon(Icons.logout, size: 18),
            label: const Text('Đăng xuất'),
          ),
        ),
        const SettingsNote(
          'Đổi mật khẩu chưa có trong ứng dụng; liên hệ quản lý để được cấp lại.',
        ),
      ],
    );
  }

  Widget _connection() {
    final r = realtime;
    final read = r?.lastRefreshAt;
    return SettingsCard(
      title: 'Kết nối',
      icon: Icons.cloud_outlined,
      children: [
        const SettingsRow('Chế độ', 'Máy chủ thật (không dùng dữ liệu Demo)'),
        SettingsRow(
          'Máy chủ',
          info.server,
          valueKey: const Key('settings-server'),
        ),
        SettingsRow(
          'Mã đơn vị',
          info.tenantCode,
          valueKey: const Key('settings-tenant'),
        ),
        SettingsRow(
          'Trực tiếp',
          r == null ? 'Không dùng' : r.statusLabel,
          valueKey: const Key('settings-realtime'),
        ),
        SettingsRow(
          'Tải gần nhất',
          read == null ? 'Chưa có' : mainTime(read),
          valueKey: const Key('settings-last-read'),
        ),
        if (r?.lastRefreshFailed ?? false)
          const SettingsNote(
            'Lần tải gần nhất bị lỗi: số liệu trên màn hình có thể cũ. Bấm "Tải lại dữ liệu" ở đầu trang.',
            valueKey: Key('settings-read-failed'),
          ),
      ],
    );
  }

  Widget _devices() {
    final printer = controller.receiptPrinter;
    final hasPrinter = printer is! UnavailableReceiptPrinter;
    final pending = controller.recoverable.length;
    return SettingsCard(
      title: 'Máy in và thu tiền',
      icon: Icons.print_outlined,
      children: [
        SettingsRow(
          'Máy in K80',
          hasPrinter ? printer.name : 'Chưa có máy in',
          valueKey: const Key('settings-printer'),
        ),
        SettingsNote(
          hasPrinter
              ? 'Gửi lệnh in chỉ chứng minh đã chuyển cho máy in, không chứng minh giấy đã ra: hãy nhìn máy in.'
              : 'Bản này chưa nối máy in: "In bill" chỉ mở bản xem trước, không có gì được gửi đi in.',
          valueKey: const Key('settings-printer-note'),
        ),
        const SizedBox(height: 6),
        SettingsRow(
          'Thu tiền',
          controller.payments.enabled ? 'Bật' : 'Tắt (chỉ xem)',
          valueKey: const Key('settings-payments'),
        ),
        if (!controller.payments.enabled)
          const SettingsNote(
            'Thu tiền và mở/đóng ca bị khóa trong bản này.',
            valueKey: Key('settings-payments-note'),
          ),
        SettingsRow(
          'Chờ xác minh',
          pending == 0 ? 'Không có' : '$pending yêu cầu',
          valueKey: const Key('settings-pending'),
        ),
        if (pending > 0)
          const SettingsNote(
            'Xử lý ở thanh cảnh báo phía trên: kiểm tra hệ thống rồi gửi lại hoặc bỏ.',
          ),
      ],
    );
  }

  Widget _app() => SettingsCard(
    title: 'Ứng dụng',
    icon: Icons.info_outline,
    children: [
      const SettingsRow('Tên', 'AICOS Quầy thu ngân (Windows)'),
      SettingsRow(
        'Phiên bản',
        info.version,
        valueKey: const Key('settings-version'),
      ),
    ],
  );
}
