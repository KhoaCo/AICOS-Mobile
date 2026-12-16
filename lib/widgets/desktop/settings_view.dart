import 'package:flutter/material.dart';

import '../../desktop/desktop_auth.dart';
import '../../desktop/desktop_settings_info.dart';
import '../../desktop/realtime/realtime_coordinator.dart';
import '../../utils/display_formatters.dart';
import 'settings_card.dart';

/// Cài đặt, the same page for a Cashier and a Barista: who is signed in, how the app reaches the Backend, the card about the role's devices
/// ([devices]) and the version. It only shows facts the app already has; nothing here changes the Backend, and there is no password change
/// because the Backend flow for it is not in the mobile app either.
class SettingsView extends StatelessWidget {
  const SettingsView({
    required this.listenable,
    required this.devices,
    required this.appName,
    required this.info,
    this.realtime,
    this.user,
    this.onSignOut,
    super.key,
  });

  /// What makes the page redraw (the controller of the workspace, the live connection).
  final Listenable listenable;

  /// The card about the devices of this role (the Cashier's printer and money, the Barista's slips and labels).
  final Widget Function() devices;

  /// The name of the app as the role knows it.
  final String appName;
  final DesktopSettingsInfo info;
  final RealtimeCoordinator? realtime;
  final DesktopUser? user;
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([listenable, ?realtime]),
    builder: (context, _) {
      final cards = [_account(), _connection(), devices(), _app()];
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

  Widget _app() => SettingsCard(
    title: 'Ứng dụng',
    icon: Icons.info_outline,
    children: [
      SettingsRow('Tên', appName),
      SettingsRow(
        'Phiên bản',
        info.version,
        valueKey: const Key('settings-version'),
      ),
    ],
  );
}
