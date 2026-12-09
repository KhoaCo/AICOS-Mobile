import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../desktop/desktop_layout.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'current_shift_table.dart';
import 'desktop_state_views.dart';
import 'kpi_card.dart';
import 'money_dialogs.dart';
import 'shift_count_panel.dart';
import 'shifts_table.dart' show shiftMoney;

/// "Ca hiện tại": four figures of the shift the cashier has open (opening cash, cash collected, cash expected in the drawer, QR), the
/// shift's transactions as a table and, beside it, the shift's details with the cash count and the close. With no shift open it says
/// so and offers to open one. [countFocus] is the cash field of the count.
class CurrentShiftView extends StatelessWidget {
  const CurrentShiftView({
    required this.controller,
    required this.countFocus,
    super.key,
  });
  final DesktopCashierController controller;
  final FocusNode countFocus;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final d = c.dashboard;
    final shift = d.currentShift;
    if (shift == null) {
      return _NoShift(controller: c);
    }
    final opened = DateTime.tryParse('${shift['openedAtUtc']}')?.toLocal();
    final cashRows = c.shifts.mineTransactions
        .where((t) => t['method'] == 'Cash')
        .length;
    String money(String key) => formatVnd(shiftMoney(shift[key]) ?? 0);
    final cards = KpiWrap(
      cards: [
        KpiCard(
          valueKey: 'shifts-mine-opening',
          label: 'Tiền đầu ca',
          value: money('openingCash'),
          icon: Icons.account_balance_wallet_outlined,
          lines: [if (opened != null) 'Mở lúc ${hourMinute(opened)}'],
        ),
        KpiCard(
          valueKey: 'shifts-mine-cash',
          label: 'Thu tiền mặt',
          value: money('cashCollected'),
          icon: Icons.payments_outlined,
          lines: [
            if (c.shifts.mineTransactions.isNotEmpty ||
                c.shifts.mineError == null)
              '$cashRows giao dịch • Vào két',
          ],
        ),
        KpiCard(
          valueKey: 'shifts-mine-expected',
          label: 'Dự kiến trong két',
          value: money('expectedCash'),
          icon: Icons.history_toggle_off,
          lines: const ['Đầu ca + Tiền mặt'],
        ),
        KpiCard(
          valueKey: 'shifts-mine-qr',
          label: 'Thanh toán QR',
          value: d.collections == null ? '—' : formatVnd(d.collections!.qr),
          icon: Icons.qr_code_2,
          lines: const [
            'Hôm nay, cả chi nhánh',
            'Báo cáo riêng • Không cộng két',
          ],
        ),
      ],
    );
    final size = DesktopSize.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final table = DesktopPanel(
      child: CurrentShiftTable(
        shifts: c.shifts,
        owner: (
          shift: shift['code'] as String?,
          cashier: shift['cashierName'] as String?,
        ),
        onOpenOrders: () => c.showSection(CashierSection.orders),
      ),
    );
    Widget side(bool scrolls) {
      final panel = Padding(
        padding: const EdgeInsets.all(16),
        child: ShiftCountPanel(
          controller: c,
          shift: shift,
          countFocus: countFocus,
        ),
      );
      return DesktopPanel(
        child: scrolls ? SingleChildScrollView(child: panel) : panel,
      );
    }

    return LayoutBuilder(
      builder: (context, box) {
        final stacked =
            size == DesktopSize.compact ||
            box.maxHeight < 640 * (scale < 1 ? 1.0 : scale);
        if (stacked) {
          // A narrow or short window: one column that scrolls.
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            children: [
              cards,
              const SizedBox(height: 12),
              SizedBox(height: 460, child: table),
              const SizedBox(height: 12),
              side(false),
            ],
          );
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              cards,
              const SizedBox(height: 12),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: table),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: size == DesktopSize.wide ? 380 : 340,
                      child: side(true),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// No shift open: what that means for cash, and the button to open one.
class _NoShift extends StatelessWidget {
  const _NoShift({required this.controller});
  final DesktopCashierController controller;

  Future<void> _open(BuildContext context) async {
    final input = await showOpenShiftDialog(context);
    if (input == null) return;
    await controller.payments.openShift(input.cash, input.note);
  }

  @override
  Widget build(BuildContext context) {
    final d = controller.dashboard;
    final payments = controller.payments;
    final lastClosed = d.lastClosed;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.work_history_outlined,
                size: 44,
                color: AppColors.onSurfaceVariant,
              ),
              const SizedBox(height: 10),
              Text(
                d.shiftError != null ? 'Chưa đọc được ca' : 'Bạn chưa mở ca',
                key: const Key('shifts-mine'),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                d.shiftError ??
                    (lastClosed == null
                        ? 'Mở ca để theo dõi tiền mặt và kiểm đếm két khi kết ca.'
                        : 'Ca gần nhất ${lastClosed['code'] ?? ''} đã kết. Mở ca mới để theo dõi tiền mặt.'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.onSurfaceVariant),
              ),
              const SizedBox(height: 14),
              if (!payments.enabled)
                const Text(
                  'Mở, kết ca và đếm tiền chưa được bật trên Windows cho bản này; dùng app điện thoại.',
                  key: Key('shift-disabled'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: AppColors.outline),
                )
              else ...[
                if (payments.shiftProblem != null)
                  DesktopBanner(
                    message: payments.shiftProblem!,
                    isError: true,
                    onClose: payments.dismissShift,
                  ),
                if (payments.shiftNotice != null)
                  DesktopBanner(
                    message: payments.shiftNotice!,
                    onClose: payments.dismissShift,
                  ),
                if (payments.shiftUncertain)
                  FilledButton(
                    key: const Key('shift-retry'),
                    onPressed: payments.shiftBusy ? null : payments.retryShift,
                    child: const Text('Gửi lại đúng yêu cầu ca cũ'),
                  )
                else if (d.shiftError == null && !d.busy)
                  FilledButton.icon(
                    key: const Key('shifts-open'),
                    onPressed: payments.shiftBusy ? null : () => _open(context),
                    icon: const Icon(Icons.lock_open),
                    label: const Text('Mở ca'),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
