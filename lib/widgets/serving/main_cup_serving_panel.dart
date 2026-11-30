import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../models/authentication_models.dart';
import '../../models/main_cup_serving.dart';
import '../../repositories/main_cup_serving_repository.dart';
import '../../services/main_backend_client.dart';
import 'main_cup_card.dart';
import 'main_cup_filters.dart';
import 'main_cup_resolution_sheet.dart';

class MainCupServingPanel extends StatefulWidget {
  const MainCupServingPanel({
    required this.orderId,
    required this.repository,
    super.key,
  });
  final String orderId;
  final MainCupServingRepository repository;
  @override
  State<MainCupServingPanel> createState() => _MainCupServingPanelState();
}

class _MainCupServingPanelState extends State<MainCupServingPanel>
    with WidgetsBindingObserver {
  MainCupSnapshot? _snapshot;
  MainCupIntent? _pending;
  String? _error;
  String? _actionError;
  MainCupFilter _filter = MainCupFilter.all;
  bool _busy = false;
  Timer? _timer;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!_busy &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        _load();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final data = await widget.repository.load(widget.orderId);
      if (mounted) {
        setState(() {
          _snapshot = data;
          _error = null;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is AuthenticationException
              ? error.message
              : 'Không tải được trạng thái từng ly.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _newKey() {
    final random = Random.secure();
    return List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  Future<void> _act(MainCup cup, String action) async {
    if (_busy || _pending != null) return;
    final actor = widget.repository.identity.user?.id;
    if (actor == null) return;
    if (action == 'manage') {
      // Manager only: a reason and evidence are mandatory and travel with the same key on every retry.
      if (widget.repository.identity.user?.isManager != true) return;
      final resolution = await showModalBottomSheet<CupResolution>(
        context: context,
        isScrollControlled: true,
        builder: (_) => MainCupResolutionSheet(cupLabel: 'ly ${cup.index}'),
      );
      if (resolution == null || !mounted) return;
      _pending = MainCupIntent(
        cup,
        resolution.action,
        _newKey(),
        actorId: actor,
        reason: resolution.reason,
        evidence: resolution.evidence,
      );
      await _send();
      return;
    }
    if ({'pickup', 'serve', 'release'}.contains(action)) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Xác nhận thực tế'),
          content: Text(switch (action) {
            'pickup' => 'Bạn đã lấy đúng ly này tại quầy Bar?',
            'serve' => 'Bạn đã giao đúng ly này cho khách?',
            _ => 'Ly vẫn ở tại quầy Bar và bạn chưa mang đi?',
          }),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Quay lại'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Xác nhận'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    _pending = MainCupIntent(cup, action, _newKey(), actorId: actor);
    await _send();
  }

  Future<void> _send() async {
    if (_busy || _pending == null) return;
    setState(() => _busy = true);
    try {
      await widget.repository.execute(_pending!);
      _pending = null;
      _actionError = null;
    } catch (error) {
      // Definitive rejection can be re-read; unknown delivery keeps the exact key/payload.
      if (error is MainBackendException &&
          {400, 403, 404, 409, 422}.contains(error.statusCode)) {
        _pending = null;
      }
      if (mounted) {
        setState(
          () => _actionError =
              error is MainBackendException && error.statusCode == 409
              ? 'Ly đã thay đổi hoặc có nhân viên khác nhận. Đã yêu cầu tải lại trạng thái; hãy kiểm tra trước khi thao tác tiếp.'
              : error is AuthenticationException
              ? error.message
              : 'Chưa xác minh được kết quả. Thử lại cùng yêu cầu.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (_pending == null && mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.repository.identity.user;
    final snapshot = _snapshot;
    final visibleCups =
        snapshot?.cups
            .where((cup) => _filter.matches(cup, user?.id))
            .toList() ??
        <MainCup>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Phục vụ từng ly',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        if (_busy) const LinearProgressIndicator(),
        if (_error != null) Text(_error!),
        if (_actionError != null)
          Text(
            _actionError!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        if (_error != null && snapshot != null)
          const Text(
            'Đang hiển thị dữ liệu lần tải trước. Tải lại thành công để tiếp tục thao tác.',
          ),
        if (_snapshot?.hold != null)
          const Text(
            'Phiếu đang cần xác minh. Không thao tác pha chế hoặc nhận ly.',
          ),
        if (_snapshot != null && !_snapshot!.leaseApproved)
          const Text('Chính sách nhận ly chưa được mở.'),
        if (_pending != null)
          const Text('Yêu cầu chưa rõ kết quả. Không tạo thao tác khác.'),
        Wrap(
          spacing: 8,
          children: [
            TextButton(
              onPressed: _busy ? null : _load,
              child: const Text('Cập nhật trạng thái'),
            ),
            if (_pending != null)
              TextButton(
                onPressed: _busy ? null : _send,
                child: const Text('Thử lại yêu cầu cũ'),
              ),
          ],
        ),
        if (snapshot != null) ...[
          MainCupFilters(
            snapshot: snapshot,
            userId: user?.id,
            selected: _filter,
            onSelected: (filter) => setState(() => _filter = filter),
          ),
          if (snapshot.cups.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Chưa có dữ liệu từng ly. Vui lòng cập nhật lại trạng thái.',
              ),
            )
          else if (visibleCups.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('Không có ly phù hợp với bộ lọc.'),
            ),
        ],
        if (_snapshot != null && user != null)
          for (final cup in visibleCups)
            MainCupCard(
              key: ValueKey(cup.id),
              cup: cup,
              user: user,
              snapshot: _snapshot!,
              disabled: _busy || _pending != null || _error != null,
              onAction: (action) => _act(cup, action),
            ),
      ],
    );
  }
}
