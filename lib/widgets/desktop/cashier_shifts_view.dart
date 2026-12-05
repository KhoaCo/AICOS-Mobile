import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../desktop/desktop_shifts_controller.dart';
import '../../theme/app_theme.dart';
import 'current_shift_view.dart';
import 'shift_history_view.dart';

/// Ca thu ngân: two tabs. "Ca hiện tại" is the shift the cashier has open (its cash, its transactions, the cash count and the close);
/// "Lịch sử ca" is every shift of the branch. Above them: a refresh and, when a shift is open, the button that goes to the cash count.
class CashierShiftsView extends StatefulWidget {
  const CashierShiftsView({required this.controller, super.key});
  final DesktopCashierController controller;

  @override
  State<CashierShiftsView> createState() => _CashierShiftsViewState();
}

class _CashierShiftsViewState extends State<CashierShiftsView> {
  final _countFocus = FocusNode();

  @override
  void dispose() {
    _countFocus.dispose();
    super.dispose();
  }

  Widget _tab(DesktopShiftsController s, ShiftsTab tab) {
    final selected = s.tab == tab;
    return Material(
      color: selected ? AppColors.primaryContainer : Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        key: Key('shifts-tab-${tab.name}'),
        borderRadius: BorderRadius.circular(20),
        onTap: () => s.setTab(tab),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Text(
            tab.label,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : AppColors.onSurface,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final s = c.shifts;
    final open = c.dashboard.currentShift;
    final current = s.tab == ShiftsTab.current;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLowest,
                  border: Border.all(color: AppColors.outlineVariant),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [for (final t in ShiftsTab.values) _tab(s, t)],
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    key: const Key('shifts-refresh'),
                    onPressed: s.loading || c.dashboard.busy ? null : c.load,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Làm mới'),
                  ),
                  if (current && open != null && c.payments.enabled)
                    FilledButton(
                      key: const Key('shifts-count'),
                      onPressed: _countFocus.requestFocus,
                      child: const Text('Kiểm đếm & Kết ca'),
                    ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: current
              ? CurrentShiftView(controller: c, countFocus: _countFocus)
              : ShiftHistoryView(controller: c),
        ),
      ],
    );
  }
}
