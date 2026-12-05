import 'package:flutter/material.dart';

import '../../../controllers/customer/customer_context_controller.dart';
import '../../../controllers/customer/customer_hub.dart';
import '../../../controllers/customer/pickup_controller.dart';
import '../../../models/customer/pickup_models.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/display_formatters.dart';
import '../../../widgets/customer/customer_login_sheet.dart';
import '../../../widgets/customer/customer_state_views.dart';
import '../../../widgets/customer/voucher_picker.dart';
import 'pickup_navigation.dart';
import 'pickup_order_screen.dart';
import '../../../utils/telex_input_formatter.dart';

/// Step 3: review the cart, choose the pickup time, confirm. The total shown here is the sum of the menu prices the app knows; the shop
/// confirms the real total when the order is created and the order screen shows that one.
class PickupCheckoutScreen extends StatefulWidget {
  const PickupCheckoutScreen({required this.hub, super.key});
  final CustomerHub hub;

  @override
  State<PickupCheckoutScreen> createState() => _PickupCheckoutScreenState();
}

class _PickupCheckoutScreenState extends State<PickupCheckoutScreen> {
  late final PickupController _pickup = widget.hub.pickup!;
  final _note = TextEditingController();

  @override
  void initState() {
    super.initState();
    _note.text = _pickup.note;
    // Not during the first build: the controller notifies, and a listener below is being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _pickup.slots == null) _pickup.loadSlots();
    });
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    _pickup.setNote(_note.text);
    final result = await _pickup.submit();
    if (!mounted) return;
    switch (result) {
      case PickupSubmitResult.placed:
        final order = _pickup.placed!;
        // Back from the order goes to the screen the flow was opened from, not into the half-finished flow.
        final navigator = Navigator.of(context);
        closePickupFlow(navigator);
        await navigator.push(
          MaterialPageRoute<void>(
            builder: (_) => PickupOrderScreen(
              hub: widget.hub,
              orderId: order.id,
              justPlaced: true,
            ),
          ),
        );
      case PickupSubmitResult.needsLogin:
        final ok = await showCustomerLogin(context, widget.hub);
        if (ok && mounted) await _confirm();
      case PickupSubmitResult.busy:
        break;
      case PickupSubmitResult.slotGone:
      case PickupSubmitResult.invalid:
      case PickupSubmitResult.unknown:
      case PickupSubmitResult.failed:
        showCustomerMessage(
          context,
          _pickup.submitError ?? 'Chưa đặt được. Vui lòng thử lại.',
          error: true,
        );
    }
  }

  Future<void> _clear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xóa giỏ đặt trước?'),
        content: const Text('Tất cả món đã chọn sẽ bị xóa.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Giữ lại'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Xóa giỏ'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      _pickup.clearCart();
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _pickup,
    builder: (context, _) {
      final canConfirm =
          _pickup.cartCount > 0 &&
          _pickup.chosenSlot != null &&
          !_pickup.submitting &&
          !_pickup.unknownOutcome;
      return Scaffold(
        appBar: AppBar(
          title: const Text('Xác nhận đặt trước'),
          actions: [
            if (_pickup.cartEditable && _pickup.cartCount > 0)
              IconButton(
                key: const ValueKey('pickup-clear'),
                tooltip: 'Xóa giỏ',
                onPressed: _clear,
                icon: const Icon(Icons.delete_outline),
              ),
          ],
        ),
        body: SafeArea(
          child: CustomerContentBox(
            maxWidth: 640,
            child: _pickup.cartCount == 0
                ? const CustomerEmptyView(
                    icon: Icons.shopping_bag_outlined,
                    title: 'Giỏ đặt trước đang trống',
                    message: 'Quay lại menu để chọn món.',
                  )
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (_pickup.unknownOutcome)
                        _UnknownBanner(pickup: _pickup, hub: widget.hub),
                      _Section(
                        title:
                            'Nhận tại ${_pickup.branch?.name ?? 'chi nhánh'}',
                        child: const Text(
                          'Bạn đến đúng chi nhánh này, đưa mã đơn cho nhân viên để nhận món. Không cần quét QR bàn.',
                          style: TextStyle(
                            color: AppColors.onSurfaceVariant,
                            height: 1.4,
                          ),
                        ),
                      ),
                      _Section(
                        title: 'Món đã chọn',
                        child: Column(
                          children: [
                            for (final item in _pickup.cart)
                              _CartRow(pickup: _pickup, itemId: item.id),
                            const Divider(),
                            Row(
                              children: [
                                const Expanded(
                                  child: Text(
                                    'Tạm tính',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Text(
                                  formatVnd(_pickup.cartTotal),
                                  key: const ValueKey('pickup-subtotal'),
                                  style: const TextStyle(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            VoucherCartRow(
                              hub: widget.hub,
                              amount: _pickup.cartTotal,
                              branchId: _pickup.branch?.id,
                              code: _pickup.promotionCode,
                              discount: _pickup.promotionDiscount,
                              enabled: _pickup.cartEditable,
                              onChanged: (code, discount) => _pickup
                                  .setPromotion(code, discount: discount),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Tổng cuối cùng do cửa hàng xác nhận khi tạo đơn.',
                              style: TextStyle(
                                color: AppColors.outline,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _Section(
                        title: 'Giờ lấy món',
                        child: _SlotPicker(pickup: _pickup),
                      ),
                      _Section(
                        title: 'Ghi chú cho đơn',
                        child: TextField(
                          key: const ValueKey('pickup-note'),
                          inputFormatters: const [TelexInputFormatter()],
                          controller: _note,
                          enabled: _pickup.cartEditable,
                          maxLength: 200,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            hintText: 'Ví dụ: gọi tên Lan khi đến lấy',
                          ),
                        ),
                      ),
                      if (!_pickup.capabilities.create)
                        const _NotOpenBanner()
                      else
                        const _PayFirstNotice(),
                    ],
                  ),
          ),
        ),
        bottomNavigationBar: _pickup.cartCount == 0
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: FilledButton(
                    key: const ValueKey('pickup-confirm'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    onPressed: canConfirm && _pickup.capabilities.create
                        ? _confirm
                        : null,
                    child: _pickup.submitting
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          )
                        : Text(
                            _pickup.chosenSlot == null
                                ? 'Chọn giờ lấy để tiếp tục'
                                : 'Đặt trước · lấy lúc ${hourMinute(_pickup.chosenSlot!.start)}',
                          ),
                  ),
                ),
              ),
      );
    },
  );
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.surfaceContainerHighest),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    ),
  );
}

class _CartRow extends StatelessWidget {
  const _CartRow({required this.pickup, required this.itemId});
  final PickupController pickup;
  final String itemId;

  @override
  Widget build(BuildContext context) {
    final item = pickup.cart.firstWhere((e) => e.id == itemId);
    final options = item.optionLabels;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.product.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                if (options.isNotEmpty || item.toppings.isNotEmpty)
                  Text(
                    [
                      ...options,
                      for (final t in item.toppings)
                        '${t.topping.name} x${t.quantity}',
                    ].join(' · '),
                    style: const TextStyle(
                      color: AppColors.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                if (item.note.isNotEmpty)
                  Text(
                    'Ghi chú: ${item.note}',
                    style: const TextStyle(
                      color: AppColors.outline,
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                Text(
                  formatVnd(item.totalPrice),
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            key: ValueKey('pickup-minus-$itemId'),
            tooltip: 'Bớt một',
            visualDensity: VisualDensity.compact,
            onPressed: pickup.cartEditable
                ? () => pickup.setQuantity(itemId, item.quantity - 1)
                : null,
            icon: const Icon(Icons.remove_circle_outline),
          ),
          Text(
            '${item.quantity}',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          IconButton(
            key: ValueKey('pickup-plus-$itemId'),
            tooltip: 'Thêm một',
            visualDensity: VisualDensity.compact,
            onPressed: pickup.cartEditable
                ? () => pickup.setQuantity(itemId, item.quantity + 1)
                : null,
            icon: const Icon(Icons.add_circle_outline),
          ),
        ],
      ),
    );
  }
}

class _SlotPicker extends StatelessWidget {
  const _SlotPicker({required this.pickup});
  final PickupController pickup;

  @override
  Widget build(BuildContext context) {
    final today = DateTime(pickup.now.year, pickup.now.month, pickup.now.day);
    final slots = pickup.slots;
    final earliest = slots?.earliest;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          children: [
            for (var i = 0; i < 2; i++)
              ChoiceChip(
                key: ValueKey('pickup-day-$i'),
                label: Text(i == 0 ? 'Hôm nay' : 'Ngày mai'),
                selected: pickup.day == today.add(Duration(days: i)),
                onSelected: pickup.cartEditable
                    ? (_) => pickup.selectDay(today.add(Duration(days: i)))
                    : null,
              ),
          ],
        ),
        const SizedBox(height: 10),
        switch (pickup.slotsStatus) {
          LoadStatus.loading || LoadStatus.idle => const SizedBox(
            height: 80,
            child: CustomerLoadingView(label: 'Đang tải khung giờ…'),
          ),
          LoadStatus.error => SizedBox(
            height: 140,
            child: CustomerErrorView(
              message: pickup.slotsError ?? 'Không tải được khung giờ.',
              onRetry: pickup.loadSlots,
            ),
          ),
          LoadStatus.ready when (slots?.slots.isEmpty ?? true) => const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'Chi nhánh không nhận đặt trước cho ngày này.',
              key: ValueKey('pickup-no-slots'),
            ),
          ),
          LoadStatus.ready => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (earliest != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: ActionChip(
                    key: const ValueKey('pickup-earliest'),
                    avatar: const Icon(Icons.bolt, size: 18),
                    label: Text('Sớm nhất · ${hourMinute(earliest.start)}'),
                    onPressed: pickup.cartEditable
                        ? pickup.chooseEarliest
                        : null,
                  ),
                )
              else
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Hôm nay không còn khung giờ trống. Thử ngày khác.',
                    key: ValueKey('pickup-none-free'),
                  ),
                ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final slot in slots!.slots)
                    _SlotChip(slot: slot, pickup: pickup),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Khung giờ khóa trước ${slots.cutoffMinutes} phút. Giờ do cửa hàng cập nhật.',
                style: const TextStyle(color: AppColors.outline, fontSize: 12),
              ),
              TextButton.icon(
                key: const ValueKey('pickup-reload-slots'),
                onPressed: pickup.loadSlots,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Làm mới khung giờ'),
              ),
            ],
          ),
        },
      ],
    );
  }
}

