import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../desktop/desktop_order_controller.dart';
import '../../models/main_customer_lookup.dart';
import '../../models/main_operations.dart';
import '../../models/order_creation_models.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import '../create_order/guest_count_selector.dart';
import 'desktop_state_views.dart';
import '../create_order/product_customization_sheet.dart';
import 'pos_cart_panel.dart';
import 'sent_order_card.dart';
import 'session_totals_card.dart';
import 'receipt_preview_dialog.dart';

/// The order side of the sales page: which table and session it is for, the lines of the cart that is about to be sent, the orders the
/// session already has (with where each is in the Bar), the total and the actions. While an order has no answer the cart is locked and
/// the only actions are to send the same order again, to check the table's bill, or (after checking) to release the lock.
class OrderCartPanel extends StatefulWidget {
  const OrderCartPanel({
    required this.controller,
    required this.onPickTable,
    required this.onCheckTable,
    this.cashier,
    this.onStartTakeaway,
    super.key,
  });

  final DesktopOrderController controller;

  /// The Cashier controller: the session's orders, the bill for the receipt, and the way back to the table plan.
  final DesktopCashierController? cashier;

  /// No table yet: go and choose one.
  final VoidCallback onPickTable;

  /// Open the target table (or the takeaway list) to read what the Backend has (used before releasing an unanswered order).
  final VoidCallback onCheckTable;

  /// Start a takeaway order instead of a table order.
  final bool Function()? onStartTakeaway;

  @override
  State<OrderCartPanel> createState() => _OrderCartPanelState();
}

class _OrderCartPanelState extends State<OrderCartPanel> {
  DesktopOrderController get controller => widget.controller;
  DesktopCashierController? get cashier => widget.cashier;
  VoidCallback get onPickTable => widget.onPickTable;
  VoidCallback get onCheckTable => widget.onCheckTable;
  bool Function()? get onStartTakeaway => widget.onStartTakeaway;

  /// The sent order shown in the panel; the newest one until the cashier picks another.
  String? _picked;

