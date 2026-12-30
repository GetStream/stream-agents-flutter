import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:stream_agents_voice/src/rtc/call/proto/event/events.pb.dart';
import 'package:stream_agents_voice/src/rtc/call/proto/models/models.pb.dart' as models;
import 'package:stream_agents_voice/src/rtc/call/proto/signal_rpc/signal.pb.dart';

/// Everything a call talks to, on loopback: the location hint, the coordinator, and the media
/// server's socket and signal service.
final class FakeCallServer {
  FakeCallServer._(this._server) {
    _server.listen((request) => unawaited(_handle(request)));
  }

  static Future<FakeCallServer> start() async =>
      FakeCallServer._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));

  final HttpServer _server;

  /// Each join the coordinator was asked for.
  final joins = <({String path, String token, Map<String, Object?> body})>[];

  /// Each join the media server took, in order.
  final sfuJoins = <FakeSfuConnection>[];

  /// Each call of the signal service, by name.
  final signals = <(String, List<int>)>[];

  /// What the coordinator answers the next joins with, instead of credentials.
  final refusals = <(int, Map<String, Object?>)>[];

  /// How many of the next joins the coordinator hangs up on without an answer.
  int hangUps = 0;

  /// What the media server answers the next joins with, instead of a join response.
  final sfuRefusals = <SfuEvent>[];

  /// Each join the media server refused, in order.
  final refusedSfuJoins = <JoinRequest>[];

  /// The media server every join is sent to, instead of a new one each time.
  String? sfuName;

  /// Whether the media server still has a session that comes back to it.
  bool keepsSessions = true;

  /// Whether the media server says a session has moved once it joined another one.
  bool confirmsMoves = true;

  /// Whether a device may send audio.
  bool allowsAudio = true;

  /// Holds the coordinator's answers back until it completes.
  Completer<void>? gate;

  /// Holds the signal service's answers back until it completes.
  Completer<void>? signalGate;

  Uri get url => Uri.parse('http://127.0.0.1:${_server.port}');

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

  Future<void> close() async {
    for (final join in sfuJoins) {
      await join._socket.close();
    }
    await _server.close(force: true);
  }

  Future<void> _handle(HttpRequest request) async {
    final path = request.uri.path;
    if (path == '/hint') {
      request.response.headers.set('X-Amz-Cf-Pop', 'AMS1-P2');
      await request.response.close();
    } else if (path == '/ws') {
      _onSocket(await WebSocketTransformer.upgrade(request), request.uri.queryParameters);
    } else if (path.endsWith('/join')) {
      await _join(request);
    } else {
      final body = await request.fold(<int>[], (all, chunk) => all..addAll(chunk));
      final name = request.uri.pathSegments.last;
      signals.add((name, body));
      await signalGate?.future;
      final answer = name == 'SetPublisher' ? SetPublisherResponse(sdp: 'v=0 sfu-answer') : null;
      request.response.add(answer?.writeToBuffer() ?? const []);
      await request.response.close();
    }
  }

  Future<void> _join(HttpRequest request) async {
    joins.add((
      path: request.uri.path,
      token: request.headers.value('authorization') ?? '',
      body: jsonDecode(await utf8.decodeStream(request)) as Map<String, Object?>,
    ));
    await gate?.future;
    if (hangUps > 0) {
      hangUps--;
      (await request.response.detachSocket(writeHeaders: false)).destroy();
      return;
    }
    final (status, body) = refusals.isEmpty
        ? (
            201,
            {
              'credentials': {
                'server': {
                  'url': '$url/twirp',
                  'ws_endpoint': '${url.replace(scheme: 'ws')}/ws',
                  'edge_name': sfuName ?? 'sfu-${joins.length}',
                },
                'token': 'sfu-token',
                'ice_servers': [
                  {
                    'urls': ['turn:turn.example'],
                    'username': 'u',
                    'password': 'p',
                  },
                ],
              },
            },
          )
        : refusals.removeAt(0);
    request.response
      ..statusCode = status
      ..headers.contentType = ContentType.json
      ..write(jsonEncode(body));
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