class _SlotChip extends StatelessWidget {
  const _SlotChip({required this.slot, required this.pickup});
  final PickupSlot slot;
  final PickupController pickup;

  @override
  Widget build(BuildContext context) {
    final selected = pickup.selectedSlot == slot.start;
    final reason = slot.locked ? 'Đã khóa' : (slot.full ? 'Đầy' : null);
    return ChoiceChip(
      key: ValueKey('pickup-slot-${hourMinute(slot.start)}'),
      selected: selected,
      label: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            hourMinute(slot.start),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          Text(
            reason ?? 'Còn ${slot.remaining}',
            style: const TextStyle(fontSize: 10),
          ),
        ],
      ),
      onSelected: slot.available && pickup.cartEditable
          ? (_) => pickup.chooseSlot(slot)
          : null,
    );
  }
}

class _NotOpenBanner extends StatelessWidget {
  const _NotOpenBanner();

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('pickup-not-open'),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(12),
    ),
    child: const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline, color: AppColors.primary),
        SizedBox(width: 10),
        Expanded(
          child: Text(
            'Đặt trước và thanh toán chưa mở ở bản kết nối thật này. Bạn xem được khung giờ thật của chi nhánh; '
            'chưa tạo đơn để tránh đơn không thanh toán được.',
            style: TextStyle(fontSize: 13, height: 1.4),
          ),
        ),
      ],
    ),
  );
}

