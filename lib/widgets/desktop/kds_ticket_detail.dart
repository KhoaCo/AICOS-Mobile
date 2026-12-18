import 'package:flutter/material.dart';

import '../../desktop/desktop_kds_controller.dart';
import '../../desktop/kds_source.dart';
import '../../models/barista_ticket.dart';
import '../../models/main_cup_serving.dart';
import '../../models/main_operations.dart';
import '../barista/barista_labels_sheet.dart';
import '../barista/barista_print_preview.dart';
import '../../theme/app_theme.dart';
import 'desktop_state_views.dart';
import 'kds_ticket_tile.dart';

/// Detail of the selected ticket: lines with options/notes, who took it, and the two commands this workspace allows. The commands never
/// run from selecting a ticket or from pressing Enter on the list; finishing needs an explicit confirmation.
class KdsTicketDetail extends StatelessWidget {
  const KdsTicketDetail({required this.controller, this.onBack, super.key});

  final DesktopKdsController controller;
  final VoidCallback? onBack;

  Future<void> _confirmReady(BuildContext context) async {
    final code = controller.selected?.ticket.code ?? '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hoàn thành toàn bộ món?'),
        content: Text(
          'Phiếu $code sẽ chuyển sang Sẵn sàng để phục vụ. Thao tác này không hoàn tác trong Demo.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Chưa xong'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hoàn thành'),
          ),
        ],
      ),
    );
    if (ok == true) await controller.markReady();
  }

  @override
  Widget build(BuildContext context) {
    final ticket = controller.selected;
    if (ticket == null) {
      return const DesktopMessageView(
        icon: Icons.touch_app_outlined,
        title: 'Chọn một phiếu',
        message: 'Chi tiết món, ghi chú và thao tác pha chế hiện ở đây.',
      );
    }
    final t = ticket.ticket;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Scrollbar(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (onBack != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      key: const Key('kds-detail-back'),
                      onPressed: onBack,
                      icon: const Icon(Icons.arrow_back, size: 18),
                      label: const Text('Danh sách phiếu'),
                    ),
                  ),
                Text(
                  t.code,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${t.location}${ticket.area == null ? '' : ' · ${ticket.area}'}',
                  style: const TextStyle(color: AppColors.onSurfaceVariant),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    DesktopChip(t.label),
                    DesktopChip('${ticket.cups} món'),
                    if (ticket.pickupLabel != null)
                      DesktopChip(
                        'Đặt trước · ${ticket.pickupLabel}',
                        color: AppColors.secondaryContainer,
                        onColor: AppColors.onSecondaryContainer,
                      ),
                    DesktopChip(
                      t.mode == 'CupV1' ? 'Theo từng ly' : 'Theo toàn đơn',
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Xuống Bar: ${baristaTime(t.data['createdAtUtc'])} (giờ Việt Nam)',
                  style: const TextStyle(fontSize: 13),
                ),
                Text(
                  kdsAcceptanceLine(t),
                  style: const TextStyle(fontSize: 13),
                ),
                if (t.acceptance?['completedAtUtc'] != null)
                  Text(
                    'Hoàn thành: ${baristaTime(t.acceptance!['completedAtUtc'])}',
                    style: const TextStyle(fontSize: 13),
                  ),
                if (t.cancellationPending)
                  const _Warning(
                    'Đơn đang được xác minh hủy. Không nhận hoặc pha cho đến khi hệ thống xác nhận kết quả.',
                  ),
                if (t.hold != null)
                  const _Warning(
                    'Phiếu cần quản lý kiểm tra phục hồi. Đã khóa thao tác pha chế.',
                  ),
                const Divider(height: 24),
                for (final item in ticket.items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${item['quantity']}×',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primaryContainer,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${item['productName']}',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '${item['note'] ?? 'Không ghi chú'}',
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                if (controller.detailLoading && !ticket.hasDetail)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: LinearProgressIndicator(),
                  ),
                if (controller.cupsError != null)
                  _Warning(controller.cupsError!),
                if (controller.cups case final snapshot?) ...[
                  const Divider(height: 24),
                  const Text(
                    'Từng ly',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  if (snapshot.hold != null)
                    const _Warning(
                      'Đơn đang bị khóa phục hồi. Không cập nhật từng ly.',
                    )
                  else if (!snapshot.eligible)
                    const _Warning(
                      'Hệ thống chưa cho phép thao tác ly cho đơn này.',
                    ),
                  const SizedBox(height: 6),
                  for (final cup in snapshot.cups)
                    _CupRow(cup: cup, controller: controller),
                ],
                if (controller.supportsPrinting && ticket.hasDetail)
                  _PrintSection(controller: controller, ticket: ticket),
              ],
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: AppColors.outlineVariant)),
          ),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.end,
            children: [
              if (controller.columnOf(ticket) == KdsColumn.waiting)
                FilledButton.icon(
                  key: const Key('kds-accept'),
                  onPressed: controller.canAccept ? controller.accept : null,
                  icon: const Icon(Icons.assignment_turned_in_outlined),
                  label: const Text('Tiếp nhận đơn'),
                ),
              if (controller.columnOf(ticket) == KdsColumn.brewing)
                FilledButton.icon(
                  key: const Key('kds-ready'),
                  onPressed: controller.canFinish
                      ? () => _confirmReady(context)
                      : null,
                  icon: const Icon(Icons.done_all),
                  label: const Text('Hoàn thành toàn bộ món'),
                ),
              if (controller.columnOf(ticket) == KdsColumn.ready)
                const Text(
                  'Đã xong, chờ nhân viên phục vụ nhận.',
                  style: TextStyle(fontSize: 13, color: AppColors.tertiary),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Warning extends StatelessWidget {
  const _Warning(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 8),
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: AppColors.errorContainer,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      text,
      style: const TextStyle(fontSize: 13, color: AppColors.onErrorContainer),
    ),
  );
}