  Future<void> _editLine(BuildContext context, CartItem item) async {
    final menu = controller.menu;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      constraints: const BoxConstraints(maxWidth: 560),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => ProductCustomizationSheet(
        product: item.product,
        allowedToppings: menu.allowedToppings(item.product),
        initialItem: item,
        onSave: (updated) {
          if (menu.updateItem(item.id, updated)) Navigator.pop(sheetContext);
        },
      ),
    );
  }

  Future<bool> _confirm(
    BuildContext context,
    String title,
    String body,
    String action,
  ) async =>
      await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Quay lại'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(action),
            ),
          ],
        ),
      ) ==
      true;

  Future<void> _clear(BuildContext context) async {
    if (await _confirm(
      context,
      'Xóa giỏ hàng?',
      'Các món chưa gửi sẽ bị bỏ.',
      'Xóa giỏ',
    )) {
      controller.clearCart();
    }
  }

  Future<void> _send(BuildContext context) async {
    final c = controller;
    final t = c.table;
    if (t == null && !c.takeaway) return;
    // A takeaway / counter order only goes down to the Bar once it is paid (the Backend's rule), so it is saved here, not sent.
    final saveOnly = t == null;
    final ok = await _confirm(
      context,
      saveOnly ? 'Lưu đơn?' : 'Gửi đơn đến Bar?',
      '${c.menu.totalQuantity} món ${t == null ? '${c.counter ? 'tại quầy' : 'mang về'}${c.customerName.trim().isEmpty ? '' : ' cho ${c.customerName.trim()}'}' : 'cho bàn ${t.code}'}, tổng ${formatVnd(c.menu.totalPrice)}. ${saveOnly ? 'Đơn được lưu trên hệ thống. Thu tiền ở mục Đơn hàng thì phiếu mới xuống Bar.' : 'Đơn được lưu trên hệ thống và xuống Bar.'}',
      saveOnly ? 'Lưu đơn' : 'Gửi đơn',
    );
    if (ok) await c.submit();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([controller, controller.menu, ?cashier]),
    builder: (context, _) {
      final c = controller;
      final table = c.table;
      final cart = c.menu.cart;
      final session = cashier == null || table == null
          ? null
          : cashier!.sessionOf(table);
      final subtitle = c.takeaway
          ? (c.counter
                ? 'Đơn tại quầy · tên khách không bắt buộc'
                : 'Đơn mang về · tên khách không bắt buộc')
          : table == null
          ? 'Chưa chọn bàn'
          : 'Bàn ${table.code} · ${session == null ? 'Phiên mới' : 'Phiên #${shortId(session.id)}'}';

      final orders = cashier == null || table == null || session == null
          ? const <MainOrder>[]
          : cashier!.sessionOrders;
      final current =
          orders.where((o) => o.id == _picked).firstOrNull ??
          (orders.isEmpty ? null : orders.last);
      final picker = current == null
          ? null
          : Container(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.outlineVariant),
                borderRadius: BorderRadius.circular(8),
              ),
              child: DropdownButton<String>(
                key: const Key('sent-order-picker'),
                value: current.id,
                isExpanded: true,
                isDense: true,
                underline: const SizedBox.shrink(),
                items: [
                  for (final o in orders)
                    DropdownMenuItem(
                      value: o.id,
                      child: Text(
                        'Đơn #${o.code}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (id) => setState(() => _picked = id),
              ),
            );

      final clearButton = OutlinedButton.icon(
        key: const Key('order-clear'),
        onPressed: c.locked || cart.isEmpty ? null : () => _clear(context),
        icon: const Icon(Icons.delete_outline),
        label: const Text('Xóa giỏ'),
      );
      final sendButton = FilledButton.icon(
        key: const Key('order-send'),
        onPressed: c.canSend ? () => _send(context) : null,
        icon: c.submitting
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.send_outlined),
        label: Text(c.table == null && c.takeaway ? 'Lưu đơn' : 'Gửi Barista'),
      );
      // Print the estimate and go back to the table plan: in the footer when the panel is tall, at the end of the scrolling order when
      // it is short, so the footer keeps only what sending needs.
      final secondary = cashier == null
          ? null
          : _Buttons(
              children: [
                OutlinedButton.icon(
                  key: const Key('order-print-estimate'),
                  onPressed:
                      table != null && session != null && cashier!.bill != null
                      ? () => showReceiptPreview(
                          context,
                          load: () => cashier!.loadReceipt(table),
                          printer: cashier!.receiptPrinter,
                          files: cashier!.receiptFiles,
                        )
                      : null,
                  icon: const Icon(Icons.print_outlined),
                  label: const Text('In bill'),
                ),
                OutlinedButton.icon(
                  key: const Key('order-back-tables'),
                  onPressed: () => cashier!.showSection(CashierSection.tables),
                  icon: const Icon(Icons.map_outlined),
                  label: const Text('Quay lại sơ đồ bàn'),
                ),
              ],
            );
      // A takeaway order with a voucher the Backend accepted for this cart: what the customer pays after the discount.
      final voucher =
          c.takeaway &&
              c.voucherState == VoucherState.applied &&
              !c.voucherStale
          ? c.quote
          : null;
      final total = Text(
        formatVnd(voucher?.amountToPay ?? c.menu.totalPrice),
        key: const Key('order-total'),
        style: const TextStyle(
          fontFamily: 'SpaceGrotesk',
          fontSize: 19,
          fontWeight: FontWeight.w800,
          color: AppColors.primary,
        ),
      );

      return LayoutBuilder(
        builder: (context, box) {
          // The heights below grow with the text size: large text needs more room for the same footer and header.
          final scale = MediaQuery.textScalerOf(context).scale(1);
          final textGrowth = scale < 1 ? 1.0 : scale;
          final roomy = box.maxHeight >= 560 * textGrowth;
          // Hardly any height (a small window with large text): no header and a footer of one row, so the send button stays on screen.
          final cramped = box.maxHeight < 360;
          // The header stays on top only when there is room; otherwise it scrolls with the order, so it can never push the footer out.
          final header = _OrderHeader(subtitle: subtitle, picker: picker);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (roomy)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
                  child: header,
                ),
              Expanded(
                child: Scrollbar(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                    // One child: the whole order is built at once, so the lines are there even when a banner above pushes them down.
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (!roomy && !cramped)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: header,
                            ),
                          if (table == null && !c.takeaway)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  OutlinedButton(
                                    key: const Key('order-pick-table'),
                                    onPressed: onPickTable,
                                    child: const Text('Chọn bàn'),
                                  ),
                                  if (onStartTakeaway != null)
                                    OutlinedButton(
                                      key: const Key('order-start-takeaway'),
                                      onPressed: () => onStartTakeaway!(),
                                      child: const Text('Đơn mang về'),
                                    ),
                                ],
                              ),
                            ),
                          if (c.uncertain != null)
                            _UncertainBlock(
                              controller: c,
                              onCheckTable: onCheckTable,
                              confirm: (title, body, action) =>
                                  _confirm(context, title, body, action),
                            ),
                          if (c.problem != null)
                            DesktopBanner(
                              message: c.problem!,
                              isError: true,
                              onClose: c.dismissMessages,
                            ),
                          if (c.notice != null)
                            DesktopBanner(
                              message: c.notice!,
                              onClose: c.dismissMessages,
                            ),
                          if (c.takeaway) ...[
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                c.counter
                                    ? 'Đơn tại quầy: không gắn bàn, có thể bỏ trống tên khách. Thu tiền và giao món ở mục Đơn hàng.'
                                    : 'Đơn mang về: không gắn bàn, có thể bỏ trống tên khách. Thu tiền và giao món ở mục Đơn hàng.',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                            ),
                            _PhoneField(
                              value: c.customerPhone,
                              enabled: !c.locked,
                              onChanged: c.setCustomerPhone,
                            ),
                            _CustomerCard(controller: c),
                            _NameField(
                              value: c.customerName,
                              enabled: !c.locked,
                              onChanged: c.setCustomerName,
                            ),
                            if (!c.nameValid && c.customerName.isNotEmpty)
                              const Padding(
                                padding: EdgeInsets.only(bottom: 8),
                                child: Text(
                                  'Tên nhận hàng tối đa 60 ký tự.',
                                  style: TextStyle(color: AppColors.error),
                                ),
                              ),
                          ],
                          if (table != null) ...[
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                c.sessionId == null
                                    ? 'Mở phiên mới cho bàn này.'
                                    : 'Gọi thêm vào phiên đang mở của bàn.',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                            ),
                            if (c.sessionId == null)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Row(
                                  children: [
                                    const Expanded(child: Text('Số khách')),
                                    // Locked with the cart: the number of guests is part of the unanswered request.
                                    if (c.locked)
                                      Text(
                                        '${c.guests}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      )
                                    else
                                      GuestCountSelector(
                                        value: c.guests,
                                        onChanged: c.setGuests,
                                      ),
                                  ],
                                ),
                              ),
                          ],
                          if (table == null && !c.takeaway)
                            const Text(
                              'Chọn bàn ở ô Bàn phía trên, hoặc bấm Đơn mang về.',
                              style: TextStyle(
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                          if (cart.isEmpty && (table != null || c.takeaway))
                            const Text(
                              'Giỏ trống. Chọn món ở Menu.',
                              style: TextStyle(
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                          for (final item in cart)
                            PosCartLine(
                              key: ValueKey(item.id),
                              item: item,
                              locked: c.locked,
                              onMinus: () => c.menu.changeQuantity(item.id, -1),
                              onPlus: () => c.menu.changeQuantity(item.id, 1),
                              onRemove: () => c.menu.removeItem(item.id),
                              onEdit: () => _editLine(context, item),
                            ),
                          if (c.menu.cartError != null)
                            Text(
                              c.menu.cartError!,
                              style: const TextStyle(color: AppColors.error),
                            ),
                          if (c.takeaway) _VoucherBox(controller: c),
                          if (cramped && picker != null) ...[
                            const SizedBox(height: 8),
                            picker,
                          ],
                          if (current != null) SentOrderCard(order: current),
                          if (cashier != null &&
                              table != null &&
                              session != null &&
                              cashier!.bill != null)
                            SessionTotalsCard(
                              cashier: cashier!,
                              tableCode: table.code,
                              sessionId: session.id,
                            ),
                          if (!roomy && secondary != null) ...[
                            const SizedBox(height: 10),
                            secondary,
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                padding: EdgeInsets.all(cramped ? 8 : 12),
                decoration: const BoxDecoration(
                  color: AppColors.surfaceContainerLow,
                  border: Border(
                    top: BorderSide(color: AppColors.outlineVariant),
                  ),
                ),
                child: cramped
                    ? Row(
                        children: [
                          Expanded(child: total),
                          OutlinedButton(
                            key: const Key('order-clear'),
                            onPressed: c.locked || cart.isEmpty
                                ? null
                                : () => _clear(context),
                            child: const Icon(Icons.delete_outline),
                          ),
                          const SizedBox(width: 8),
                          sendButton,
                        ],
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (roomy) ...[
                            Row(
                              children: [
                                const Expanded(
                                  child: Text('Tạm tính (giỏ chưa gửi)'),
                                ),
                                Text(
                                  formatVnd(c.menu.totalPrice),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            if (voucher != null) ...[
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text('Giảm giá (${voucher.code})'),
                                  ),
                                  Text(
                                    '-${formatVnd(voucher.discount)}',
                                    key: const Key('order-discount'),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.tertiary,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 6),
                          ],
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primaryFixed.withValues(
                                alpha: .6,
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    voucher == null
                                        ? 'Tổng giỏ'
                                        : 'Tổng thanh toán',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                total,
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          _Buttons(children: [clearButton, sendButton]),
                          if (roomy && secondary != null) ...[
                            const SizedBox(height: 8),
                            secondary,
                          ],
                        ],
                      ),
              ),
            ],
          );
        },
      );
    },
  );
}

