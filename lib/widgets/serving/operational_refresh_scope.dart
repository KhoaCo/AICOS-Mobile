import 'dart:async';

import 'package:flutter/material.dart';

/// Refreshes visible operational data only; never replays business mutations.
class OperationalRefreshScope extends StatefulWidget {
  const OperationalRefreshScope({
    required this.child,
    required this.enabled,
    required this.onRefresh,
    this.interval = const Duration(seconds: 15),
    super.key,
  });

  final Widget child;
  final bool Function() enabled;
  final Future<void> Function() onRefresh;
  final Duration interval;

  @override
  State<OperationalRefreshScope> createState() => _OperationalRefreshState();
}

class _OperationalRefreshState extends State<OperationalRefreshScope>
    with WidgetsBindingObserver {
  Timer? _timer;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(widget.interval, (_) => unawaited(_refresh()));
  }

  Future<void> _refresh() async {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (!mounted ||
        _refreshing ||
        (lifecycle != null && lifecycle != AppLifecycleState.resumed) ||
        ModalRoute.of(context)?.isCurrent != true ||
        !widget.enabled()) {
      return;
    }
    _refreshing = true;
    try {
      await widget.onRefresh();
    } finally {
      _refreshing = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
