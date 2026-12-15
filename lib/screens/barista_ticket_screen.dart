import 'dart:math';

import 'package:flutter/material.dart';

import '../models/authentication_models.dart';
import '../models/barista_ticket.dart';
import '../models/main_cup_serving.dart';
import '../models/main_operations.dart';
import '../repositories/main_barista_repository.dart';
import '../repositories/main_cup_serving_repository.dart';
import '../repositories/main_operations_repository.dart';
import '../services/main_backend_client.dart';
import '../widgets/barista/barista_labels_sheet.dart';
import '../widgets/barista/barista_print_preview.dart';
import '../widgets/serving/operational_refresh_scope.dart';

class BaristaTicketScreen extends StatefulWidget {
  const BaristaTicketScreen({
    required this.operations,
    required this.ticketId,
    this.area,
    super.key,
  });
  final MainOperationsRepository operations;
  final String ticketId;
  final String? area;
  @override
  State<BaristaTicketScreen> createState() => _TicketState();
}

class _TicketState extends State<BaristaTicketScreen> {
  late final repo = BaristaTicketRepository(widget.operations, widget.ticketId);
  late final cupsApi = MainCupServingRepository(widget.operations.identity);
  MainCupSnapshot? cups;
  MainCupIntent? _cupIntent;
  bool _busy = false;
  String? _cupError;
  bool get disabled =>
      _busy ||
      repo.loading ||
      repo.sending ||
      repo.uncertain ||
      repo.error != null ||
      repo.ticket?.cancellationPending == true ||
      _cupIntent != null;
  @override
  void initState() {
    super.initState();
    repo.addListener(_changed);
    _refresh();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    repo.removeListener(_changed);
    repo.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      await repo.refresh();
      if (repo.ticket?.mode == 'CupV1') {
        try {
          cups = await cupsApi.load(repo.ticket!.orderId);
          _cupError = null;
        } catch (_) {
          _cupError =
              'Chưa tải được trạng thái từng ly. Không cập nhật theo toàn đơn.';
        }
      }
      _changed();
    } on SessionExpiredException {
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
      }
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } on SessionExpiredException {
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Thao tác chưa hoàn tất. Tải lại trạng thái trước khi tiếp tục.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        await _refresh();
      }
    }
  }

  Future<void> _labels() async {
    final selection = await showModalBottomSheet<List<JsonObject>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SizedBox(
        height: MediaQuery.sizeOf(context).height * .8,
        child: BaristaLabelsSheet(items: jsonObjects(repo.detail!['items'])),
      ),
    );
    if (selection != null && selection.isNotEmpty && mounted) {
      await _run(() => repo.command('labels', {'items': selection}));
    }
  }

  Future<void> _reprint(JsonObject job) async {
    final unknown = job['status'] == 'UNKNOWN';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('In lại phiếu pha chế?'),
        content: Text(
          unknown
              ? 'Kết quả in trước chưa xác minh. Kiểm tra máy in trước; thao tác này có thể tạo thêm một bản đã in. Bạn xác nhận đã kiểm tra?'
              : 'Tạo một lần in lại mới; hệ thống ghi nhận người yêu cầu.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await _run(
        () => repo.command('reprint-slip', {
          'reprintOf': job['id'],
          'confirmUnknownRisk': unknown,
        }),
      );
    }
  }

  Future<void> _cupAction(MainCup cup, String action) async {
    _cupIntent = MainCupIntent(
      cup,
      action,
      '${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 30)}',
      actorId: widget.operations.identity.user!.id,
    );
    await _retryCup();
  }

  Future<void> _retryCup() => _run(() async {
    try {
      await cupsApi.execute(_cupIntent!);
      _cupIntent = null;
    } on MainBackendException catch (e) {
      if ({400, 401, 403, 404, 409, 422}.contains(e.statusCode)) {
        _cupIntent = null;
      }
      rethrow;
    }
  });
  @override
  Widget build(BuildContext context) {
    final ticket = repo.ticket;
    final area = repo.detail?['areaName'] as String?;
    final acceptance = ticket?.acceptance;
    final slip = repo.jobs.where((j) => j['kind'] == 'SLIP').firstOrNull;
    return Scaffold(
      appBar: AppBar(title: const Text('Chi tiết đơn pha chế')),
      body: OperationalRefreshScope(
        enabled: () => !disabled,
        onRefresh: _refresh,
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              if (repo.loading || repo.sending || _busy)
                const LinearProgressIndicator(),
              if (repo.error != null)
                Text(
                  repo.error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              TextButton.icon(
                onPressed: _busy ? null : _refresh,
                icon: const Icon(Icons.refresh),
                label: const Text('Tải lại trạng thái'),
              ),
              if (repo.uncertain)
                OutlinedButton(
                  onPressed: repo.sending ? null : () => _run(repo.retry),
                  child: const Text('Gửi lại đúng yêu cầu cũ'),
                ),
              if (ticket != null) ...[
                Text(
                  ticket.code,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                Text('${ticket.location}${area == null ? '' : ' · $area'}'),
                Text(
                  'Đặt lúc: ${baristaTime(repo.detail?['orderedAtUtc'])} (giờ Việt Nam)',
                ),
                Text('Xuống Bar: ${baristaTime(ticket.data['createdAtUtc'])}'),
                Text(
                  ticket.label,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (ticket.cancellationPending)
                  const Text(
                    'Đơn đang được xác minh hủy. Không nhận, pha hoặc in phiếu cho đến khi hệ thống xác nhận kết quả.',
                  ),
                if (ticket.hold != null)
                  const Text(
                    'Phiếu cần quản lý kiểm tra phục hồi. Đã khóa pha chế và in.',
                  ),
                if (acceptance != null) ...[
                  Text(
                    'Tiếp nhận: ${acceptance['acceptedName']} · ${baristaTime(acceptance['acceptedAtUtc'])}',
                  ),
                  if (acceptance['completedAtUtc'] != null)
                    Text(
                      'Hoàn thành: ${baristaTime(acceptance['completedAtUtc'])} · ${repo.completedName ?? 'Chưa xác minh tên nhân viên'}',
                    ),
                  if (acceptance['completedAtUtc'] != null)
                    Text(
                      'Thời gian xử lý: ${DateTime.parse(acceptance['completedAtUtc'] as String).difference(DateTime.parse(acceptance['acceptedAtUtc'] as String)).inSeconds} giây',
                    ),
                ],
                for (final item in jsonObjects(repo.detail!['items']))
                  Card(
                    child: ListTile(
                      title: Text(
                        '${item['quantity']} × ${item['productName']}',
                      ),
                      subtitle: Text('${item['note'] ?? 'Không ghi chú'}'),
                    ),
                  ),
                if (ticket.hold == null &&
                    acceptance == null &&
                    {'Pending', 'Brewing'}.contains(ticket.status))
                  FilledButton.icon(
                    onPressed: disabled
                        ? null
                        : () => _run(
                            () => repo.command('accept', {
                              'expectedStatus': ticket.status,
                              'expectedRemakeCount': ticket.cycle,
                            }),
                          ),
                    icon: const Icon(Icons.assignment_turned_in_outlined),
                    label: const Text('TIẾP NHẬN ĐƠN'),
                  ),
                if (acceptance != null && ticket.hold == null) ...[
                  OutlinedButton.icon(
                    onPressed: disabled ? null : _labels,
                    icon: const Icon(Icons.label_outline),
                    label: const Text('IN TEM DÁN LY'),
                  ),
                  if (slip != null)
                    OutlinedButton(
                      onPressed:
                          disabled ||
                              {'QUEUED', 'PRINTING'}.contains(slip['status'])
                          ? null
                          : () => _reprint(slip),
                      child: const Text('In lại phiếu pha chế'),
                    ),
                  if (ticket.mode == 'WholeOrder' && ticket.status == 'Brewing')
                    FilledButton(
                      onPressed: disabled
                          ? null
                          : () => _run(
                              () => widget.operations.updateKitchen(
                                ticket.id,
                                'ReadyForPickup',
                                expectedStatus: ticket.status,
                                expectedRemakeCount: ticket.cycle,
                              ),
                            ),
                      child: const Text('Hoàn thành toàn bộ món trong phiếu'),
                    ),
                  if (ticket.mode == 'WholeOrder')
                    const Text(
                      'Phiếu theo đơn: Hệ thống chưa hỗ trợ hoàn thành riêng từng món của loại phiếu này.',
                    ),
                  if (_cupError != null) Text(_cupError!),
                  if (_cupIntent != null)
                    OutlinedButton(
                      onPressed: _busy ? null : _retryCup,
                      child: const Text('Gửi lại thao tác ly cũ'),
                    ),
                  if (cups != null)
                    for (final cup in cups!.cups)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${cup.productName ?? 'Món'} · Ly ${cup.index}',
                              ),
                              Text(cup.label),
                              if (cup.data['readyAtUtc'] != null)
                                Text(
                                  'Xong: ${baristaTime(cup.data['readyAtUtc'])}',
                                ),
                              if ({
                                'Pending',
                                'Brewing',
                              }.contains(cup.preparation))
                                FilledButton(
                                  onPressed:
                                      disabled ||
                                          cups!.hold != null ||
                                          !cups!.eligible
                                      ? null
                                      : () => _cupAction(
                                          cup,
                                          cup.preparation == 'Pending'
                                              ? 'start'
                                              : 'ready',
                                        ),
                                  child: Text(
                                    cup.preparation == 'Pending'
                                        ? 'Bắt đầu pha ly'
                                        : 'Hoàn thành ly',
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                ],
                for (final job in repo.jobs)
                  Card(
                    child: ListTile(
                      title: Text(
                        job['kind'] == 'SLIP' ? 'Phiếu pha chế' : 'Tem dán ly',
                      ),
                      subtitle: Text(
                        '${printStatusLabel(job['status'])}${job['testOutput'] == true ? '\nKẾT QUẢ MOCK KIỂM THỬ' : ''}${job['errorCode'] == 'printer_not_configured' ? '\nChưa cấu hình máy in quầy Bar.' : ''}\nYêu cầu: ${baristaTime(job['createdAtUtc'])}${job['printedAtUtc'] == null ? '' : '\nXác nhận in: ${baristaTime(job['printedAtUtc'])}'}',
                      ),
                      trailing: const Icon(Icons.visibility_outlined),
                      onTap: () => _run(() async {
                        final preview = await repo.preview(job['id'] as String);
                        if (context.mounted) {
                          await Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  BaristaPrintPreview(preview: preview),
                            ),
                          );
                        }
                      }),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
