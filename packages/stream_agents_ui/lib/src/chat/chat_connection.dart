// Sibling Flutter package bridging internal hooks in stream_agents_core.
// ignore_for_file: invalid_use_of_internal_member

import 'dart:async';

import 'package:meta/meta.dart';
import 'package:stream_agents_core/internal.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_core/stream_core.dart';

import 'channel_message.dart';
import 'chat_event.dart';
import 'chat_ws_codec.dart';
import 'offline_error.dart';

/// How long the chat socket is kept once the app is in the background, so a reply in flight
/// can still arrive.
@visibleForTesting
Duration chatBackgroundKeepAlive = const Duration(seconds: 15);

/// How long the network has to stay gone, or back, before the chat socket is closed or opened
/// for it, so a handover between networks does not drop it.
@visibleForTesting
Duration chatNetworkDebounce = const Duration(seconds: 3);

/// What a [ChatConnection] tells every channel watched over it.
@internal
sealed class ChatSignal {
  const ChatSignal();
}

/// A socket opened, under [connectionId]: every channel is watched again with it, since a watch
/// belongs to the socket it was asked over.
@internal
final class ChatConnected extends ChatSignal {
  /// Creates a [ChatConnected] for [connectionId].
  const ChatConnected(this.connectionId);

  /// The id the socket is known by.
  final String connectionId;
}

/// One of the events the socket carried.
@internal
final class ChatEventSignal extends ChatSignal {
  /// Creates a [ChatEventSignal] carrying [event].
  const ChatEventSignal(this.event);

  /// What happened.
  final ChatEvent event;
}

/// Stream refused the connection for good: nothing more comes until a channel asks for it again
/// (`ChatConnection.connected`).
@internal
final class ChatFailed extends ChatSignal {
  /// Creates a [ChatFailed] saying why.
  const ChatFailed(this.failure);

  /// What Stream refused the connection with.
  final StreamException failure;
}

/// Whether asking again cannot help: a 4xx other than a timeout or a rate limit.
@internal
bool isRefusal(StreamApiException refused) =>
    refused.statusCode >= 400 &&
    refused.statusCode < 500 &&
    refused.statusCode != 408 &&
    refused.statusCode != 429;

