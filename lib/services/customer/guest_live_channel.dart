import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:signalr_netcore/signalr_client.dart';

import '../../models/customer/customer_models.dart';

/// What the live channel tells the app. The messages carry no data the app trusts: every hint makes the app read the bill of the table again
/// through REST (`GET /api/v1/orders/qr/session/bill`), because the channel has no durable cursor and can miss or repeat messages.
class LiveHandlers {
  const LiveHandlers({
    required this.onOrder,
    required this.onSession,
    required this.onConnection,
  });

  /// An order of the table changed.
  final void Function() onOrder;

  /// The table session ended or changed.
  final void Function() onSession;

  /// The connection came up (true) or went away (false).
  final void Function(bool connected) onConnection;
}

abstract interface class GuestLiveChannel {
  /// Connects; throws when it cannot. [LiveHandlers.onConnection] reports the state from then on.
  Future<void> start();
  Future<void> stop();
}

typedef GuestLiveChannelFactory =
    GuestLiveChannel Function(Uri hubUrl, LiveHandlers handlers);

/// SignalR hub `/hubs/orders` of the Ordering service. The table-session token is the only credential and travels in the query string
/// (`?sessionToken=`), as the Backend requires: this class never logs the URL, and logging of SignalR is left off.
class SignalRGuestLiveChannel implements GuestLiveChannel {
  SignalRGuestLiveChannel(Uri hubUrl, LiveHandlers handlers)
    : _handlers = handlers,
      _hub = HubConnectionBuilder()
          .withUrl(
            hubUrl.toString(),
            options: HttpConnectionOptions(logMessageContent: false),
          )
          .withAutomaticReconnect()
          .build() {
    _hub.on('OrderChanged', (_) => handlers.onOrder());
    _hub.on('SessionClosed', (_) => handlers.onSession());
    _hub.onreconnecting(({error}) => handlers.onConnection(false));
    _hub.onreconnected(({connectionId}) => handlers.onConnection(true));
    _hub.onclose(({error}) => handlers.onConnection(false));
  }

  final HubConnection _hub;
  final LiveHandlers _handlers;

  @override
  Future<void> start() async {
    if (_hub.state != HubConnectionState.Disconnected) return;
    await _hub.start();
    _handlers.onConnection(true);
  }

  @override
  Future<void> stop() async {
    try {
      await _hub.stop();
    } catch (_) {
      // Already closed or never opened: nothing to release.
    }
  }
}

/// How often things happen. Tests shorten them; the app uses the defaults.
class LiveTiming {
  const LiveTiming({
    this.debounce = const Duration(milliseconds: 300),
    this.poll = const Duration(seconds: 10),
    this.safety = const Duration(seconds: 20),
    this.retry = const Duration(seconds: 30),
  });

  /// Hints that arrive close together (an order changes, its bill changes) cause one read, not several.
  final Duration debounce;

  /// While the channel is down the bill is read this often, so the screen still follows the table.
  final Duration poll;

  /// While the channel is up the bill is still read this often, to catch a message that never arrived.
  final Duration safety;

  /// How often a channel that is down is opened again.
  final Duration retry;
}

/// Keeps one table session followed: opens the channel, reads the bill when a hint arrives (once at a time, never in parallel), falls back to
/// polling when the channel is down, and tells the screen which of these is happening through [status].
class GuestLiveWatcher {
  GuestLiveWatcher({
    required this.createChannel,
    required this.resync,
    required this.status,
    this.timing = const LiveTiming(),
  });

  final GuestLiveChannel Function(LiveHandlers handlers) createChannel;

  /// Reads the bill and tells the app. Failures are swallowed here: the next hint or poll tries again.
  final Future<void> Function() resync;
  final ValueNotifier<LiveStatus> status;
  final LiveTiming timing;

  GuestLiveChannel? _channel;
  Timer? _debounce, _poll, _safety, _retry;
  var _connected = false, _connecting = false, _stopped = true;
  var _resyncing = false, _again = false;

  bool get connected => _connected;

  void start() {
    if (!_stopped) return;
    _stopped = false;
    status.value = LiveStatus.connecting;
    _poll = Timer.periodic(timing.poll, (_) {
      if (!_connected) _runResync();
    });
    _safety = Timer.periodic(timing.safety, (_) {
      if (_connected) _runResync();
    });
    _retry = Timer.periodic(timing.retry, (_) {
      if (!_connected) _connect();
    });
    _connect();
  }

  Future<void> stop() async {
    _stopped = true;
    _connected = false;
    _debounce?.cancel();
    _poll?.cancel();
    _safety?.cancel();
    _retry?.cancel();
    final channel = _channel;
    _channel = null;
    status.value = LiveStatus.off;
    await channel?.stop();
  }

  Future<void> _connect() async {
    if (_stopped || _connecting) return;
    _connecting = true;
    final old = _channel;
    _channel = null;
    await old?.stop();
    try {
      final channel = createChannel(
        LiveHandlers(
          onOrder: _hint,
          onSession: _hint,
          onConnection: _onConnection,
        ),
      );
      _channel = channel;
      await channel.start();
    } catch (_) {
      _onConnection(false);
    } finally {
      _connecting = false;
    }
  }

  void _onConnection(bool connected) {
    if (_stopped) return;
    final changed = _connected != connected;
    _connected = connected;
    status.value = connected ? LiveStatus.live : LiveStatus.polling;
    // A reconnection may have missed messages: read the bill right away.
    if (connected && changed) _hint();
  }

  void _hint() {
    if (_stopped) return;
    _debounce?.cancel();
    _debounce = Timer(timing.debounce, _runResync);
  }

  Future<void> _runResync() async {
    if (_stopped) return;
    if (_resyncing) {
      _again = true;
      return;
    }
    _resyncing = true;
    try {
      await resync();
    } catch (_) {
      // Keep the last known state; the next hint or poll reads again.
    } finally {
      _resyncing = false;
      if (_again && !_stopped) {
        _again = false;
        unawaited(_runResync());
      }
    }
  }
}