/// Title of the panel with the table and session, and the picker of the sent orders at its right. When the two do not fit on a line
/// (a narrow panel or large text) the picker goes under the title instead of squeezing it.
class _OrderHeader extends StatelessWidget {
  const _OrderHeader({required this.subtitle, required this.picker});
  final String subtitle;
  final Widget? picker;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 6,
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.shopping_cart_outlined, size: 26),
          const SizedBox(width: 10),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Đơn hàng của phiên bàn',
                  key: Key('order-title'),
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                Text(
                  subtitle,
                  key: const Key('order-subtitle'),
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      if (picker != null) SizedBox(width: 150, child: picker),
    ],
  );
}

/// Buttons in two columns that wrap by row.
class _Buttons extends StatelessWidget {
  const _Buttons({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final width = (box.maxWidth - 8) / 2;
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );
}

/// The customer's name for a takeaway order. Keeps its own text controller so typing is not interrupted by rebuilds; a value changed from
/// outside (the order was saved and the name cleared) is shown.
class _NameField extends StatefulWidget {
  const _NameField({
    required this.value,
    required this.enabled,
    required this.onChanged,
  });
  final String value;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  State<_NameField> createState() => _NameFieldState();
}

class _NameFieldState extends State<_NameField> {
  late final TextEditingController _text = TextEditingController(
    text: widget.value,
  );

