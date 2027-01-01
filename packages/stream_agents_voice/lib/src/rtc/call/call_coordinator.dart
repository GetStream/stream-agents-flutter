import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:stream_agents_core/internal.dart';
import 'package:stream_agents_core/stream_agents_core.dart';

import 'call_host.dart';
import 'sfu_signal_client.dart' show randomUuid, retryBackoff;

/// Where a call's media server, its SFU, is and how to join it.
final class CallCredentials {
  /// Creates the credentials of one join.
  const CallCredentials({
    required this.sfuName,
    required this.sfuUrl,
    required this.sfuWsEndpoint,
    required this.sfuToken,
    required this.iceServers,
    required this.apiKey,
    required this.userId,
    this.dtx = false,
    this.red = false,
    this.stereo = false,
  });

  /// Reads the coordinator's answer to a join. Throws an [UnreadableException] for one that names
  /// no SFU.
  factory CallCredentials.of(String body, {required String apiKey, required String userId}) {
    try {
      final answer = jsonDecode(body) as Map<String, dynamic>;
      final credentials = answer['credentials'] as Map<String, dynamic>;
      final server = credentials['server'] as Map<String, dynamic>;
      final audio = switch (answer) {
        {'call': {'settings': {'audio': final Map<String, dynamic> audio}}} => audio,
        _ => const <String, dynamic>{},
      };
      final iceServers = [
        for (final entry in credentials['ice_servers'] as List<dynamic>? ?? const [])
          if (entry case final Map<String, dynamic> it)
            {'urls': it['urls'], 'username': it['username'], 'credential': it['password']},
      ];
      return CallCredentials(
        sfuName: server['edge_name'] as String? ?? '',
        sfuUrl: server['url'] as String,
        sfuWsEndpoint: server['ws_endpoint'] as String,
        sfuToken: credentials['token'] as String,
        iceServers: iceServers.isEmpty
            ? _defaultIceServers(Uri.parse(server['url'] as String).host)
            : iceServers,
        apiKey: apiKey,
        userId: userId,
        dtx: audio['opus_dtx_enabled'] == true,
        red: audio['redundant_coding_enabled'] == true,
        stereo: audio['hifi_audio_enabled'] == true,
      );
    } on Object catch (error) {
      throw UnreadableException("Stream Video's answer to joining the call: $error");
    }
  }

  static List<Map<String, dynamic>> _defaultIceServers(String host) => [
    {
      'urls': ['stun:stun.l.google.com:19302'],
    },
    {
      'urls': ['turn:$host:3478'],
      'username': 'video',
      'credential': 'video',
    },
  ];

  /// Which SFU it is, named when moving off it.
  final String sfuName;

  /// The SFU's signal service.
  final String sfuUrl;

  /// The SFU's socket.
  final String sfuWsEndpoint;

  /// The SFU's own token for this device.
  final String sfuToken;

  /// The servers that help the two ends find a network path, as WebRTC is configured with them.
  final List<Map<String, dynamic>> iceServers;

  /// The app's Stream key and the user joining, which the SFU's socket is told.
  final String apiKey;

  /// The user joining.
  final String userId;

  /// Whether the call is set to send nothing during silence.
  final bool dtx;

  /// Whether the call is set to send speech twice, against loss.
  final bool red;

  /// Whether the call is set to send speech in stereo.
  final bool stereo;
}

/// The coordinator refused the join, which asking again does not change.
final class JoinRefused implements Exception {
  /// Creates a refusal saying [failure].
  const JoinRefused(this.failure);

  /// What to report.
  final CallFailedException failure;
}

/// Asks Stream Video's coordinator which SFU to join a call on, as the user `setUser` named. Over
/// HTTP only: a call needs no coordinator socket.
final class CallCoordinator {
  /// Creates a coordinator client going through [_host], for a call that is still wanted until
  /// [_isOver].
  const CallCoordinator(this._host, {required this._isOver});

  final CallHost _host;
  final bool Function() _isOver;

  static const _rpcTimeout = Duration(seconds: 10);
  static const _rpcMaxAttempts = 5;
  static const _maxTotalRetryDelay = Duration(seconds: 30);

  /// The coordinator's codes for a key it does not know, a token that expired and one signed with
  /// another secret.
  static const _apiKeyInvalid = 2;
  static const _tokenExpired = 40;
  static const _tokenSignatureInvalid = 43;

