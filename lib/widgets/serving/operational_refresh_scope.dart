import 'dart:async';

import 'package:flutter/material.dart';

/// Refreshes visible operational data only; never replays business mutations.
class OperationalRefreshScope extends StatefulWidget {
  const OperationalRefreshScope({
    required this.child,
    required this.enabled,
    required this.onRefresh,
    this.interval = const Duration(seconds: 15),
    this.refreshTrigger,
    super.key,
  });

  final Widget child;
  final bool Function() enabled;
  final Future<void> Function() onRefresh;
  final Duration interval;
  final Listenable? refreshTrigger;

  @override
  State<OperationalRefreshScope> createState() => _OperationalRefreshState();
}

class _OperationalRefreshState extends State<OperationalRefreshScope>
    with WidgetsBindingObserver {
  Timer? _timer;
  bool _refreshing = false;

  /// False while the element is deactivated (taken out of the tree, possibly to be re-attached in the same frame).
  /// `mounted` stays true then, and looking up the route would throw, so a refresh request is simply ignored.
  bool _active = true;

  @override
  void deactivate() {
    _active = false;
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _active = true;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.refreshTrigger?.addListener(_trigger);
    _timer = Timer.periodic(widget.interval, (_) => unawaited(_refresh()));
  }

  void _trigger() => unawaited(_refresh());

  @override
  void didUpdateWidget(OperationalRefreshScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshTrigger != widget.refreshTrigger) {
      oldWidget.refreshTrigger?.removeListener(_trigger);
      widget.refreshTrigger?.addListener(_trigger);
    }
  }

  Future<void> _refresh() async {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (!mounted ||
        !_active ||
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
    widget.refreshTrigger?.removeListener(_trigger);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
