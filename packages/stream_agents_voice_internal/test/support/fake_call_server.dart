import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// What a call asks before it reaches its media server, on loopback: the location hint, and the
/// coordinator, whose answer to a join names this server as the media server.
base class FakeCallServer {
  /// Serves on [server], which [close] closes.
  FakeCallServer(HttpServer server) : _server = server {
    _server.listen((request) => unawaited(_handle(request)));
  }

  static Future<FakeCallServer> start() async =>
      FakeCallServer(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));

  final HttpServer _server;

  /// Each join the coordinator was asked for.
  final joins = <({String path, String token, Map<String, Object?> body})>[];

  /// What the coordinator answers the next joins with, instead of credentials.
  final refusals = <(int, Map<String, Object?>)>[];

  /// How many of the next joins the coordinator hangs up on without an answer.
  int hangUps = 0;

  /// The media server every join is sent to, instead of a new one each time.
  String? sfuName;

  /// Holds the coordinator's answers back until it completes.
  Completer<void>? gate;

  Uri get url => Uri.parse('http://127.0.0.1:${_server.port}');

  Future<void> close() => _server.close(force: true);

  /// Answers a request for the media server, which this fake does not have: one that extends it
  /// does.
  Future<void> handleMediaServer(HttpRequest request) async {
    request.response.statusCode = HttpStatus.notFound;
    await request.response.close();
  }

  Future<void> _handle(HttpRequest request) async {
    final path = request.uri.path;
    if (path == '/hint') {
      request.response.headers.set('X-Amz-Cf-Pop', 'AMS1-P2');
      await request.response.close();
    } else if (path.endsWith('/join')) {
      await _join(request);
    } else {
      await handleMediaServer(request);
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
}