  @override
  void didUpdateWidget(_NameField old) {
    super.didUpdateWidget(old);
    if (widget.value != _text.text) _text.text = widget.value;
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: TextField(
      key: const Key('takeaway-name'),
      controller: _text,
      enabled: widget.enabled,
      onChanged: widget.onChanged,
      textInputAction: TextInputAction.done,
      decoration: InputDecoration(
        labelText: 'Tên khách (không bắt buộc)',
        border: const OutlineInputBorder(),
        isDense: true,
      ),
    ),
  );
}

/// The phone of the customer: optional, digits only, with a cross to empty it. Once it is a whole number the Backend is asked whether it
/// belongs to a member.
class _PhoneField extends StatefulWidget {
  const _PhoneField({
    required this.value,
    required this.enabled,
    required this.onChanged,
  });
  final String value;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  State<_PhoneField> createState() => _PhoneFieldState();
}

class _PhoneFieldState extends State<_PhoneField> {
  late final TextEditingController _text = TextEditingController(
    text: widget.value,
  );

  @override
  void didUpdateWidget(_PhoneField old) {
    super.didUpdateWidget(old);
    if (widget.value != _text.text) _text.text = widget.value;
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _changed(String value) {
    setState(() {});
    widget.onChanged(value);
  }

  @override
  Widget build(BuildContext context) {
    final digits = normalizePhone(_text.text);
    final incomplete =
        _text.text.trim().isNotEmpty &&
        (digits.length < 10 || digits.length > 15);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextField(
        key: const Key('takeaway-phone'),
        controller: _text,
        enabled: widget.enabled,
        onChanged: _changed,
        keyboardType: TextInputType.phone,
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[0-9+ .\-]')),
          LengthLimitingTextInputFormatter(18),
        ],
        decoration: InputDecoration(
          labelText: 'Số điện thoại khách (tích điểm / tra cứu)',
          prefixIcon: const Icon(Icons.phone_outlined, size: 20),
          suffixIcon: _text.text.isEmpty
              ? null
              : IconButton(
                  key: const Key('takeaway-phone-clear'),
                  tooltip: 'Xóa số điện thoại',
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: widget.enabled
                      ? () {
                          _text.clear();
                          _changed('');
                        }
                      : null,
                ),
          errorText: incomplete ? 'Số điện thoại cần đủ 10 số.' : null,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          isDense: true,
        ),
      ),
    );
  }
}