/// One cup of a cup-by-cup ticket with the command its state allows. The button stays off while anything else is in flight.
class _CupRow extends StatelessWidget {
  const _CupRow({required this.cup, required this.controller});
  final MainCup cup;
  final DesktopKdsController controller;

  @override
  Widget build(BuildContext context) {
    final todo = {'Pending', 'Brewing'}.contains(cup.preparation);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            '${cup.productName ?? 'Món'} · Ly ${cup.index}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          DesktopChip(cup.label),
          if (todo)
            FilledButton(
              key: Key('kds-cup-${cup.id}'),
              onPressed: controller.canCup
                  ? () => controller.cupAction(cup)
                  : null,
              child: Text(
                cup.preparation == 'Pending'
                    ? 'Bắt đầu pha ly'
                    : 'Hoàn thành ly',
              ),
            ),
        ],
      ),
    );
  }
}

/// Print jobs of the ticket as the Backend recorded them, and the two requests this app may make: labels and a slip reprint. The Backend's
/// print pipeline prints (and audits); this app only asks and shows the status the Backend reports. It never marks a job printed, and a
/// preview or a request never counts as paper.
class _PrintSection extends StatelessWidget {
  const _PrintSection({required this.controller, required this.ticket});
  final DesktopKdsController controller;
  final KdsTicket ticket;

  Future<void> _labels(BuildContext context) async {
    final selection = await showDialog<List<JsonObject>>(
      context: context,
      builder: (_) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460, maxHeight: 620),
          child: BaristaLabelsSheet(items: ticket.items),
        ),
      ),
    );
    if (selection != null && selection.isNotEmpty) {
      await controller.requestLabels(selection);
    }
  }

  Future<void> _reprint(BuildContext context, JsonObject job) async {
    final unknown = job['status'] == 'UNKNOWN';
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('In lại phiếu pha chế?'),
        content: Text(
          unknown
              ? 'Kết quả in trước chưa xác minh. Kiểm tra máy in trước; thao tác này có thể tạo thêm một bản đã in. Bạn xác nhận đã kiểm tra?'
              : 'Tạo một lần in lại mới; hệ thống ghi nhận người yêu cầu.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            key: const Key('kds-reprint-confirm'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );
    if (ok == true) await controller.reprintSlip(job);
  }

  Future<void> _preview(BuildContext context, JsonObject job) async {
    final preview = await controller.previewJob(job);
    if (preview != null && context.mounted) {
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => BaristaPrintPreview(preview: preview),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final jobs = ticket.printJobs;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(height: 24),
        const Text(
          'In phiếu và tem',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        const Text(
          'Hệ thống in; ứng dụng chỉ gửi lệnh và hiện trạng thái hệ thống báo. Gửi lệnh hay xem trước không có nghĩa là giấy đã ra.',
          style: TextStyle(fontSize: 12, color: AppColors.outline),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            key: const Key('kds-labels'),
            onPressed: controller.canPrint && ticket.items.isNotEmpty
                ? () => _labels(context)
                : null,
            icon: const Icon(Icons.label_outline),
            label: const Text('In tem dán ly'),
          ),
        ),
        const SizedBox(height: 8),
        if (jobs.isEmpty)
          const Text(
            'Chưa có lệnh in nào cho phiếu này.',
            style: TextStyle(color: AppColors.onSurfaceVariant),
          ),
        for (final (i, job) in jobs.indexed)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  job['kind'] == 'SLIP' ? 'Phiếu pha chế' : 'Tem dán ly',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  printStatusLabel(job['status']),
                  key: Key('kds-job-status-$i'),
                  style: const TextStyle(fontSize: 13),
                ),
                if (job['testOutput'] == true)
                  const Text(
                    'KẾT QUẢ MOCK KIỂM THỬ',
                    style: TextStyle(fontSize: 12, color: AppColors.error),
                  ),
                if (job['errorCode'] == 'printer_not_configured')
                  const Text(
                    'Chưa cấu hình máy in quầy Bar.',
                    style: TextStyle(fontSize: 12, color: AppColors.error),
                  ),
                Text(
                  'Yêu cầu: ${baristaTime(job['createdAtUtc'])}${job['printedAtUtc'] == null ? '' : ' · xác nhận in: ${baristaTime(job['printedAtUtc'])}'}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    TextButton(
                      key: Key('kds-job-preview-$i'),
                      onPressed: () => _preview(context, job),
                      child: const Text('Xem trước'),
                    ),
                    if (job['kind'] == 'SLIP')
                      TextButton(
                        key: Key('kds-job-reprint-$i'),
                        onPressed:
                            controller.canPrint &&
                                !{'QUEUED', 'PRINTING'}.contains(job['status'])
                            ? () => _reprint(context, job)
                            : null,
                        child: const Text('In lại phiếu'),
                      ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}
