import 'package:flutter/material.dart';

import '../../models/home_dashboard_data.dart';
import '../../theme/app_theme.dart';

class SupportRequestsSection extends StatelessWidget {
  const SupportRequestsSection({
    required this.requests,
    required this.onAccept,
    required this.onChangeTable,
    super.key,
  });

  final List<SupportRequest> requests;
  final ValueChanged<int> onAccept;
  final ValueChanged<SupportRequest> onChangeTable;

  @override
  Widget build(BuildContext context) {
    final pendingCount = requests
        .where((request) => request.status == SupportRequestStatus.pending)
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const CircleAvatar(radius: 4, backgroundColor: AppColors.error),
            const SizedBox(width: 7),
            const Expanded(child: _Title()),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.errorContainer,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '$pendingCount',
                style: const TextStyle(
                  color: AppColors.error,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...List.generate(requests.length, (index) {
          final request = requests[index];
          return Padding(
            padding: EdgeInsets.only(
              bottom: index == requests.length - 1 ? 0 : 8,
            ),
            child: _RequestCard(
              request: request,
              onPressed: request.type == SupportRequestType.service
                  ? () => onAccept(index)
                  : () => onChangeTable(request),
            ),
          );
        }),
      ],
    );
  }
}

class _Title extends StatelessWidget {
  const _Title();
  @override
  Widget build(BuildContext context) => const Text(
    'Cần xử lý ngay',
    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
  );
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.request, required this.onPressed});
  final SupportRequest request;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final accepted = request.status == SupportRequestStatus.accepted;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.outlineVariant.withValues(alpha: .6),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 7,
                  runSpacing: 3,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: .1),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        request.tableCode,
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontFamily: 'SpaceGrotesk',
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      request.title,
                      style: const TextStyle(
                        color: AppColors.secondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '· ${request.timeLabel}',
                      style: const TextStyle(
                        color: AppColors.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  request.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            height: 38,
            child: FilledButton(
              onPressed: accepted ? null : onPressed,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
              child: Text(
                accepted
                    ? 'Đã tiếp nhận'
                    : request.type == SupportRequestType.service
                    ? 'Tiếp nhận'
                    : 'Xử lý đổi bàn',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