/// A small rounded label such as "Đã có tài khoản".
class _Badge extends StatelessWidget {
  const _Badge(
    this.text, {
    required this.color,
    required this.onColor,
    this.icon,
  });
  final String text;
  final Color color, onColor;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 12, color: onColor),
          const SizedBox(width: 4),
        ],
        Text(
          text,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: onColor,
          ),
        ),
      ],
    ),
  );
}

/// Who the phone belongs to: a card with the member's name, "Khách quen" and "Đã có tài khoản", their tier and points; or "Khách lạ"
/// when nobody has the number.
class _CustomerCard extends StatelessWidget {
  const _CustomerCard({required this.controller});
  final DesktopOrderController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final member = c.member;
    final Widget body;
    switch (c.lookup) {
      case CustomerLookup.none:
        return const SizedBox.shrink();
      case CustomerLookup.checking:
        body = const Row(
          children: [
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 10),
            Text(
              'Đang tra cứu khách…',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ],
        );
      case CustomerLookup.member:
        body = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  member!.name.isEmpty ? 'Thành viên' : member.name,
                  key: const Key('customer-name'),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const _Badge(
                  'Khách quen',
                  icon: Icons.star,
                  color: AppColors.secondaryFixed,
                  onColor: AppColors.secondary,
                ),
                const _Badge(
                  'Đã có tài khoản',
                  color: AppColors.tertiaryFixed,
                  onColor: AppColors.tertiary,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${member.tierLabel} • ${member.points} điểm',
              key: const Key('customer-tier-points'),
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.onSurfaceVariant,
              ),
            ),
            const Divider(height: 16),
            const Text(
              'Đơn được gắn vào tài khoản của khách để cộng điểm.',
              style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
            ),
          ],
        );
      case CustomerLookup.stranger:
        body = const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Khách lạ',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                _Badge(
                  'Chưa có tài khoản',
                  color: AppColors.secondaryFixed,
                  onColor: AppColors.secondary,
                ),
              ],
            ),
            SizedBox(height: 4),
            Text(
              'Số điện thoại vẫn được ghi vào đơn để gọi khi cần.',
              style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
            ),
          ],
        );
      case CustomerLookup.shared:
        body = const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Nhiều tài khoản dùng số này',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            SizedBox(height: 4),
            Text(
              'Chưa gắn khách vào đơn. Số điện thoại vẫn được ghi vào đơn.',
              style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
            ),
          ],
        );
      case CustomerLookup.failed:
        body = Row(
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Chưa tra cứu được khách',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.error,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Vẫn gửi đơn được, số điện thoại được ghi vào đơn.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            TextButton(
              key: const Key('customer-lookup-retry'),
              onPressed: c.lookupCustomer,
              child: const Text('Tra lại'),
            ),
          ],
        );
    }
    return Container(
      key: Key('customer-lookup-${c.lookup.name}'),
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        border: Border.all(color: AppColors.outlineVariant),
        borderRadius: BorderRadius.circular(12),
      ),
      child: body,
    );
  }
}

/// The voucher code of the order, under the lines of the cart: the Backend checks the code against the cart first, a green label shows
/// what it takes off, and the order carries the code only once it is accepted.
class _VoucherBox extends StatefulWidget {
  const _VoucherBox({required this.controller});
  final DesktopOrderController controller;

