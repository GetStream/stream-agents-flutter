import 'dart:async';
import 'dart:convert';

import 'package:web_socket/web_socket.dart';

import 'proto/event/events.pb.dart' as sfu_events;

/// The codes the SFU's socket is closed with.
abstract final class SfuCloseCode {
  /// This device left the call.
  static const normalClosure = 1000;

  /// Nothing arrived from the SFU for too long. The SFU keeps the participant.
  static const connectionUnhealthy = 4001;

  /// This socket is being replaced. Not [normalClosure], which would have the SFU release the
  /// participant that is about to join again.
  static const disposeOldSocket = 4002;
}

/// One opening of the SFU's socket: protobuf frames both ways, and health checks.
final class SfuSocket {
  SfuSocket._(this._socket) {
    _subscription = _socket.events.listen(
      _onEvent,
      onError: (Object error) => _lose('$error'),
      onDone: () => _lose('the SFU closed the socket'),
    );
    _health = Timer.periodic(healthCheckInterval, (_) => _checkHealth());
  }

  /// How often a health check is sent.
  static const healthCheckInterval = Duration(seconds: 5);

  /// How long a socket nothing arrived on is kept.
  static const connectionCheckTimeout = Duration(seconds: 15);

  static const _connectTimeout = Duration(seconds: 5);

  /// Opens the socket at [uri]. Throws when it does not open in time.
  static Future<SfuSocket> connect(Uri uri) async {
    final connecting = WebSocket.connect(uri);
    try {
      return SfuSocket._(await connecting.timeout(_connectTimeout));
    } on TimeoutException {
      // One that opens after all is closed again, since nobody is waiting for it.
      connecting.then((socket) => socket.close()).ignore();
      rethrow;
    }
  }

  final WebSocket _socket;
  final _events = StreamController<sfu_events.SfuEvent>();
  final _heard = Stopwatch()..start();
  late final StreamSubscription<WebSocketEvent> _subscription;
  late final Timer _health;
  var _closed = false;

  /// What the SFU says, in order. Ends with an error when the connection is lost, and without one
  /// when it is closed here.
  Stream<sfu_events.SfuEvent> get events => _events.stream;

  /// Sends [request], or drops it once the socket is closed.
  void send(sfu_events.SfuRequest request) {
    if (_closed) {
      return;
    }
    try {
      _socket.sendBytes(request.writeToBuffer());
    } on Exception catch (error) {
      _lose('$error');
    }
  }

  /// Closes the socket. Nothing is said on [events] after this.
  Future<void> close(int code, [String reason = '']) async {
    if (_closed) {
      return;
    }
    _stop();
    unawaited(_events.close());
    try {
      await _socket.close(code, _shortened(reason));
    } on Exception {
      // Closed already, which is what was asked for.
    }
  }

  void _onEvent(WebSocketEvent event) {
    _heard.reset();
    switch (event) {
      case BinaryDataReceived(:final data):
        final sfu_events.SfuEvent decoded;
        try {
          decoded = sfu_events.SfuEvent.fromBuffer(data);
        } on Exception {
          // A frame this client cannot read is skipped rather than ending the call.
          return;
        }
        _events.add(decoded);
      case TextDataReceived():
        break;
      case CloseReceived(:final code, :final reason):
        _lose(
          'the SFU closed the socket ($code)${reason.isEmpty ? '' : ': $reason'}',
          isFinal: code == SfuCloseCode.normalClosure,
        );
    }
  }

  void _checkHealth() {
    if (_heard.elapsed >= connectionCheckTimeout) {
      _lose('nothing came from the SFU for ${_heard.elapsed.inSeconds}s');
      return;
    }
    send(sfu_events.SfuRequest(healthCheckRequest: sfu_events.HealthCheckRequest()));
  }

  void _lose(String reason, {bool isFinal = false}) {
    if (_closed) {
      return;
    }
    _stop();
    _events.addError(SfuSocketLost(reason, isFinal: isFinal));
    unawaited(_events.close());
    _socket.close(SfuCloseCode.connectionUnhealthy).ignore();
  }

  void _stop() {
    _closed = true;
    _health.cancel();
    unawaited(_subscription.cancel());
  }

  /// [reason] in the 123 bytes a close frame has room for.
  static String _shortened(String reason) {
    final bytes = utf8.encode(reason);
    return bytes.length <= 123 ? reason : utf8.decode(bytes.sublist(0, 120), allowMalformed: true);
  }
}

/// The SFU's socket went away without being closed here.
final class SfuSocketLost implements Exception {
  /// Creates a loss saying [reason].
  const SfuSocketLost(this.reason, {this.isFinal = false});

  /// Why the socket went away.
  final String reason;

  /// Whether the SFU closed it for good, so there is nothing to come back to.
  final bool isFinal;

  @override
  String toString() => 'SfuSocketLost: $reason';
}