/// The user's one connection to Stream Chat, which every session's channel is watched over and
/// asked through.
///
/// It reads and never writes: a question goes through the router, which writes both sides of a
/// conversation. One socket, opened on `/api/v2/connect` with the token in its first frame and
/// never in its address, kept alive by health checks, and opened again when it drops. Built by
/// `Backend.shared('chat', ...)`, so every session shares it and signing out or another user
/// disposes it.
@internal
final class ChatConnection {
  ChatConnection._(this._chatUrl, this._apiKey, this._user, this._tokens) {
    _ws = StreamWebSocketClient(
      tag: 'SA:Chat:Ws',
      messageCodec: const ChatWsCodec(),
      optionsProvider: _buildOptions,
      onAuthenticate: _authenticate,
      pingInterval: pingInterval,
      pongTimeout: pongTimeout,
    );
    _recovery = ConnectionRecoveryHandler(
      client: _ws,
      tag: 'SA:Chat:Recovery',
      policies: [_reconnection],
      retryStrategy: SteadyRetryStrategy(),
    );
    _http = Dio(
      BaseOptions(
        baseUrl: _chatUrl.toString(),
        connectTimeout: const Duration(seconds: 15),
        sendTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 30),
      ),
    );
    _http.interceptors.addAll([
      AuthInterceptor(_http, _tokens, tag: 'SA:Chat:HttpAuth'),
      const ApiErrorInterceptor(),
    ]);
    _following
      ..add(_ws.events.listen(_onFrame))
      ..add(_ws.connectionState.listen(_onState));
    _device = deviceSignals()..listen(_onDevice, onCall: () => false);
  }

  /// Opens the connection as [credentials]' user, with their token, asking [backend] for a fresh
  /// one each time Stream says the last expired.
  ///
  /// Throws what Stream refused the connection with.
  static Future<ChatConnection> open(Backend backend, StreamCredentials credentials) async {
    String? unused = credentials.token;
    final renew = backend.streamTokenRenewer(credentials.token);
    final tokens = TokenManager(
      userId: credentials.user.id,
      tokenProvider: TokenProvider.dynamic((_) async {
        final String token;
        try {
          token = unused ?? await renew();
        } on Object catch (error) {
          // Only the network failing is worth another attempt. The app refusing to give one, as
          // when its own session expired, is a refusal, which the connection says.
          final temporary =
              isOfflineError(error) ||
              error is RouterException && (error.status >= 500 || error.status == 429);
          if (!temporary) rethrow;
          throw StreamNetworkException(
            message: 'could not get a token for Stream Chat',
            cause: error,
          );
        }
        unused = null;
        return UserToken(token);
      }),
    );
    final connection = ChatConnection._(
      backend.chatUrl,
      credentials.apiKey,
      credentials.user,
      tokens,
    );
    try {
      await connection._open();
    } catch (_) {
      await connection.dispose();
      rethrow;
    }
    return connection;
  }

  /// How often the socket says it is there.
  @visibleForTesting
  static Duration pingInterval = WebSocketHealthMonitor.defaultPingInterval;

  /// How long an unanswered health check is waited on before the socket is taken for gone.
  @visibleForTesting
  static Duration pongTimeout = WebSocketHealthMonitor.defaultPongTimeout;

  // Stream Chat, the socket's and the queries' host.
  final Uri _chatUrl;
  final String _apiKey;
  final StreamUser _user;
  final TokenManager _tokens;

  late final StreamWebSocketClient _ws;
  late final ConnectionRecoveryHandler _recovery;
  late final Dio _http;
  late final DeviceSignals _device;

  final _reconnection = _PausableReconnectionPolicy();
  final _signals = StreamController<ChatSignal>.broadcast();
  final _following = <StreamSubscription<Object?>>[];

  // The attempt everyone asking for the connection waits on, while one is under way.
  Future<String>? _opening;

  // The token the attempt under way was opened with, which its first frame presents.
  UserToken? _attemptToken;

  // Whether the user's full details still go with the next attempt: only until one opens.
  var _includeUserDetails = true;

  // The socket last told to the channels.
  String? _announced;

  // How many `ChatChannel`s follow each Stream channel, so the last one to go stops watching it.
  final _followers = <ChannelId, int>{};

  // Each Stream channel's stop-watching on its way, with the socket it stops, which a watch of
  // the same channel over that socket waits for: Stream taking the stop after the watch would
  // leave the channel unwatched.
  final _unwatching = <ChannelId, ({String connectionId, Future<void> done})>{};

  // Whether the attempt under way gave up on a refusal, which another attempt cannot get past.
  var _refused = false;

  // How many sockets in a row were refused as expired once open again by the recovery, which
  // renews the token itself: the second is the token refused again after it was renewed.
  var _expiredInARow = 0;

  var _disposed = false;
  final _closed = Completer<void>();

  // The app is in the background, or the network gone: a socket closed meanwhile waits for them.
  var _inBackground = false;
  var _offline = false;
  Completer<void>? _back;
  Timer? _keepAlive;
  Timer? _settling;

  /// What the connection hears from here on: each socket that opens, and every event.
  Stream<ChatSignal> get signals => _signals.stream;

  /// The id of the socket open now, or null while there is none.
  String? get connectionId => switch (_ws.connectionState.value) {
    Connected(:final healthCheck) => healthCheck.connectionId,
    _ => null,
  };

  /// What Stream refused the connection with for good, until a channel next asks for it.
  ///
  /// Null while the socket is open, opening, or being opened again.
  StreamException? get failure => switch (_ws.connectionState.value) {
    Disconnected(:final source)
        when !_recovery.isRecovering && !source.isReconnectable && source is! UserInitiated =>
      source.exception,
    _ => null,
  };

  /// The id of the open socket, once there is one, waiting while it opens, which may be until the
  /// app comes back. A connection Stream refused for good, or that was closed, is opened again.
  /// Throws a [StreamNetworkException] while the network is gone and the socket closed, and a
  /// [ConfigurationException] once [dispose]d.
  Future<String> connected() async {
    while (true) {
      if (_disposed) throw letGo;
      final state = _ws.connectionState.value;
      switch (state) {
        case Connected(:final healthCheck) when healthCheck.connectionId != null:
          return healthCheck.connectionId!;
        case Connecting() || Authenticating() || Disconnecting() || Connected():
          await Future.any([_ws.connectionState.settled, _closed.future]);
        // Paused, the recovery gives up when its wait ends, without a state to say so.
        case Disconnected() when _recovery.isRecovering && !_reconnection.isPaused:
          await Future.any([_ws.connectionState.firstWhere((it) => it != state), _closed.future]);
        case Initialized() || Disconnected():
          if (_offline) {
            throw StreamNetworkException(message: 'the network is unreachable');
          }
          if (_back case final back?) {
            await Future.any([back.future, _closed.future]);
            continue;
          }
          return _open();
      }
    }
  }

  /// A channel follows [cid] from here on.
  void join(ChannelId cid) => _followers.update(cid, (count) => count + 1, ifAbsent: () => 1);

  /// A channel following [cid] went. Once none does, Stream is told to stop sending its events
  /// over the socket open now: once, at best, since a socket that closes watches nothing.
  void leave(ChannelId cid) {
    final left = (_followers[cid] ?? 0) - 1;
    if (left > 0) {
      _followers[cid] = left;
      return;
    }
    _followers.remove(cid);
    final connectionId = this.connectionId;
    if (connectionId == null || _disposed) return;
    final before = _unwatching[cid]?.done;
    late final Future<void> done;
    done = () async {
      await before;
      try {
        await _post(cid, 'stop-watching', const {}, connectionId: connectionId);
      } on Object {
        // A socket that closed meanwhile watches nothing, and one still open is closed in time.
      }
      if (identical(_unwatching[cid]?.done, done)) _unwatching.remove(cid);
    }();
    _unwatching[cid] = (connectionId: connectionId, done: done);
  }

  /// Asks for channel [cid] (`POST /api/v2/chat/channels/{type}/{id}/query`) with [body] and, to
  /// watch it, the socket [connectionId] it is watched over.
  ///
  /// A token Stream says has expired is renewed, and the query asked once more. Throws the
  /// [StreamException] Stream answered with, or an [UnreadableException] for an answer that is
  /// not JSON.
  Future<List<ChannelMessage>> query(
    ChannelId cid,
    Map<String, Object?> body, {
    String? connectionId,
  }) async {
    if (_unwatching[cid] case (
      connectionId: final stopping,
      :final done,
    ) when connectionId != null && stopping == connectionId) {
      // Watched only once Stream took the stop of a channel that went before.
      await done;
    }
    return ChannelMessage.page(await _post(cid, 'query', body, connectionId: connectionId));
  }

  /// Closes the socket for good and ends every channel's signals. Nothing is opened again.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _closed.complete();
    _device.cancel();
    _keepAlive?.cancel();
    _settling?.cancel();
    for (final subscription in _following) {
      unawaited(subscription.cancel());
    }
    _followers.clear();
    _unwatching.clear();
    await _recovery.dispose();
    await _ws.dispose();
    _http.close(force: true);
    await _signals.close();
  }

  // Sends [body] to channel [cid]'s [action] (`POST /api/v2/chat/channels/{type}/{id}/{action}`),
  // with the socket it is for, and answers what Stream answered.
  Future<Object?> _post(
    ChannelId cid,
    String action,
    Map<String, Object?> body, {
    String? connectionId,
  }) async {
    try {
      final answer = await _http.post<Object?>(
        '/${Uri(pathSegments: ['api', 'v2', 'chat', 'channels', cid.type, cid.id, action]).path}',
        data: body,
        queryParameters: {'api_key': _apiKey, 'connection_id': ?connectionId},
        options: Options(headers: {'X-Stream-Client': streamClient}),
      );
      return answer.data;
    } on StreamDioException catch (failed) {
      Error.throwWithStackTrace(failed.exception, failed.stackTrace);
    }
  }

  /// Why a channel watched over a connection that was [dispose]d stopped following.
  static const letGo = ConfigurationException(
    'the chat connection was closed: the user signed out or changed, or the Stream clients were '
    'disconnected',
  );

  // Opens the socket, shared by everyone asking meanwhile, answering its id.
  Future<String> _open() => _opening ??= _attempt().whenComplete(() => _opening = null);

  // Opens the socket, trying once more with a new token when an expired one is refused.
  Future<String> _attempt() async {
    var canRenew = true;
    _refused = false;
    if (!_inBackground) _reconnection.resume();
    while (true) {
      if (_disposed) throw letGo;
      // Not awaited: the state has moved on by the time this returns, so the closure waited on
      // below cannot be the one this attempt replaces.
      unawaited(_ws.connect());
      final state = await Future.any([
        _ws.connectionState.settled,
        _closed.future.then((_) => null),
      ]);
      switch (state) {
        case Connected(:final healthCheck):
          return healthCheck.connectionId!;
        case Disconnected(:final source):
          // The next attempt loads a new token in place of the refused one.
          final expired = switch (source) {
            ServerInitiated(error: StreamApiException(isTokenExpired: true)) => true,
            _ => false,
          };
          if (canRenew && expired) {
            canRenew = false;
            continue;
          }
          // A disconnect made here, for the app or the network gone, waits for them to be back.
          if (source is UserInitiated && _back != null) {
            await Future.any([_back!.future, _closed.future]);
            // A token renewed before the wait may have expired during it.
            canRenew = true;
            continue;
          }
          // A drop opening it again could get past, such as the network not back yet, is no
          // refusal, but a token refused again after it was renewed is.
          if (source is! UserInitiated && (expired || !source.isReconnectable)) {
            _refused = true;
            // The recovery would only renew it again, to be refused again.
            _reconnection.pause();
            _fail(source.exception);
          }
          Error.throwWithStackTrace(source.exception, source.stackTrace ?? StackTrace.current);
        default:
          throw letGo;
      }
    }
  }

  // Tells every channel the connection was refused for good, unless it was closed.
  void _fail(StreamException failure) {
    if (!_signals.isClosed) _signals.add(ChatFailed(failure));
  }

  // The address of one attempt. The token is loaded here, before the socket opens, so its first
  // frame goes out as soon as it is open; this is also where a refused token is replaced.
  Future<WebSocketOptions> _buildOptions(StreamApiException? previousError) async {
    if (previousError?.isTokenExpired ?? false) _tokens.expireToken();
    final token = _attemptToken = await _tokens.getToken();
    final address = _chatUrl.replace(
      scheme: _chatUrl.scheme == 'http' ? 'ws' : 'wss',
      pathSegments: ['api', 'v2', 'connect'],
    );
    return WebSocketOptions(
      url: address.toString(),
      queryParameters: {
        'api_key': _apiKey,
        'stream-auth-type': token.authType.headerValue,
        'X-Stream-Client': streamClient,
      },
    );
  }

  // Authenticates an open socket with its first frame, presenting the token [_buildOptions]
  // opened it for, so the frame is never held back by another load.
  Future<void> _authenticate(WsRequestSender send, StreamApiException? previousError) async {
    final token = _attemptToken ?? await _tokens.getToken();
    final user = _user;
    send(
      WsAuthMessageRequest(
        products: const ['chat'],
        token: token.rawValue,
        userDetails: _includeUserDetails
            ? ConnectUserDetailsRequest(id: user.id, name: user.name, image: user.image)
            : ConnectUserDetailsRequest(id: user.id),
      ),
    ).getOrThrow();
  }

  void _onFrame(WsEvent frame) {
    if (frame is ChatEvent && !_signals.isClosed) _signals.add(ChatEventSignal(frame));
  }

  void _onState(WebSocketConnectionState state) {
    // Refused for good while it was open, rather than by an attempt of its own, which says so
    // itself once it gives up.
    if (state is Disconnected && _opening == null) {
      if (failure case final failure?) _fail(failure);
      if (state.source case ServerInitiated(error: StreamApiException(isTokenExpired: true))) {
        if (++_expiredInARow == 2) {
          _reconnection.pause();
          _fail(state.source.exception);
        }
      }
    }
    if (state case Connected(:final healthCheck)) {
      _expiredInARow = 0;
      final id = healthCheck.connectionId;
      // Sent until a connection opens with them: Stream holds them from then on.
      _includeUserDetails = false;
      if (id == null || id == _announced || _signals.isClosed) return;
      _announced = id;
      _signals.add(ChatConnected(id));
    }
  }

  // The app and the network: in the background the socket is kept a while and not opened again,
  // and while the network is gone it is closed.
  void _onDevice(DeviceSignal signal) {
    switch (signal) {
      case Watching(appShown: false) || Background():
        _onBackground();
      case Foreground():
        _onForeground();
      case NetworkLost():
        _settle(() {
          _offline = true;
          _away();
          unawaited(_close());
        });
      case NetworkAvailable():
        _settle(() {
          _offline = false;
          _comeBack();
        });
      case Watching() || GraceOver() || Settled():
        break;
    }
  }

  void _onBackground() {
    if (_inBackground) return;
    _inBackground = true;
    _away();
    // A socket the OS closes meanwhile is not opened again while it cannot be used.
    _reconnection.pause();
    _keepAlive?.cancel();
    _keepAlive = Timer(chatBackgroundKeepAlive, () => unawaited(_close()));
  }

  void _onForeground() {
    if (!_inBackground) return;
    _inBackground = false;
    _keepAlive?.cancel();
    _reconnection.resume();
    _comeBack();
  }

  void _settle(void Function() then) {
    _settling?.cancel();
    _settling = Timer(chatNetworkDebounce, then);
  }

  void _away() => _back ??= Completer<void>();

  // Back once the app is shown and the network there, opening the socket again if it is closed.
  void _comeBack() {
    if (_inBackground || _offline || _disposed) return;
    _back?.complete();
    _back = null;
    // Opened now rather than when a wait to open it again ends, as one dropped meanwhile would.
    if (_ws.connectionState.value case Initialized() || Disconnected() || Disconnecting()) {
      unawaited(_reopen());
    }
  }

  // Opens the socket again, and again after a wait while the attempts fail in a way another could
  // get past, as a timeout or a server error does. A refusal says so to the channels instead, and
  // going away again or [dispose] ends it.
  Future<void> _reopen() async {
    final retries = RetryStrategy();
    while (!_disposed && !_inBackground && !_offline) {
      try {
        await _open();
        return;
      } on Object {
        if (_disposed || _refused) return;
        await Future.any([Future<void>.delayed(retries.getDelayAfterTheFailure()), _closed.future]);
      }
    }
  }

  // Closes the socket, and calls off opening one that dropped again while it cannot be used.
  Future<void> _close() async {
    if (_disposed) return;
    switch (_ws.connectionState.value) {
      case Initialized():
        return;
      case Disconnected() when !_recovery.isRecovering:
        return;
      default:
        await _ws.disconnect();
    }
  }
}

