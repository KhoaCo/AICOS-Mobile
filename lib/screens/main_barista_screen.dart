import 'package:flutter/material.dart';

import '../models/authentication_models.dart';
import '../models/barista_ticket.dart';
import '../models/main_operations.dart';
import '../repositories/main_barista_repository.dart';
import '../repositories/main_operations_repository.dart';
import '../widgets/barista/barista_summary_panel.dart';
import '../widgets/barista/barista_ticket_card.dart';
import '../widgets/home/home_header.dart';
import '../widgets/serving/operational_refresh_scope.dart';
import 'barista_ticket_screen.dart';
import 'main_backend_account_screen.dart';

class MainBaristaScreen extends StatefulWidget {
  const MainBaristaScreen({
    required this.operations,
    this.initialIndex = 0,
    super.key,
  });
  final MainOperationsRepository operations;
  final int initialIndex;
  @override
  State<MainBaristaScreen> createState() => _BaristaState();
}

class _BaristaState extends State<MainBaristaScreen> {
  MainBaristaRepository? repo;
  List<MainTableArea> areas = [];
  String branch = 'Đang xác minh chi nhánh';
  String? error;
  String? areaError;
  int tab = 0;
  @override
  void initState() {
    super.initState();
    tab = widget.initialIndex;
    _initialize();
  }

