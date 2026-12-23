import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

/// What the fake answers a socket's first frame with, in order, then [ChatAnswer.connect].
sealed class ChatAnswer {
  const ChatAnswer();

  /// `connection.error` with Stream's [code] and [status], then a close with 1000, as Stream
  /// refuses a socket.
  const factory ChatAnswer.refuse({required int code, required int status}) = _Refuse;

  /// `connection.ok`, unless the token was [FakeStreamChat.expire]d.
  static const connect = _Connect();
}

final class _Connect extends ChatAnswer {
  const _Connect();
}

final class _Refuse extends ChatAnswer {
  const _Refuse({required this.code, required this.status});

  final int code;
  final int status;
}

/// A request the fake answered.
typedef ChatRequest = ({
  String method,
  String path,
  Map<String, String> query,
  Map<String, String> headers,
  Map<String, Object?> body,
});

/// How the fake answers a channel query: a status, a body, and how long it takes.
typedef ChatQueryAnswer = (int status, String body, Duration delay);

/// A Stream Chat on 127.0.0.1: the v2 connect socket and channel queries, recording what
/// arrived, as the SDK's chat client meets Stream's.
final class FakeStreamChat {
  FakeStreamChat._(
    this._server, {
    required List<ChatAnswer> answers,
    required this.answersHealthChecks,
    required this.refusesUpgrades,
  }) : _answers = [...answers] {
    _server.listen(_handle);
  }

  /// Starts the fake.
  static Future<FakeStreamChat> start({
    List<ChatAnswer> answers = const [],
    bool answersHealthChecks = true,
    int? refusesUpgrades,
    List<Map<String, Object?>> page = const [],
  }) async {
    final chat = FakeStreamChat._(
      await HttpServer.bind(InternetAddress.loopbackIPv4, 0),
      answers: answers,
      answersHealthChecks: answersHealthChecks,
      refusesUpgrades: refusesUpgrades,
    );
    chat.page = page;
    return chat;
  }

  final HttpServer _server;
  final List<ChatAnswer> _answers;

  /// Whether a health check the client sends is answered.
  final bool answersHealthChecks;

  /// The status every upgrade is refused with, or null to take them.
  int? refusesUpgrades;

  /// The newest messages a channel query answers with.
  List<Map<String, Object?>> page = <Map<String, Object?>>[];

  /// Each upgrade asked for: its query and headers.
  final upgrades = <({String path, Map<String, String> query, HttpHeaders headers})>[];

  /// Each socket's first frame.
  final auths = <Map<String, Object?>>[];

  /// What the client sent after its first frame, as it was sent.
  final clientFrames = <String>[];

  /// Every channel request, as it arrived.
  final requests = <ChatRequest>[];

  /// Every channel request Stream has answered.
  final answered = <ChatRequest>[];

  /// How many sockets have ended.
  int hungUp = 0;

  final _expired = <String>{};
  final _revoked = <String>{};
  final _watching = <String, Set<String>>{};
  FutureOr<ChatQueryAnswer> Function(ChatRequest request)? _queries;
  var _connections = 0;
  _Socket? _current;

  /// Where the fake is, as `Backend.chatUrl` takes it.
  Uri get url => Uri.parse('http://127.0.0.1:${_server.port}');

  /// Refuses [token] from now on: a socket presenting it, and a query signed with it, are told it
  /// expired.
  void expire(String token) => _expired.add(token);

  /// Refuses [token] for good from now on, as a token signed with another secret is: a socket
  /// presenting it is refused with code 43.
  void revoke(String token) => _revoked.add(token);

  /// The channels watched over the socket [connectionId], as Stream holds them.
  Set<String> watching(String connectionId) => {...?_watching[connectionId]};

  /// Answers channel queries with [answer] rather than [page].
  // ignore: use_setters_to_change_properties, reads as a call at its use sites.
  void answerQueries(FutureOr<ChatQueryAnswer> Function(ChatRequest request) answer) =>
      _queries = answer;

  /// Sends [frame] on the socket open now.
  void send(String frame) => _current?.socket.add(frame);

  /// Drops the socket open now with no close frame, as a lost connection does.
  void drop() => _current?.connection.destroy();

  /// Stops the fake.
  Future<void> close() async {
    _current?.connection.destroy();
    await _server.close(force: true);
  }

  Future<void> _handle(HttpRequest request) async {
    if (WebSocketTransformer.isUpgradeRequest(request)) {
      upgrades.add((
        path: request.uri.path,
        query: request.uri.queryParameters,
        headers: request.headers,
      ));
      if (refusesUpgrades case final status?) {
        request.response.statusCode = status;
        await request.response.close();
        return;
      }
      return _upgrade(request);
    }
    final raw = await utf8.decodeStream(request);
    final headers = <String, String>{};
    request.headers.forEach((name, values) => headers[name] = values.join(','));
    final asked = (
      method: request.method,
      path: request.uri.path,
      query: request.uri.queryParameters,
      headers: headers,
      body: raw.isEmpty ? const <String, Object?>{} : jsonDecode(raw) as Map<String, Object?>,
    );
    requests.add(asked);
    final (status, body, delay) =
        await _queries?.call(asked) ??
        (_expired.contains(headers['authorization'])
            ? (401, chatExpiredTokenBody, Duration.zero)
            : (201, chatPage(page), Duration.zero));
    await Future<void>.delayed(delay);
    final segments = request.uri.pathSegments;
    final connection = asked.query['connection_id'];
    if (status < 300 && connection != null && segments.length >= 3) {
      final cid = '${segments[segments.length - 3]}:${segments[segments.length - 2]}';
      final watched = _watching.putIfAbsent(connection, () => {});
      if (segments.last == 'stop-watching') {
        watched.remove(cid);
      } else if (asked.body['watch'] == true) {
        watched.add(cid);
      }
    }
    answered.add(asked);
    request.response
      ..statusCode = status
      ..headers.contentType = ContentType.json
      ..write(body);
    await request.response.close();
  }

