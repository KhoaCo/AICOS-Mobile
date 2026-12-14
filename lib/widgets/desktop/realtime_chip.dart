import 'package:flutter/material.dart';

import '../../desktop/realtime/realtime_coordinator.dart';
import '../../desktop/realtime/realtime_link.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'desktop_state_views.dart';

/// Whether the screen is live. It only describes the connection: the figures on screen are always the last successful read, and the time
/// of that read is shown, so an old screen can never pass for a current one.
class RealtimeChip extends StatelessWidget {
  const RealtimeChip({required this.coordinator, super.key});
  final RealtimeCoordinator? coordinator;

  @override
  Widget build(BuildContext context) {
    final c = coordinator;
    if (c == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final live = c.state == RealtimeState.connected;
        final read = c.lastRefreshAt;
        final label =
            '${c.statusLabel}${read == null ? '' : ' · cập nhật ${hourMinute(read)}'}${c.lastRefreshFailed ? ' · lần tải gần nhất lỗi' : ''}';
        return Tooltip(
          message:
              'Dữ liệu luôn lấy từ hệ thống; kết nối trực tiếp chỉ báo có thay đổi. Mất kết nối thì tự tải lại định kỳ.',
          child: DesktopChip(
            label,
            color: live
                ? AppColors.tertiaryFixed
                : c.lastRefreshFailed
                ? AppColors.errorContainer
                : AppColors.secondaryFixed,
            onColor: live
                ? AppColors.tertiary
                : c.lastRefreshFailed
                ? AppColors.onErrorContainer
                : AppColors.onSecondaryContainer,
            key: const Key('realtime-chip'),
          ),
        );
      },
    );
  }
}
