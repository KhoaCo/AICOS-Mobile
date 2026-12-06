import 'package:flutter/material.dart';

import '../../desktop/desktop_layout.dart';
import '../../desktop/desktop_pos_controller.dart';
import 'desktop_state_views.dart';
import 'pos_cart_panel.dart';
import 'pos_menu_panel.dart';
import 'pos_table_panel.dart';

/// The Cashier workspace body. Wide: tables, menu and cart side by side. Medium: menu and cart, the table is picked in a dialog.
/// Compact: one panel at a time, chosen by the tabs on top. The controller keeps the cart, table and filters through every resize.
class PosBoard extends StatelessWidget {
  const PosBoard({required this.controller, super.key});

  final DesktopPosController controller;

  Future<void> _pickTable(BuildContext context) => showDialog<void>(
    context: context,
    builder: (dialogContext) => Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420, maxHeight: 560),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Chọn bàn',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Đóng',
                    onPressed: () => Navigator.pop(dialogContext),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PosTablePanel(
                controller: controller,
                onPicked: () => Navigator.pop(dialogContext),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final size = DesktopSize.of(context);
    return Padding(
      padding: const EdgeInsets.all(12),
      child: switch (size) {
        DesktopSize.wide => Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 300,
              child: DesktopPanel(child: PosTablePanel(controller: controller)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DesktopPanel(child: PosMenuPanel(menu: controller.menu)),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 400,
              child: DesktopPanel(child: PosCartPanel(controller: controller)),
            ),
          ],
        ),
        DesktopSize.medium => Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: DesktopPanel(child: PosMenuPanel(menu: controller.menu)),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 360,
              child: DesktopPanel(
                child: PosCartPanel(
                  controller: controller,
                  onPickTable: () => _pickTable(context),
                ),
              ),
            ),
          ],
        ),
        DesktopSize.compact => _Compact(controller: controller),
      },
    );
  }
}

class _Compact extends StatelessWidget {
  const _Compact({required this.controller});
  final DesktopPosController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([controller, controller.menu]),
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final section in PosSection.values)
              ChoiceChip(
                key: Key('pos-tab-${section.name}'),
                selected: controller.section == section,
                onSelected: (_) => controller.showSection(section),
                label: Text(
                  section == PosSection.cart && controller.menu.cart.isNotEmpty
                      ? '${section.label} (${controller.menu.totalQuantity})'
                      : section.label,
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Expanded(
          child: DesktopPanel(
            child: switch (controller.section) {
              PosSection.tables => PosTablePanel(
                controller: controller,
                onPicked: () => controller.showSection(PosSection.menu),
              ),
              PosSection.menu => PosMenuPanel(menu: controller.menu),
              PosSection.cart => PosCartPanel(
                controller: controller,
                onPickTable: () => controller.showSection(PosSection.tables),
              ),
            },
          ),
        ),
      ],
    ),
  );
}