  Future<void> _upgrade(HttpRequest request) async {
    final key = request.headers.value('sec-websocket-key')!;
    final accept = base64.encode(
      sha1.convert(utf8.encode('${key}258EAFA5-E914-47DA-95CA-C5AB0DC85B11')).bytes,
    );
    request.response
      ..statusCode = HttpStatus.switchingProtocols
      ..headers.set('connection', 'Upgrade')
      ..headers.set('upgrade', 'websocket')
      ..headers.set('sec-websocket-accept', accept);
    // Closed by the client, by a refusal, or by [drop] and [close].
    // ignore: close_sinks
    final connection = await request.response.detachSocket();
    final socket = WebSocket.fromUpgradedSocket(connection, serverSide: true);
    final open = _Socket(socket, connection);
    var authed = false;
    var id = '';
    socket.listen(
      (frame) {
        if (!authed) {
          authed = true;
          final auth = jsonDecode('$frame') as Map<String, Object?>;
          auths.add(auth);
          final answer = _answers.isEmpty ? ChatAnswer.connect : _answers.removeAt(0);
          final token = auth['token'];
          switch (answer) {
            case _Refuse(:final code, :final status):
              _refuse(socket, code: code, status: status);
            case _Connect() when _revoked.contains(token):
              _refuse(socket, code: 43, status: 401);
            case _Connect() when _expired.contains(token):
              _refuse(socket, code: 40, status: 401);
            case _Connect():
              id = 'conn-${++_connections}';
              _current = open;
              socket.add(
                jsonEncode({
                  'type': 'connection.ok',
                  'connection_id': id,
                  'me': {
                    'id': auth['user_details'] is Map ? (auth['user_details']! as Map)['id'] : '',
                  },
                }),
              );
          }
          return;
        }
        clientFrames.add('$frame');
        if (answersHealthChecks) {
          socket.add(jsonEncode({'type': 'health.check', 'connection_id': id, 'cid': '*'}));
        }
      },
      onDone: () => hungUp++,
      onError: (Object _) {},
    );
  }

  void _refuse(WebSocket socket, {required int code, required int status}) {
    socket.add(
      jsonEncode({
        'type': 'connection.error',
        'connection_id': '',
        'error': {
          'code': code,
          'message': 'JWTAuth error: refused ($code)',
          'StatusCode': status,
          'duration': '',
          'more_info': '',
          'details': <Object?>[],
        },
      }),
    );
    unawaited(socket.close(1000));
  }
}

final class _Socket {
  _Socket(this.socket, this.connection);

  final WebSocket socket;
  final Socket connection;
}

/// A token for [user] that tells itself apart by [n], in the JWT shape Stream reads.
String chatToken(String user, int n) {
  String part(Map<String, Object?> json) =>
      base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
  return '${part({'alg': 'HS256', 'typ': 'JWT'})}.${part({'user_id': user, 'n': n})}.c2ln';
}

/// A message as Stream's v2 API writes it: custom data, and each attachment's, under `custom`.
Map<String, Object?> chatMessage(
  String id, {
  String text = '',
  String author = 'a1',
  Map<String, Object?> custom = const {},
  List<Map<String, Object?>> attachments = const [],
  String? parent,
  bool deleted = false,
  bool shadowed = false,
}) => {
  'id': id,
  'text': text,
  'type': deleted ? 'deleted' : 'regular',
  'user': {'id': author},
  'attachments': attachments,
  'custom': custom,
  'parent_id': ?parent,
  if (deleted) 'deleted_at': 1796861010916609024,
  'shadowed': shadowed,
};

/// One of a channel's events, as the socket carries it.
String chatEvent(
  String type,
  Map<String, Object?> message, {
  String cid = 'messaging:c1',
  bool hard = false,
}) => jsonEncode({
  'type': type,
  'cid': cid,
  'message': message,
  if (type == 'message.deleted') 'hard_delete': hard,
});

/// A channel query's answer holding [messages], oldest first.
String chatPage(List<Map<String, Object?>> messages) => jsonEncode({
  'channel': {'id': 'c1', 'type': 'messaging', 'cid': 'messaging:c1'},
  'messages': messages,
  'duration': '1ms',
});

/// A request refused for an expired token, as Stream answers it.
const chatExpiredTokenBody =
    '{"StatusCode":401,"code":40,"details":[],"duration":"0","message":"GetOrCreateChannel '
    r'failed with error: \"Token expired\"","more_info":"https://getstream.io/chat/docs/api_errors_response"}';