class _PayFirstNotice extends StatelessWidget {
  const _PayFirstNotice();

  @override
  Widget build(BuildContext context) => const Text(
    'Sau khi đặt, bạn thanh toán trước để giữ chỗ. Quá thời gian giữ chỗ mà chưa thanh toán, đơn tự hủy.',
    style: TextStyle(
      color: AppColors.onSurfaceVariant,
      fontSize: 13,
      height: 1.4,
    ),
  );
}

class _UnknownBanner extends StatelessWidget {
  const _UnknownBanner({required this.pickup, required this.hub});
  final PickupController pickup;
  final CustomerHub hub;

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('pickup-unknown'),
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.errorContainer,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Chưa biết đơn đã được tạo chưa',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: AppColors.onErrorContainer,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Giỏ được giữ nguyên để không tạo trùng đơn. Hãy kiểm tra lại trước khi gửi tiếp.',
          style: TextStyle(color: AppColors.onErrorContainer),
        ),
        const SizedBox(height: 8),
        FilledButton(
          key: const ValueKey('pickup-recover'),
          onPressed: () async {
            await pickup.recoverSubmit();
            final order = pickup.placed;
            if (order != null && context.mounted) {
              final navigator = Navigator.of(context);
              closePickupFlow(navigator);
              await navigator.push(
                MaterialPageRoute<void>(
                  builder: (_) => PickupOrderScreen(
                    hub: hub,
                    orderId: order.id,
                    justPlaced: true,
                  ),
                ),
              );
            }
          },
          child: const Text('Kiểm tra lại'),
        ),
      ],
    ),
  );
}
