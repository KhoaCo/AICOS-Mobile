import 'dart:async';

import 'package:flutter/widgets.dart';

import 'realtime_link.dart';

/// Keeps one workspace's data fresh without ever changing anything on the Backend.
///
/// * A live connection ([RealtimeLink]) gives *hints*; each burst of hints becomes one read ([refresh]), because REST is the truth.
/// * A safety poll runs always (every [onlinePoll] while connected, every [offlinePoll] while not), so a lost event or a dead socket is
///   caught anyway.
/// * Losing focus (`inactive`) changes nothing: the screen is still in front of the cashier. Minimising or hiding the window
///   (`hidden`/`paused`) stops the connection and the polling; coming back reconnects, rejoins the group and reads at once.
/// * Windows gives the app no "wake from sleep" callback, so a tick that arrives much later than it should (a gap over [wakeGap]) is read as
///   a wake: the socket is dropped and made again, and the data is read immediately.
/// * Reads only: nothing here sends a command, and nothing is replayed after a reconnect or a wake. Commands without an answer are settled
///   by the recovery journal and the cashier, never by this class.
class RealtimeCoordinator extends ChangeNotifier with WidgetsBindingObserver {
  RealtimeCoordinator({
    required this.refresh,
    this.linkFactory,
    DateTime Function()? now,
    this.tick = const Duration(seconds: 5),
    this.debounce = const Duration(milliseconds: 300),
    this.onlinePoll = const Duration(seconds: 60),
    this.offlinePoll = const Duration(seconds: 15),
    this.wakeGap = const Duration(seconds: 20),
    this.reconnectDelays = const [
      Duration(seconds: 2),
      Duration(seconds: 5),
      Duration(seconds: 10),
      Duration(seconds: 30),
    ],
  }) : _now = now ?? DateTime.now;

  /// Reads the screen's data again. [events] are the hint names since the last read (empty for a poll, wake or resume).
  final Future<void> Function(Set<String> events) refresh;
  final RealtimeLinkFactory? linkFactory;
  final DateTime Function() _now;
  final Duration tick, debounce, onlinePoll, offlinePoll, wakeGap;
  final List<Duration> reconnectDelays;

  RealtimeState state = RealtimeState.offline;
  DateTime? lastRefreshAt;
  bool lastRefreshFailed = false;

  /// How many times a wake from sleep was detected (for tests and diagnostics).
  int wakes = 0;

  /// True while the window is hidden/minimised and the connection and polling are paused.
  bool paused = false;

  RealtimeLink? _link;
  Timer? _timer, _debounceTimer;
  DateTime? _lastTick, _lastAttempt, _nextReconnect;
  var _delayIndex = 0;
  var _started = false, _disposed = false, _connecting = false;
  var _refreshing = false;
  final Set<String> _events = {};
  Set<String>? _queued;

  bool get _foreground {
    final s = WidgetsBinding.instance.lifecycleState;
    return s == null ||
        s == AppLifecycleState.resumed ||
        s == AppLifecycleState.inactive;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void start() {
    if (_started || _disposed) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    _link = linkFactory?.call(onHint: _hint, onState: _onState);
    _lastTick = _now();
    // The screen has just loaded its data itself: the first safety read is one interval from now.
    _lastAttempt = _now();
    _timer = Timer.periodic(tick, (_) => _onTick());
    paused = !_foreground;
    if (!paused) unawaited(_connect());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_started) return;
    final foreground =
        state == AppLifecycleState.resumed ||
        state == AppLifecycleState.inactive;
    if (foreground && paused) {
      paused = false;
      _delayIndex = 0;
      _lastTick = _now();
      unawaited(_connect().then((_) => _refresh(const {})));
      _notify();
    } else if (!foreground && !paused) {
      paused = true;
      _debounceTimer?.cancel();
      _events.clear();
      unawaited(_link?.stop());
      _setState(RealtimeState.offline);
    }
  }

  void _setState(RealtimeState next) {
    if (state == next) return;
    state = next;
    _notify();
  }

  void _onState(RealtimeState next) {
    if (_disposed) return;
    if (next == RealtimeState.connected) _delayIndex = 0;
    if (next == RealtimeState.offline && _started && !paused && !_connecting) {
      _scheduleReconnect();
    }
    _setState(next);
  }

  void _scheduleReconnect() {
    final delay =
        reconnectDelays[_delayIndex.clamp(0, reconnectDelays.length - 1)];
    _delayIndex++;
    _nextReconnect = _now().add(delay);
  }

  Future<void> _connect() async {
    final link = _link;
    if (link == null || _connecting || _disposed || paused) return;
    _connecting = true;
    _setState(RealtimeState.connecting);
    try {
      await link.start();
      _delayIndex = 0;
      _setState(RealtimeState.connected);
    } catch (_) {
      _setState(RealtimeState.offline);
      _scheduleReconnect();
    } finally {
      _connecting = false;
    }
  }

  void _hint(String event) {
    if (_disposed || paused) return;
    _events.add(event);
    _debounceTimer?.cancel();
    _debounceTimer = Timer(debounce, () {
      final batch = {..._events};
      _events.clear();
      unawaited(_refresh(batch));
    });
  }

  void _onTick() {
    if (_disposed || !_started || paused) return;
    final now = _now();
    final gap = now.difference(_lastTick ?? now);
    _lastTick = now;
    if (gap > wakeGap) {
      unawaited(_wake());
      return;
    }
    if (_link != null &&
        state == RealtimeState.offline &&
        !_connecting &&
        (_nextReconnect == null || !now.isBefore(_nextReconnect!))) {
      unawaited(_connect());
    }
    final due = state == RealtimeState.connected ? onlinePoll : offlinePoll;
    if (_lastAttempt == null || now.difference(_lastAttempt!) >= due) {
      unawaited(_refresh(const {}));
    }
  }

  /// A long silence between two ticks: the machine slept. The old socket cannot be trusted, so make a new one, and read now.
  Future<void> _wake() async {
    wakes++;
    _delayIndex = 0;
    _nextReconnect = null;
    try {
      await _link?.stop();
    } catch (_) {}
    _setState(RealtimeState.offline);
    await _connect();
    await _refresh(const {});
    _notify();
  }

  Future<void> _refresh(Set<String> events) async {
    if (_disposed || paused) return;
    if (_refreshing) {
      // One read at a time; what arrived meanwhile is read once more afterwards.
      _queued = {...?_queued, ...events};
      return;
    }
    _refreshing = true;
    _lastAttempt = _now();
    try {
      await refresh(events);
      lastRefreshAt = _now();
      lastRefreshFailed = false;
    } catch (_) {
      lastRefreshFailed = true;
    } finally {
      _refreshing = false;
      _notify();
    }
    final again = _queued;
    _queued = null;
    if (again != null && !_disposed) unawaited(_refresh(again));
  }

  /// Short text for the connection indicator.
  String get statusLabel => switch (state) {
    RealtimeState.connected => 'Trực tiếp',
    RealtimeState.connecting => 'Đang nối…',
    RealtimeState.offline when paused => 'Tạm dừng',
    RealtimeState.offline => 'Ngoại tuyến · tự tải lại',
  };

  void stop() {
    if (!_started) return;
    _started = false;
    _timer?.cancel();
    _debounceTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_link?.stop());
  }

  @override
  void dispose() {
    stop();
    _disposed = true;
    super.dispose();
  }
}
