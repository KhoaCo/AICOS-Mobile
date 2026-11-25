import 'package:flutter/material.dart';

import '../../controllers/customer/customer_hub.dart';
import '../../models/customer/customer_models.dart';
import '../../repositories/customer/demo_customer_repository.dart';
import '../../theme/app_theme.dart';
import 'customer_state_views.dart';

/// Demo-only scenario panel (Barista/cashier/bank simulation, faults, latency). Kept apart from guest business buttons
/// and available only when the hub has a Demo repository — Main-API mode never shows it.
Future<void> showDemoPanel(BuildContext context, CustomerHub hub) {
  final demo = hub.demo;
  if (demo == null) return Future.value();
  return showCustomerSheet<void>(
    context,
    builder: (_) => _DemoPanel(hub: hub, demo: demo),
  );
}

class _DemoPanel extends StatelessWidget {
  const _DemoPanel({required this.hub, required this.demo});
  final CustomerHub hub;
  final DemoCustomerRepository demo;

  void _result(BuildContext context, String? error, String ok) =>
      showCustomerMessage(context, error ?? ok, error: error != null);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([hub.orders, hub.context, demo.scenario]),
    builder: (context, _) {
      final session = hub.context.session;
      final sessionId = session?.id;
      final scenario = demo.scenario;
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Bảng điều khiển Demo',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  DemoBadge(),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Giả lập Bar và thu ngân để thử luồng khách. Không có trong chế độ Backend thật.',
                style: TextStyle(
                  color: AppColors.onSurfaceVariant,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
              const _Heading('Đơn của bàn'),
              if (sessionId == null || hub.orders.orders.isEmpty)
                const Text(
                  'Chưa có đơn nào. Quét QR và đặt món trước.',
                  style: TextStyle(color: AppColors.outline),
                )
              else ...[
                for (final order in hub.orders.orders)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Text('${order.code} · ${order.status.label}'),
                        if (order.status.next != null)
                          FilledButton.tonal(
                            key: ValueKey('demo-advance-${order.id}'),
                            onPressed: () => demo.advanceOrder(order.id),
                            child: Text('→ ${order.status.next!.label}'),
                          ),
                      ],
                    ),
                  ),
                OutlinedButton(
                  key: const ValueKey('demo-advance-all'),
                  onPressed: () => demo.advanceAllOrders(sessionId),
                  child: const Text('Tiến tất cả đơn một bước'),
                ),
              ],
              const _Heading('Thu ngân & phiên'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.tonal(
                    key: const ValueKey('demo-settle'),
                    onPressed: sessionId == null
                        ? null
                        : () => _result(
                            context,
                            demo.settleAtCounter(sessionId),
                            'Thu ngân (Demo) đã thanh toán cho cả bàn tại quầy.',
                          ),
                    child: const Text('Thu ngân thanh toán tại quầy'),
                  ),
                  OutlinedButton(
                    key: const ValueKey('demo-close-session'),
                    onPressed: sessionId == null
                        ? null
                        : () => _result(
                            context,
                            demo.closeSession(sessionId),
                            'Phiên đã đóng (Demo).',
                          ),
                    child: const Text('Đóng phiên'),
                  ),
                ],
              ),
              const _Heading('Kịch bản lỗi'),
              SwitchListTile(
                key: const ValueKey('demo-offline'),
                contentPadding: EdgeInsets.zero,
                title: const Text('Mất mạng (offline)'),
                value: scenario.offline,
                onChanged: (v) => scenario.update(offline: v),
              ),
              _FaultRow(
                label: 'Lần gửi đơn kế tiếp',
                value: scenario.nextSubmit,
                keyPrefix: 'demo-submit-fault',
                onChanged: (v) => scenario.update(nextSubmit: v),
              ),
              Row(
                children: [
                  const Expanded(child: Text('Độ trễ mạng')),
                  SegmentedButton<int>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: 0, label: Text('0')),
                      ButtonSegment(value: 1000, label: Text('1s')),
                      ButtonSegment(value: 3000, label: Text('3s')),
                    ],
                    selected: {scenario.latency.inMilliseconds},
                    onSelectionChanged: (s) => scenario.update(
                      latency: Duration(milliseconds: s.first),
                    ),
                  ),
                ],
              ),
              const _Heading('Sự kiện & dữ liệu'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton(
                    key: const ValueKey('demo-promo'),
                    onPressed: demo.pushPromo,
                    child: const Text('Gửi ưu đãi chung mới'),
                  ),
                  OutlinedButton(
                    key: const ValueKey('demo-replay'),
                    onPressed: demo.replayLastEvent,
                    child: const Text('Gửi lại sự kiện cuối (kiểm tra trùng)'),
                  ),
                  OutlinedButton(
                    key: const ValueKey('demo-price'),
                    onPressed: () async {
                      demo.setProductPrice('p1', 99000);
                      await hub.catalog.load();
                      if (context.mounted) {
                        showCustomerMessage(
                          context,
                          'Đã đổi giá Phin Sữa Đá thành 99.000đ trong thực đơn; đơn cũ giữ giá lúc đặt.',
                        );
                      }
                    },
                    child: const Text(
                      'Đổi giá món Phin Sữa Đá (kiểm tra snapshot)',
                    ),
                  ),
                ],
              ),
              if (session != null &&
                  session.status != TableSessionStatus.open) ...[
                const SizedBox(height: 10),
                Text(
                  'Phiên: ${session.status.name}${session.checkoutLocked ? ' · khóa checkout' : ''}',
                  style: const TextStyle(
                    color: AppColors.outline,
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 6),
    child: Text(
      text,
      style: const TextStyle(
        color: AppColors.primary,
        fontSize: 14,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

class _FaultRow extends StatelessWidget {
  const _FaultRow({
    required this.label,
    required this.value,
    required this.keyPrefix,
    required this.onChanged,
  });
  final String label, keyPrefix;
  final DemoFault value;
  final ValueChanged<DemoFault> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(fontSize: 13)),
      Wrap(
        spacing: 8,
        children: [
          for (final (fault, text) in const [
            (DemoFault.none, 'Bình thường'),
            (DemoFault.failBeforeApply, 'Lỗi trước khi ghi'),
            (DemoFault.lostAck, 'Mất ACK (UNKNOWN)'),
          ])
            ChoiceChip(
              key: ValueKey('$keyPrefix-${fault.name}'),
              label: Text(text),
              selected: value == fault,
              onSelected: (_) => onChanged(fault),
            ),
        ],
      ),
    ],
  );
}
