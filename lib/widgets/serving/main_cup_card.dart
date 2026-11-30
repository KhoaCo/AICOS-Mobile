import 'package:flutter/material.dart';

import '../../models/main_cup_serving.dart';
import '../../models/main_identity.dart';

class MainCupCard extends StatelessWidget {
  const MainCupCard({
    required this.cup,
    required this.user,
    required this.snapshot,
    required this.disabled,
    required this.onAction,
    super.key,
  });
  final MainCup cup;
  final MainIdentity user;
  final MainCupSnapshot snapshot;
  final bool disabled;
  final ValueChanged<String> onAction;

  @override
  Widget build(BuildContext context) {
    final own = cup.owner == user.id;
    final overdue = cup.overdue(snapshot.serverTime);
    final blocked =
        disabled ||
        cup.transferPending ||
        snapshot.hold != null ||
        overdue ||
        !snapshot.eligible ||
        !{
          'Waiting',
          'Available',
          'Reserved',
          'Carrying',
          'Served',
        }.contains(cup.service);
    final actions = <String, String>{
      if (user.canPrepare &&
          cup.service == 'Waiting' &&
          cup.preparation == 'Pending')
        'start': 'Bắt đầu pha',
      if (user.canPrepare &&
          cup.service == 'Waiting' &&
          cup.preparation == 'Brewing')
        'ready': 'Pha xong',
      if (user.canOperateCounter && snapshot.leaseApproved) ...{
        if (cup.service == 'Available') 'claim': 'Nhận ly',
        if (own && cup.service == 'Reserved') ...{
          'pickup': 'Đã lấy tại Bar',
          'release': 'Trả quyền nhận',
          'renew': 'Gia hạn',
        },
        if (own && cup.service == 'Carrying') ...{
          'serve': 'Đã giao khách',
          // The lease is short on purpose and only renewed by hand, also while the cup is on its way.
          'renew': 'Gia hạn',
        },
      },
    };
    final left = cup.secondsLeft(snapshot.serverTime);
    final manage =
        user.isManager &&
        cup.needsManager(snapshot.serverTime) &&
        !disabled &&
        !cup.transferPending &&
        snapshot.hold == null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Ly ${cup.index} · ${cup.label}'),
            if (cup.productName != null) Text(cup.productName!),
            if (cup.destinationTable != null)
              Text('Giao tại bàn: ${cup.destinationTable}'),
            if (cup.transferPending)
              const Text('Đang chuyển món. Chờ xác nhận bàn đích.'),
            if (cup.owner != null)
              Text(
                own
                    ? 'Người nhận: ${user.fullName}'
                    : 'Người nhận: ${snapshot.ownerNames[cup.owner] ?? cup.owner}',
              ),
            if (left != null && own)
              Text(
                left <= 60
                    ? 'Sắp hết hạn: còn $left giây. Gia hạn nếu vẫn đang giữ ly.'
                    : 'Còn ${left ~/ 60} phút ${left % 60} giây để giữ ly.',
                key: const ValueKey('cup-lease-left'),
              ),
            if (overdue)
              Text(
                user.isManager
                    ? 'Quá hạn xác minh. Giữ nguyên người nhận, hãy xác minh thực tế rồi xử lý.'
                    : 'Quá hạn xác minh. Giữ nguyên người nhận, liên hệ quản lý.',
              ),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final action in actions.entries)
                  if (action.key == 'renew' &&
                      left != null &&
                      left > 0 &&
                      left <= 60)
                    FilledButton(
                      onPressed: blocked ? null : () => onAction(action.key),
                      child: Text(action.value),
                    )
                  else
                    OutlinedButton(
                      onPressed: blocked ? null : () => onAction(action.key),
                      child: Text(action.value),
                    ),
                if (manage)
                  FilledButton.tonal(
                    key: const ValueKey('cup-manage'),
                    onPressed: () => onAction('manage'),
                    child: const Text('Xử lý ly quá hạn'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
