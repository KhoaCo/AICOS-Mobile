import 'package:flutter/material.dart';

import '../../models/table_model.dart';
import '../../models/table_operation.dart';
import '../../theme/app_theme.dart';

class SplitBillSheet extends StatefulWidget {
  const SplitBillSheet({required this.table, super.key});

  final TableModel table;

  @override
  State<SplitBillSheet> createState() => _SplitBillSheetState();
}

class _SplitBillSheetState extends State<SplitBillSheet> {
  late final List<_SplitCandidate> _candidates = _buildCandidates();

  int get _selectedAmount => _candidates.fold(
    0,
    (total, candidate) =>
        total + candidate.selectedQuantity * candidate.item.unitPrice,
  );

  bool get _canSubmit =>
      _selectedAmount > 0 && _selectedAmount < widget.table.unpaidAmount;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          10,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Center(child: _SheetHandle()),
            const SizedBox(height: 14),
            Text(
              'Tách bill bàn ${widget.table.code}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            const Text(
              'Chọn số lượng món cần đưa sang bill mới. Đây là bản nháp, chưa thay đổi bill hiện tại.',
              style: TextStyle(color: AppColors.onSurfaceVariant, fontSize: 11),
            ),
            const SizedBox(height: 12),
            if (_candidates.isEmpty)
              const _SplitEmptyState()
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _candidates.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, index) => _CandidateTile(
                    candidate: _candidates[index],
                    onChanged: (quantity) => setState(
                      () => _candidates[index].selectedQuantity = quantity,
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 12),
            _SplitSummary(
              selectedAmount: _selectedAmount,
              remainingAmount: widget.table.unpaidAmount - _selectedAmount,
            ),
            if (_selectedAmount > 0 && !_canSubmit) ...[
              const SizedBox(height: 6),
              const Text(
                'Bill gốc phải còn ít nhất một món hoặc một đơn vị chưa thanh toán.',
                style: TextStyle(color: AppColors.error, fontSize: 9),
              ),
            ],
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _canSubmit ? _submit : null,
                icon: const Icon(Icons.call_split, size: 18),
                label: const Text('Lưu bản nháp tách bill'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<_SplitCandidate> _buildCandidates() {
    final result = <_SplitCandidate>[];
    for (final order in widget.table.orders) {
      if (order.bill?.paymentStatus != PaymentStatus.unpaid) continue;
      for (var index = 0; index < order.items.length; index++) {
        result.add(
          _SplitCandidate(
            orderCode: order.code,
            itemIndex: index,
            item: order.items[index],
          ),
        );
      }
    }
    return result;
  }

  void _submit() {
    final lines = [
      for (final candidate in _candidates)
        if (candidate.selectedQuantity > 0)
          SplitBillLine(
            orderCode: candidate.orderCode,
            itemIndex: candidate.itemIndex,
            itemName: candidate.item.name,
            quantity: candidate.selectedQuantity,
            unitPrice: candidate.item.unitPrice,
          ),
    ];
    Navigator.pop(context, lines);
  }
}

class _SplitCandidate {
  _SplitCandidate({
    required this.orderCode,
    required this.itemIndex,
    required this.item,
  });

  final String orderCode;
  final int itemIndex;
  final OrderItem item;
  int selectedQuantity = 0;
}

class _CandidateTile extends StatelessWidget {
  const _CandidateTile({required this.candidate, required this.onChanged});

  final _SplitCandidate candidate;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  candidate.item.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${candidate.orderCode} · ${_money(candidate.item.unitPrice)}/món',
                  style: const TextStyle(
                    color: AppColors.onSurfaceVariant,
                    fontSize: 9,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: candidate.selectedQuantity > 0
                ? () => onChanged(candidate.selectedQuantity - 1)
                : null,
            icon: const Icon(Icons.remove_circle_outline, size: 20),
          ),
          SizedBox(
            width: 18,
            child: Text(
              '${candidate.selectedQuantity}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'SpaceGrotesk',
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: candidate.selectedQuantity < candidate.item.quantity
                ? () => onChanged(candidate.selectedQuantity + 1)
                : null,
            icon: const Icon(Icons.add_circle_outline, size: 20),
          ),
        ],
      ),
    );
  }
}

class _SplitSummary extends StatelessWidget {
  const _SplitSummary({
    required this.selectedAmount,
    required this.remainingAmount,
  });

  final int selectedAmount;
  final int remainingAmount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: AppColors.primaryFixed.withValues(alpha: .45),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: _Amount(label: 'Bill mới', value: selectedAmount),
          ),
          Container(width: 1, height: 30, color: AppColors.outlineVariant),
          Expanded(
            child: _Amount(label: 'Bill còn lại', value: remainingAmount),
          ),
        ],
      ),
    );
  }
}

class _Amount extends StatelessWidget {
  const _Amount({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(label, style: const TextStyle(fontSize: 9)),
      Text(
        _money(value),
        style: const TextStyle(
          color: AppColors.primary,
          fontFamily: 'SpaceGrotesk',
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    ],
  );
}

class _SplitEmptyState extends StatelessWidget {
  const _SplitEmptyState();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 18),
    child: Center(
      child: Text(
        'Không có món thuộc bill chưa thanh toán để tách.',
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.onSurfaceVariant, fontSize: 11),
      ),
    ),
  );
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) => Container(
    width: 38,
    height: 4,
    decoration: BoxDecoration(
      color: AppColors.outlineVariant,
      borderRadius: BorderRadius.circular(99),
    ),
  );
}

String _money(int value) =>
    '${value.toString().replaceAllMapped(RegExp(r'(?=(\d{3})+(?!\d))'), (_) => '.')}đ';