/// The waits between attempts to open the socket again, started over only once a socket stayed
/// open 10 s. Each socket that opens asks to start over; one Stream closes sooner is one more
/// failure, so the waits grow rather than opening it again at once, again and again.
@visibleForTesting
final class SteadyRetryStrategy implements RetryStrategy {
  /// Creates a [SteadyRetryStrategy] that reads the time from [elapsed], a clock running since
  /// it was made, in place of its own.
  SteadyRetryStrategy({Duration Function()? elapsed}) : _elapsed = elapsed ?? _stopwatch();

  static Duration Function() _stopwatch() {
    final clock = Stopwatch()..start();
    return () => clock.elapsed;
  }

  static const _steadyAfter = Duration(seconds: 10);

  final _waits = DefaultRetryStrategy();
  final Duration Function() _elapsed;
  Duration? _openedAt;

  @override
  int get consecutiveFailuresCount => _waits.consecutiveFailuresCount;

  @override
  void incrementConsecutiveFailures() => _waits.incrementConsecutiveFailures();

  @override
  void resetConsecutiveFailures() => _openedAt = _elapsed();

  @override
  Duration getNextRetryDelay() {
    if (_openedAt case final openedAt? when _elapsed() - openedAt >= _steadyAfter) {
      _waits.resetConsecutiveFailures();
    }
    _openedAt = null;
    return _waits.getNextRetryDelay();
  }
}

// A policy that can be switched off, for while a socket opened again would go unused.
final class _PausableReconnectionPolicy implements AutomaticReconnectionPolicy {
  var _paused = false;

  bool get isPaused => _paused;

  void pause() => _paused = true;

  void resume() => _paused = false;

  @override
  bool canBeReconnected() => !_paused;
}
