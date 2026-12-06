import 'dart:async';

import 'package:signalr_netcore/signalr_client.dart';

import '../../repositories/main_identity_repository.dart';

/// State of the live connection. Only the *indicator* depends on it: the data on screen always comes from REST reads.
enum RealtimeState { offline, connecting, connected }

/// A hint that something changed on the Backend (the event name only; the payload is never read, because the screen re-reads the truth).
typedef HintCallback = void Function(String event);

/// One live connection to a branch channel. [start] connects and joins the group (and throws when it cannot); automatic reconnects must
/// rejoin the group and raise a hint, so whatever was missed is read again.
abstract interface class RealtimeLink {
  Future<void> start();
  Future<void> stop();
}

typedef RealtimeLinkFactory =
    RealtimeLink Function({
      required HintCallback onHint,
      required void Function(RealtimeState state) onState,
    });

/// The two channels of the Windows app: the bar screens and the cashier screens of a branch.
enum RealtimeChannel {
  kitchen('JoinKitchenGroup', [
    'ReceiveKitchenTicket',
    'TicketStatusChanged',
    'OrderReadyForPickup',
    'CupStickersPrinted',
  ]),
  pos('JoinPosGroup', [
    'TicketStatusChanged',
    'OrderReadyForPickup',
    'PaymentSucceeded',
    'TableBillRequested',
  ]);

  const RealtimeChannel(this.join, this.events);

  /// Hub method that joins this channel's group. A Barista joins the kitchen group, a Cashier the POS group; the Backend checks the role.
  final String join;
  final List<String> events;
}

/// SignalR transport of [RealtimeChannel] through the gateway (`/hubs/kitchen`), signed in with the user's own token (never logged).
class SignalRRealtimeLink implements RealtimeLink {
  SignalRRealtimeLink({
    required MainIdentityRepository identity,
    required this.branchId,
    required this.channel,
    required HintCallback onHint,
    required void Function(RealtimeState) onState,
  }) : _onState = onState,
       _hub = HubConnectionBuilder()
           .withUrl(
             identity.gatewayUrl.resolve('/hubs/kitchen').toString(),
             options: HttpConnectionOptions(
               accessTokenFactory: identity.realtimeAccessToken,
               logMessageContent: false,
             ),
           )
           .withAutomaticReconnect(retryDelays: [0, 2000, 5000, 10000, 30000])
           .build() {
    for (final event in channel.events) {
      _hub.on(event, (_) => onHint(event));
    }
    _hub.onreconnecting(({error}) => _onState(RealtimeState.connecting));
    _hub.onreconnected(({connectionId}) async {
      try {
        // A new connection has no group memberships: join again, then ask the screen to read everything it may have missed.
        await _join();
        _onState(RealtimeState.connected);
        onHint('reconnected');
      } catch (_) {
        _onState(RealtimeState.offline);
        await _safeStop();
      }
    });
    _hub.onclose(({error}) => _onState(RealtimeState.offline));
  }

  final HubConnection _hub;
  final String branchId;
  final RealtimeChannel channel;
  final void Function(RealtimeState) _onState;

  Future<void> _join() => _hub.invoke(channel.join, args: [branchId]);

  @override
  Future<void> start() async {
    if (_hub.state != HubConnectionState.Disconnected) return;
    _onState(RealtimeState.connecting);
    try {
      await _hub.start();
      await _join();
      _onState(RealtimeState.connected);
    } catch (_) {
      await _safeStop();
      _onState(RealtimeState.offline);
      rethrow;
    }
  }

  Future<void> _safeStop() async {
    try {
      await _hub.stop();
    } catch (_) {}
  }

  @override
  Future<void> stop() => _safeStop();
}

/// How a Main session keeps its workspaces fresh. A setup without [link] polls only (no live connection); no setup at all means no
/// automatic reading (the workspaces then refresh only on request).
class RealtimeSetup {
  const RealtimeSetup({this.link, this.now});

  /// The clock the coordinators use to notice a wake from sleep and to space their polls (tests give their own).
  final DateTime Function()? now;

  /// Builds the live connection of one channel of one branch (null = polling only).
  final RealtimeLinkFactory? Function(RealtimeChannel channel, String branchId)?
  link;

  /// The SignalR connection through the gateway, signed in with the identity's own token.
  static RealtimeSetup signalR(MainIdentityRepository identity) =>
      RealtimeSetup(
        link: (channel, branchId) =>
            ({required onHint, required onState}) => SignalRRealtimeLink(
              identity: identity,
              branchId: branchId,
              channel: channel,
              onHint: onHint,
              onState: onState,
            ),
      );
}
