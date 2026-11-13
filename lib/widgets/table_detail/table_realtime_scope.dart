import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/kitchen_refresh_channel.dart';
import '../serving/operational_refresh_scope.dart';

/// Owns the connection while this route is mounted. Background stops transport;
/// hidden routes never refresh. Polling remains authoritative after event loss.
class TableRealtimeScope extends StatefulWidget {
  const TableRealtimeScope({
    required this.child,
    required this.enabled,
    required this.onRefresh,
    this.createChannel,
    super.key,
  });

  final Widget child;
  final bool Function() enabled;
  final Future<void> Function() onRefresh;
  final KitchenRefreshChannel Function(VoidCallback onHint)? createChannel;

  @override
  State<TableRealtimeScope> createState() => _TableRealtimeScopeState();
}

class _TableRealtimeScopeState extends State<TableRealtimeScope>
    with WidgetsBindingObserver {
  final _hints = ValueNotifier(0);
  KitchenRefreshChannel? _channel;
  Future<void> _pending = Future.value();
  Timer? _debounce, _reconnect;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _channel = widget.createChannel?.call(_hint);
    _reconcile();
    _reconnect = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _reconcile(),
    );
  }

  void _hint() {
    if (!mounted) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      if (mounted) _hints.value++;
    });
  }

  void _reconcile() {
    _pending = _pending.then((_) async {
      final active =
          mounted &&
          (WidgetsBinding.instance.lifecycleState == null ||
              WidgetsBinding.instance.lifecycleState ==
                  AppLifecycleState.resumed);
      try {
        if (active) {
          await _channel?.start();
        } else {
          await _channel?.stop();
        }
      } catch (_) {
        // No raw SignalR error/token logging; periodic REST remains available.
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _reconcile();

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _debounce?.cancel();
    _reconnect?.cancel();
    unawaited(_pending.then((_) => _channel?.stop()).catchError((_) {}));
    _hints.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => OperationalRefreshScope(
    enabled: widget.enabled,
    onRefresh: widget.onRefresh,
    refreshTrigger: _hints,
    child: widget.child,
  );
}