  @override
  void dispose() {
    repo?.removeListener(_changed);
    repo?.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _initialize() async {
    try {
      final user = await widget.operations.identity.currentUser();
      if (!user.canPrepare || user.branchId == null) {
        throw const AuthenticationException(
          'Chưa có quyền pha chế hoặc chi nhánh.',
        );
      }
      final data = await widget.operations.branch(user.branchId!);
      if (!mounted) return;
      branch = data['name'] as String;
      await _loadAreas(user.branchId!);
      repo ??= MainBaristaRepository(widget.operations, user.branchId!)
        ..addListener(_changed);
      repo!.history = tab == 3;
      error = null;
      await repo!.load();
      _changed();
    } on SessionExpiredException {
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error =
              'Không tải được chi nhánh/khu vực. Kiểm tra kết nối rồi thử lại.',
        );
      }
    }
  }

  Future<void> _loadAreas(String branchId) async {
    try {
      areas = await widget.operations.floorPlan(branchId);
      areaError = null;
    } on SessionExpiredException {
      rethrow;
    } catch (_) {
      areas = [];
      areaError =
          'Chưa tải được khu vực/bàn. Các phiếu pha chế vẫn sử dụng được.';
    }
  }

  Future<void> _refresh() async {
    try {
      if (repo == null) {
        await _initialize();
      } else {
        await repo!.load();
        if (tab == 2) {
          await _loadAreas(repo!.branchId);
          _changed();
        }
      }
    } on SessionExpiredException {
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
      }
    }
  }

  Future<void> _select(int index) async {
    if (repo?.loading == true) return;
    setState(() => tab = index);
    if (repo != null) {
      repo!.history = index == 3;
      repo!.table = null;
      repo!.status = 'All';
      await _refresh();
    }
  }

  String? _area(BaristaTicket t) {
    for (final a in areas) {
      if (a.tables.any((table) => table.code == t.data['tableNumber'])) {
        return a.name;
      }
    }
    return null;
  }

  Future<void> _open(BaristaTicket ticket) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => BaristaTicketScreen(
          operations: widget.operations,
          ticketId: ticket.id,
          area: _area(ticket),
        ),
      ),
    );
    if (mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final state = repo;
    final user = widget.operations.identity.user;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            HomeHeader(
              branchLabel: branch,
              roleLabel: 'Nhân viên pha chế',
              staffName: user?.fullName,
              showDemoShift: false,
              notificationCount: state?.summary['waiting'] as int? ?? 0,
              onNotifications: () async {
                await _select(1);
                if (repo != null) {
                  repo!.status = 'Waiting';
                  await _refresh();
                }
              },
              onProfile: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => MainBackendAccountScreen(
                    identity: widget.operations.identity,
                  ),
                ),
              ),
            ),
            Expanded(
              child: OperationalRefreshScope(
                enabled: () => repo?.loading == false,
                onRefresh: _refresh,
                child: RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (state?.loading == true)
                        const LinearProgressIndicator(),
                      if (error != null || state?.error != null) ...[
                        Text(
                          error ?? state!.error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                        FilledButton(
                          onPressed: state?.loading == true ? null : _refresh,
                          child: const Text('Thử lại'),
                        ),
                      ],
                      if (state != null && (tab == 0 || tab == 4)) ...[
                        if (state.metricsError != null)
                          Text(state.metricsError!),
                        Text(
                          tab == 0
                              ? 'Quầy pha chế'
                              : 'Thống kê pha chế hôm nay',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const Text(
                          'Thời gian theo Việt Nam · Số liệu từ Kitchen',
                        ),
                        BaristaSummaryPanel(summary: state.summary),
                      ],
                      if (tab == 0) ...[
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final entry in {
                              1: 'Đơn pha chế',
                              2: 'Sơ đồ bàn',
                              3: 'Lịch sử đơn',
                              4: 'Thống kê',
                            }.entries)
                              ActionChip(
                                label: Text(entry.value),
                                onPressed: () => _select(entry.key),
                              ),
                          ],
                        ),
                        const Text('Đơn mới đang chờ tiếp nhận'),
                        if (state != null)
                          for (final t
                              in state.tickets
                                  .where((t) => t.acceptance == null)
                                  .take(5))
                            BaristaTicketCard(
                              ticket: t,
                              area: _area(t),
                              onTap: () => _open(t),
                            ),
                      ],
                      if (state != null && (tab == 1 || tab == 3)) ...[
                        if (tab == 1)
                          Wrap(
                            spacing: 6,
                            children: [
                              for (final filter in {
                                'All': 'Tất cả',
                                'Waiting': 'Chờ tiếp nhận',
                                'Brewing': 'Đang pha chế',
                                'ReadyForPickup': 'Sẵn sàng',
                              }.entries)
                                ChoiceChip(
                                  label: Text(filter.value),
                                  selected: state.status == filter.key,
                                  onSelected: state.loading
                                      ? null
                                      : (_) async {
                                          state.status = filter.key;
                                          await _refresh();
                                        },
                                ),
                            ],
                          ),
                        if (state.table != null)
                          Text('Phiếu tại bàn ${state.table}'),
                        if (state.tickets.isEmpty && !state.loading)
                          const Padding(
                            padding: EdgeInsets.all(24),
                            child: Text('Không có phiếu phù hợp.'),
                          ),
                        for (final ticket in state.tickets)
                          BaristaTicketCard(
                            ticket: ticket,
                            area: _area(ticket),
                            onTap: () => _open(ticket),
                          ),
                        if (state.hasMore)
                          OutlinedButton(
                            onPressed: state.loading
                                ? null
                                : () => state.load(append: true),
                            child: const Text('Xem thêm'),
                          ),
                      ],
                      if (tab == 2) ...[
                        if (areaError != null) Text(areaError!),
                        const Text(
                          'Chỉ xem thông tin bàn. Không tạo đơn, chuyển bàn, thu tiền hoặc đóng phiên.',
                        ),
                        for (final area in areas) ...[
                          Text(
                            area.name,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          for (final table in area.tables)
                            Card(
                              child: ListTile(
                                leading: const Icon(
                                  Icons.table_restaurant_outlined,
                                ),
                                title: Text('Bàn ${table.code}'),
                                subtitle: Text(
                                  '${table.statusLabel}\n${_tableCounts(table.code)}',
                                ),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: state == null || state.loading
                                    ? null
                                    : () async {
                                        setState(() => tab = 1);
                                        state.history = false;
                                        state.table = table.code;
                                        state.status = 'All';
                                        await _refresh();
                                      },
                              ),
                            ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: _select,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            label: 'Trang chủ',
          ),
          NavigationDestination(
            icon: Icon(Icons.local_cafe_outlined),
            label: 'Đơn pha chế',
          ),
          NavigationDestination(
            icon: Icon(Icons.table_restaurant_outlined),
            label: 'Bàn',
          ),
          NavigationDestination(icon: Icon(Icons.history), label: 'Lịch sử'),
          NavigationDestination(icon: Icon(Icons.bar_chart), label: 'Thống kê'),
        ],
      ),
    );
  }

  String _tableCounts(String code) {
    if (repo?.metricsError != null) return 'Chưa xác minh số phiếu pha chế';
    final counts =
        repo?.tableCounts.where((c) => c['tableNumber'] == code).toList() ?? [];
    int orders(String status) => counts
        .where((c) => c['status'] == status)
        .fold(0, (n, c) => n + (c['orders'] as int));
    final ready = counts
        .where((c) => c['status'] == 'ReadyForPickup')
        .fold(0, (n, c) => n + (c['cups'] as int));
    return 'Chờ: ${orders('Pending')} · Đang pha: ${orders('Brewing')} · Sẵn sàng: $ready món';
  }
}
