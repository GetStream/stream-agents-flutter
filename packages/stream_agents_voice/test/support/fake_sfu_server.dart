import 'dart:async';
import 'dart:io';

import 'package:stream_agents_voice/src/rtc/call/proto/event/events.pb.dart';
import 'package:stream_agents_voice/src/rtc/call/proto/models/models.pb.dart' as models;
import 'package:stream_agents_voice/src/rtc/call/proto/signal_rpc/signal.pb.dart';

import '../../../stream_agents_voice_internal/test/support/fake_call_server.dart';

/// Everything a WebRTC call talks to, on loopback: the location hint and the coordinator of
/// [FakeCallServer], and the media server's socket and signal service.
final class FakeSfuServer extends FakeCallServer {
  FakeSfuServer._(super.server);

  static Future<FakeSfuServer> start() async =>
      FakeSfuServer._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));

  /// Each join the media server took, in order.
  final sfuJoins = <FakeSfuConnection>[];

  /// Each call of the signal service, by name.
  final signals = <(String, List<int>)>[];

  /// What the media server answers the next joins with, instead of a join response.
  final sfuRefusals = <SfuEvent>[];

  /// Each join the media server refused, in order.
  final refusedSfuJoins = <JoinRequest>[];

  /// Whether the media server still has a session that comes back to it.
  bool keepsSessions = true;

  /// Whether the media server says a session has moved once it joined another one.
  bool confirmsMoves = true;

  /// Whether a device may send audio.
  bool allowsAudio = true;

  /// Holds the signal service's answers back until it completes.
  Completer<void>? signalGate;

  FakeSfuConnection get sfu => sfuJoins.last;

  /// Ends the call for everybody.
  void endCall() => sfu.send(SfuEvent(callEnded: CallEnded()));

  Iterable<UpdateMuteStatesRequest> get muteStates => [
    for (final (name, body) in signals)
      if (name == 'UpdateMuteStates') UpdateMuteStatesRequest.fromBuffer(body),
  ];

  Iterable<SetPublisherRequest> get publishes => [
    for (final (name, body) in signals)
      if (name == 'SetPublisher') SetPublisherRequest.fromBuffer(body),
  ];

  Iterable<SendAnswerRequest> get answers => [
    for (final (name, body) in signals)
      if (name == 'SendAnswer') SendAnswerRequest.fromBuffer(body),
  ];

  @override
  Future<void> close() async {
    for (final join in sfuJoins) {
      await join._socket.close();
    }
    await super.close();
  }

  @override
  Future<void> handleMediaServer(HttpRequest request) async {
    if (request.uri.path == '/ws') {
      _onSocket(await WebSocketTransformer.upgrade(request), request.uri.queryParameters);
      return;
    }
    final body = await request.fold(<int>[], (all, chunk) => all..addAll(chunk));
    final name = request.uri.pathSegments.last;
    signals.add((name, body));
    await signalGate?.future;
    final answer = name == 'SetPublisher' ? SetPublisherResponse(sdp: 'v=0 sfu-answer') : null;
    request.response.add(answer?.writeToBuffer() ?? const []);
    await request.response.close();
  }

  void _onSocket(WebSocket socket, Map<String, String> query) {
    socket.listen((frame) {
      final request = SfuRequest.fromBuffer(frame as List<int>);
      if (request.hasJoinRequest()) {
        final joined = FakeSfuConnection._(socket, query, request.joinRequest);
        if (sfuRefusals.isNotEmpty) {
          refusedSfuJoins.add(request.joinRequest);
          joined.send(sfuRefusals.removeAt(0));
          return;
        }
        if (confirmsMoves &&
            request.joinRequest.reconnectDetails.strategy ==
                models.WebsocketReconnectStrategy.WEBSOCKET_RECONNECT_STRATEGY_MIGRATE) {
          sfuJoins.last.send(
            SfuEvent(participantMigrationComplete: ParticipantMigrationComplete()),
          );
        }
        sfuJoins.add(joined);
        joined.send(
          SfuEvent(
            joinResponse: JoinResponse(
              callState: models.CallState(
                participants: [
                  models.Participant(
                    userId: 'agent',
                    sessionId: 'agent-session',
                    publishedTracks: [models.TrackType.TRACK_TYPE_AUDIO],
                  ),
                  models.Participant(userId: 'ada', sessionId: request.joinRequest.sessionId),
                ],
              ),
              reconnected:
                  keepsSessions &&
                  request.joinRequest.reconnectDetails.strategy ==
                      models.WebsocketReconnectStrategy.WEBSOCKET_RECONNECT_STRATEGY_FAST,
              fastReconnectDeadlineSeconds: 30,
              publishOptions: [
                if (allowsAudio)
                  models.PublishOption(
                    trackType: models.TrackType.TRACK_TYPE_AUDIO,
                    codec: models.Codec(name: 'opus'),
                    id: 7,
                  ),
              ],
            ),
          ),
        );
      } else if (request.hasLeaveCallRequest()) {
        for (final join in sfuJoins) {
          join.hasLeft |= identical(join._socket, socket);
        }
      }
    });
  }
}

/// One device's connection to the fake media server.
final class FakeSfuConnection {
  FakeSfuConnection._(this._socket, this.query, this.request);

  final WebSocket _socket;
  final Map<String, String> query;
  final JoinRequest request;

  /// Whether the device said it left.
  bool hasLeft = false;

  int? get closeCode => _socket.closeCode;

  void send(SfuEvent event) => _socket.add(event.writeToBuffer());

  void sendError(models.WebsocketReconnectStrategy strategy) => send(errorOf(strategy));

  /// Ends the connection as a server going away does.
  Future<void> drop([int code = 1011]) => _socket.close(code, 'gone');

  static SfuEvent errorOf(models.WebsocketReconnectStrategy strategy, {models.ErrorCode? code}) =>
      SfuEvent(
        error: Error(
          error: models.Error(message: 'the SFU says no', code: code),
          reconnectStrategy: strategy,
        ),
      );
}
