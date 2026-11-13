import 'package:signalr_netcore/signalr_client.dart';

import '../repositories/main_identity_repository.dart';

/// SignalR messages are hints only. All UI state is reloaded through REST.
abstract interface class KitchenRefreshChannel {
  Future<void> start();
  Future<void> stop();
}

class SignalRKitchenRefreshChannel implements KitchenRefreshChannel {
  SignalRKitchenRefreshChannel({
    required MainIdentityRepository identity,
    required String branchId,
    required void Function() onHint,
  }) : _branchId = branchId,
       _onHint = onHint,
       _hub = HubConnectionBuilder()
           .withUrl(
             identity.gatewayUrl.resolve('/hubs/kitchen').toString(),
             options: HttpConnectionOptions(
               accessTokenFactory: identity.realtimeAccessToken,
               logMessageContent: false,
             ),
           )
           .withAutomaticReconnect()
           .build() {
    for (final event in const ['TicketStatusChanged', 'OrderReadyForPickup']) {
      _hub.on(event, (_) => _onHint());
    }
    _hub.onreconnected(({connectionId}) async {
      try {
        await _join();
        _onHint();
      } catch (_) {
        // Authorization/network failures fall back to REST polling.
        await stop();
      }
    });
  }

  final HubConnection _hub;
  final String _branchId;
  final void Function() _onHint;

  Future<void> _join() => _hub.invoke('JoinPosGroup', args: [_branchId]);

  @override
  Future<void> start() async {
    if (_hub.state != HubConnectionState.Disconnected) return;
    try {
      await _hub.start();
      await _join();
      _onHint();
    } catch (_) {
      await stop();
      rethrow;
    }
  }

  @override
  Future<void> stop() => _hub.stop();
}