  /// Joins `type:id`, creating the call if the agent has not yet: which of the two arrives first
  /// is a race.
  ///
  /// [location] is where this device is ([getLocation]). [migratingFrom] is the SFU being left,
  /// which is then not picked again, nor are those in [migratingFromList]. A token that expired is
  /// renewed and the join sent once more.
  /// Throws a [JoinRefused] for an answer no other attempt changes.
  Future<CallCredentials> join({
    required String type,
    required String id,
    required String location,
    required String unifiedSessionId,
    String? migratingFrom,
    List<String> migratingFromList = const [],
  }) async {
    final body = jsonEncode({
      'create': true,
      'location': location,
      'migrating_from': ?migratingFrom,
      'migrating_from_list': {...migratingFromList, ?migratingFrom}.toList(),
      'video': false,
      'unified_session_id': unifiedSessionId,
    });
    final credentials = await _host.credentials();
    var response = await _postRetrying(type, id, body, credentials);
    if (response.statusCode >= 400 && _codeOf(response) == _tokenExpired) {
      response = await _postRetrying(type, id, body, await _host.renewed(credentials));
    }
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return CallCredentials.of(
        response.body,
        apiKey: credentials.apiKey,
        userId: credentials.user.id,
      );
    }
    final failure = CallFailedException(_messageOf(response));
    throw _isRefusal(response) ? JoinRefused(failure) : failure;
  }

  /// Whether [response] turns a join down in a way that will not change.
  static bool _isRefusal(http.Response response) =>
      _isUnrecoverable(response) ||
      response.statusCode >= 400 &&
          response.statusCode < 500 &&
          !const [401, 408, 429].contains(response.statusCode);

  static bool _isUnrecoverable(http.Response response) =>
      response.statusCode >= 400 &&
      switch (_json(response)) {
        {'unrecoverable': true} => true,
        _ => false,
      };

  /// Whether sending the request [response] answers again could end differently.
  static bool _isRetryable(http.Response response) =>
      response.statusCode >= 400 &&
      !_isRefusal(response) &&
      !const [_apiKeyInvalid, _tokenExpired, _tokenSignatureInvalid].contains(_codeOf(response));

  /// Sends the join until it is answered, or [_rpcMaxAttempts] attempts are over.
  Future<http.Response> _postRetrying(
    String type,
    String id,
    String body,
    StreamCredentials credentials,
  ) async {
    var waited = Duration.zero;
    for (var attempt = 1; ; attempt++) {
      http.Response? response;
      TransportException? failure;
      try {
        response = await _post(type, id, body, credentials);
        if (!_isRetryable(response)) {
          return response;
        }
      } on TransportException catch (error) {
        // One that timed out may have reached Stream.
        if (error.cause is TimeoutException) {
          rethrow;
        }
        failure = error;
      }
      final retryAfter = Duration(
        seconds: int.tryParse(response?.headers['retry-after'] ?? '') ?? 0,
      );
      final backoff = retryBackoff(attempt);
      final delay = retryAfter > backoff ? retryAfter : backoff;
      if (attempt == _rpcMaxAttempts || waited + delay > _maxTotalRetryDelay) {
        return response ?? (throw failure!);
      }
      await Future<void>.delayed(delay);
      if (_isOver()) {
        throw const CallFailedException('the call was left');
      }
      waited += delay;
    }
  }

  Future<http.Response> _post(
    String type,
    String id,
    String body,
    StreamCredentials credentials,
  ) async {
    final url = _host.videoUrl.replace(
      pathSegments: ['video', 'call', type, id, 'join'],
      queryParameters: {'api_key': credentials.apiKey},
    );
    try {
      return await _host.httpClient
          .post(
            url,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': credentials.token,
              'stream-auth-type': 'jwt',
              'X-Stream-Client': streamClient,
              'x-client-request-id': randomUuid(),
            },
            body: body,
          )
          .timeout(_rpcTimeout);
    } on Exception catch (error) {
      throw TransportException(error);
    }
  }

  static int? _codeOf(http.Response response) => switch (_json(response)) {
    {'code': final num code} => code.toInt(),
    _ => null,
  };

  static String _messageOf(http.Response response) => switch (_json(response)) {
    {'message': final String message} when message.isNotEmpty => message,
    _ => 'Stream Video answered the join with ${response.statusCode}',
  };

  static Object? _json(http.Response response) {
    try {
      return jsonDecode(response.body);
    } on FormatException {
      return null;
    }
  }

  /// Where this device is, as the CDN edge near it is named, such as `AMS`, or `ERR` when it could
  /// not be told, which leaves the coordinator to place the call.
  Future<String> getLocation({
    Duration timeout = const Duration(seconds: 2),
    int maxAttempts = 3,
  }) async {
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        final response = await _host.httpClient.head(_host.videoHintUrl).timeout(timeout);
        final awsPop = response.headers['x-amz-cf-pop'] ?? '';
        if (awsPop.length >= 3) {
          return awsPop.substring(0, 3); // AMS1-P2 -> AMS
        }
      } on Exception {
        // The next attempt, or the fallback.
      }
    }
    return 'ERR';
  }
}