  @override
  State<_VoucherBox> createState() => _VoucherBoxState();
}

class _VoucherBoxState extends State<_VoucherBox> {
  late final TextEditingController _text = TextEditingController(
    text: widget.controller.voucherCode,
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    if (_text.text != c.voucherCode) _text.text = c.voucherCode;
    // The cart changed after the code was accepted: ask again, so the discount shown is the one the order gets.
    if (c.voucherStale) {
      WidgetsBinding.instance.addPostFrameCallback((_) => c.refreshVoucher());
    }
    final quote = c.quote;
    final checking = c.voucherState == VoucherState.checking;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('voucher-code'),
                  controller: _text,
                  enabled: !c.locked,
                  textCapitalization: TextCapitalization.characters,
                  inputFormatters: [LengthLimitingTextInputFormatter(30)],
                  onChanged: c.setVoucherCode,
                  onSubmitted: (_) => c.applyVoucher(),
                  decoration: InputDecoration(
                    hintText: 'Nhập mã voucher...',
                    prefixIcon: const Icon(
                      Icons.confirmation_number_outlined,
                      size: 20,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                key: const Key('voucher-apply'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: c.locked || checking || c.voucherCode.trim().isEmpty
                    ? null
                    : c.applyVoucher,
                child: Text(checking ? 'Đang kiểm tra…' : 'Áp dụng'),
              ),
            ],
          ),
          if (c.voucherState == VoucherState.applied && quote != null)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
              decoration: BoxDecoration(
                color: AppColors.tertiaryFixed.withValues(alpha: .45),
                border: Border.all(
                  color: AppColors.tertiary.withValues(alpha: .35),
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.confirmation_number_outlined,
                    size: 18,
                    color: AppColors.tertiary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${quote.code} • Giảm ${formatVnd(quote.discount)}',
                      key: const Key('voucher-result'),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.tertiary,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const Key('voucher-clear'),
                    tooltip: 'Bỏ mã',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: c.locked ? null : c.clearVoucher,
                  ),
                ],
              ),
            )
          else if (c.voucherState == VoucherState.rejected &&
              c.voucherMessage != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                c.voucherMessage!,
                key: const Key('voucher-problem'),
                style: const TextStyle(fontSize: 12, color: AppColors.error),
              ),
            )
          else if (c.voucherPending && c.voucherState == VoucherState.none)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'Bấm Áp dụng để kiểm tra mã, hoặc xóa mã trước khi gửi đơn.',
                key: Key('voucher-pending'),
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The order that got no answer: what is known, and the three ways out.
class _UncertainBlock extends StatelessWidget {
  const _UncertainBlock({
    required this.controller,
    required this.onCheckTable,
    required this.confirm,
  });
  final DesktopOrderController controller;
  final VoidCallback onCheckTable;
  final Future<bool> Function(String title, String body, String action) confirm;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.errorContainer,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          controller.uncertain!,
          key: const Key('order-uncertain'),
          style: const TextStyle(
            fontSize: 13,
            color: AppColors.onErrorContainer,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            FilledButton(
              key: const Key('order-retry'),
              onPressed: controller.submitting ? null : controller.retry,
              child: const Text('Gửi lại đúng đơn cũ'),
            ),
            OutlinedButton(
              key: const Key('order-check-table'),
              onPressed: onCheckTable,
              child: Text(
                controller.takeaway
                    ? (controller.counter
                          ? 'Mở danh sách đơn hàng'
                          : 'Mở danh sách mang về')
                    : 'Kiểm tra bill của bàn',
              ),
            ),
            TextButton(
              key: const Key('order-release'),
              onPressed: controller.submitting
                  ? null
                  : () async {
                      if (await confirm(
                        'Bỏ khóa giỏ hàng?',
                        'Chỉ làm khi bạn đã xem bill của bàn và chắc chắn không có đơn mới. Nếu đơn thực ra đã được lưu, gửi lại các món này sẽ tạo đơn thứ hai.',
                        'Đã kiểm tra, bỏ khóa',
                      )) {
                        controller.releaseUncertain();
                      }
                    },
              child: const Text('Đã kiểm tra, không có đơn'),
            ),
          ],
        ),
      ],
    ),
  );
}
