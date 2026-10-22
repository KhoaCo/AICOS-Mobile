import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/table_model.dart';
import '../../theme/app_theme.dart';

enum OrderItemChangeAction { edit, cancel }

class OrderItemChangeInput {
  const OrderItemChangeInput({
    required this.itemIndex,
    required this.quantity,
    required this.note,
    required this.reason,
  });

  final int itemIndex;
  final int quantity;
  final String note;
  final String reason;
}

class OrderItemChangeSheet extends StatefulWidget {
  const OrderItemChangeSheet({
    required this.order,
    required this.action,
    super.key,
  });

  final TableOrderRound order;
  final OrderItemChangeAction action;

  @override
  State<OrderItemChangeSheet> createState() => _OrderItemChangeSheetState();
}

class _OrderItemChangeSheetState extends State<OrderItemChangeSheet> {
  final _quantityController = TextEditingController();
  final _noteController = TextEditingController();
  final _reasonController = TextEditingController();
  late final List<int> _itemIndexes = [
    for (var index = 0; index < widget.order.items.length; index++)
      if (widget.order.items[index].status != OrderItemStatus.cancelled) index,
  ];
  int? _selectedIndex;

  bool get _isEdit => widget.action == OrderItemChangeAction.edit;
  bool get _isDirect => widget.order.itemChangeMode == OrderChangeMode.direct;

  @override
  void initState() {
    super.initState();
    if (_itemIndexes.isNotEmpty) _selectItem(_itemIndexes.first);
  }

  @override
  void dispose() {
    _quantityController.dispose();
    _noteController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final actionLabel = _isEdit ? 'Sửa món' : 'Hủy món';
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16,
          14,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$actionLabel · ${widget.order.code}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              _modeMessage(widget.order.itemChangeMode),
              style: const TextStyle(
                color: AppColors.onSurfaceVariant,
                fontSize: 11,
              ),
            ),
            const SizedBox(height: 14),
            if (_itemIndexes.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(child: Text('Không còn món có thể thao tác.')),
              )
            else ...[
              DropdownButtonFormField<int>(
                initialValue: _selectedIndex,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Chọn món'),
                items: [
                  for (final index in _itemIndexes)
                    DropdownMenuItem(
                      value: index,
                      child: Text(
                        '${widget.order.items[index].name} · x${widget.order.items[index].quantity}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _selectItem(value));
                },
              ),
              if (_isEdit) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _quantityController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(labelText: 'Số lượng mới'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _noteController,
                  minLines: 2,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Ghi chú món',
                    hintText: 'Có thể để trống',
                  ),
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: _reasonController,
                minLines: 2,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: _isDirect && _isEdit
                      ? 'Lý do (không bắt buộc)'
                      : 'Lý do',
                  hintText: 'Ví dụ: Khách đổi món',
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _submit,
                  style: !_isEdit
                      ? FilledButton.styleFrom(backgroundColor: AppColors.error)
                      : null,
                  icon: Icon(
                    _isDirect ? Icons.check : Icons.send_outlined,
                    size: 18,
                  ),
                  label: Text(
                    _isDirect ? actionLabel : 'Gửi yêu cầu $actionLabel',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _selectItem(int index) {
    _selectedIndex = index;
    final item = widget.order.items[index];
    _quantityController.text = '${item.quantity}';
    _noteController.text = item.note ?? '';
  }

  void _submit() {
    final index = _selectedIndex;
    final quantity = int.tryParse(_quantityController.text) ?? 0;
    final reason = _reasonController.text.trim();
    final needsReason = !_isDirect || !_isEdit;
    if (index == null ||
        (_isEdit && (quantity < 1 || quantity > 20)) ||
        (needsReason && reason.length < 5)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Kiểm tra số lượng và nhập lý do tối thiểu 5 ký tự.'),
        ),
      );
      return;
    }
    Navigator.pop(
      context,
      OrderItemChangeInput(
        itemIndex: index,
        quantity: _isEdit ? quantity : widget.order.items[index].quantity,
        note: _isEdit ? _noteController.text.trim() : '',
        reason: reason,
      ),
    );
  }

  static String _modeMessage(OrderChangeMode mode) => switch (mode) {
    OrderChangeMode.direct =>
      'Order chưa gửi Bar. Thay đổi sẽ áp dụng trực tiếp vào mock state.',
    OrderChangeMode.requestBar => 'Order đã gửi Bar. Yêu cầu sẽ chờ Bar xử lý.',
    OrderChangeMode.requiresApproval =>
      'Bar đang pha. Yêu cầu cần Bar hoặc Quản lý duyệt.',
    OrderChangeMode.permissionOnly =>
      'Order đã hoàn thành. Yêu cầu cần quyền điều chỉnh phù hợp.',
    OrderChangeMode.locked => 'Order đã khóa và không thể thay đổi.',
  };
}
