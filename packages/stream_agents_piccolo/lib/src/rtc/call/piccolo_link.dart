import 'dart:async';
import 'dart:developer' as developer;

import 'package:meta/meta.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_voice_internal/engine.dart';
import 'package:stream_piccolo_flutter/stream_piccolo_flutter.dart';

import 'piccolo_connection.dart';

/// One connection to a media server over PiccoloRTC.
///
/// PiccoloRTC follows a change of network and resumes the connection itself. The connection is
/// over once it closes, asks for a new token or reports a failure it does not get over, for the
/// call to ask Stream Video for another.
final class PiccoloLink implements PiccoloConnection {
  /// Creates a connection to the media server of [credentials] for the call [cid], not joined yet,
  /// on the plugin's call that [make] builds. Throws an [UnreadableException] for a server with no
  /// address.
  PiccoloLink(
    CallCredentials credentials, {
    required String cid,
    required bool muted,
    PiccoloCall Function(PiccoloCallConfig config) make = PiccoloCall.new,
  }) : _edge = credentials.sfuName {
    _call = make(
      PiccoloCallConfig(
        url: _addressOf(credentials),
        callCid: cid,
        auth: PiccoloAuth.provider((reason) => _token(credentials.sfuToken, reason)),
        maxRetries: _maxRetries,
        requireMediaCapable: true,
        // The agent's speech-to-text expects audio during pauses too.
        audio: PiccoloAudioConfig(dtx: false, startMuted: muted),
      ),
    );
    _attach.future.ignore();
  }

  /// Makes the connections of a call out of the plugin.
  static const PiccoloConnector connector = _PiccoloLinks();

  /// How long the media server has to take a join.
  @visibleForTesting
  static Duration attachTimeout = const Duration(seconds: 10);

  /// How often the same media server is tried again in a row, so that one that is gone closes the
  /// connection rather than being dialled for good.
  static const _maxRetries = 5;

  /// How long a join that failed waits for the close that says why, which can arrive after it.
  static const _closeGrace = Duration(milliseconds: 200);

  late final PiccoloCall _call;
  final String _edge;
  final _attach = Completer<void>();
  StreamSubscription<CallEvent>? _events;
  StreamSubscription<PiccoloCallState>? _muteWatch;
  var _attached = false;
  var _tokenRequests = 0;

  /// Why the connection is over, once it is.
  ConnectionEnd? _end;

  /// What happened after the join and before anybody listened.
  ConnectionEnd? _pendingEnd;
  var _pendingRemoteMute = false;
  void Function(ConnectionEnd end)? _onEnd;
  void Function()? _onRemoteMute;

  /// What the microphone is still to be changed to, and the work changing it.
  bool? _muting;
  Future<void>? _mutingWork;

  /// The media server's host and port, which is all PiccoloRTC takes of its address.
  static String _addressOf(CallCredentials credentials) {
    for (final address in [credentials.sfuWsEndpoint, credentials.sfuUrl]) {
      final url = Uri.tryParse(address);
      if (url == null || url.host.isEmpty) {
        continue;
      }
      final host = url.host.contains(':') ? '[${url.host}]' : url.host;
      final port = url.hasPort ? url.port : (url.isScheme('http') || url.isScheme('ws') ? 80 : 443);
      return '$host:$port';
    }
    throw const UnreadableException(
      "Stream Video's answer to joining the call: its SFU has no address",
    );
  }

  /// What [event] means for a connection to the media server [edge], or null when it goes on.
  static ConnectionEnd? _endOf(CallEvent event, {required String edge}) {
    final from = edge.isEmpty ? null : edge;
    return switch (event) {
      ClosedEvent(code: CloseCode.leave || CloseCode.callEnded) => const ConnectionOver(),
      ClosedEvent(:final code, :final reason) when _refusals[code] != null => ConnectionOver(
        CallFailedException(
          'the SFU closed the call (${_refusals[code]})'
          '${reason.isEmpty || reason == _refusals[code] ? '' : ': $reason'}',
        ),
      ),
      ClosedEvent(code: CloseCode.drain, :final reason) => ConnectionMoved(
        reason,
        migratingFrom: from,
      ),
      ClosedEvent(:final reason) => ConnectionLost(reason),
      ErrorEvent(code: 'mic_permission_denied') => const ConnectionOver(microphoneNotAllowed),
      ErrorEvent(code: 'audio_start_failed', :final message) => ConnectionOver(
        TransportException(event, description: 'the audio could not be started: $message'),
      ),
      ErrorEvent(code: 'migrate_host_denied', :final message) => ConnectionMoved(
        message,
        migratingFrom: from,
      ),
      ErrorEvent(
        code: 'media_unavailable' || 'subscribe_failed' || 'transport_failed',
        :final message,
      ) =>
        ConnectionLost(message),
      _ => null,
    };
  }

  /// The closes that say this device may not be on the call, by the name the media server gives
  /// each.
  static const _refusals = {
    CloseCode.kicked: 'kicked',
    CloseCode.forbidden: 'forbidden',
    CloseCode.unauthorized: 'unauthorized',
    CloseCode.callFull: 'call_full',
    CloseCode.e2eeRequired: 'e2ee_required',
    CloseCode.replaced: 'replaced',
    CloseCode.invalid: 'invalid',
  };

  @override
  Stream<({double agent, double user})> get levels =>
      _call.audio.levels.map((levels) => (agent: levels.rx, user: levels.tx));

  @override
  bool get isMuted => _call.audio.state.isMuted;

  @override
  Future<void> join() async {
    _events = _call.events.listen(_handle);
    unawaited(_call.join().then((_) => _markAttached(), onError: _joinFailed));
    final timeout = Timer(
      attachTimeout,
      () => _finish(
        ConnectionLost('the SFU did not answer the join in ${attachTimeout.inSeconds} s'),
      ),
    );
    try {
      await _attach.future;
    } finally {
      timeout.cancel();
    }
  }

  Future<void> _joinFailed(Object error, StackTrace stackTrace) async {
    if (error is! PiccoloException) {
      developer.log(
        'joining ${_edge.isEmpty ? 'the SFU' : _edge} threw',
        name: 'stream_agents_piccolo',
        error: error,
        stackTrace: stackTrace,
      );
    }
    await Future<void>.delayed(_closeGrace);
    _finish(
      ConnectionLost(switch (error) {
        PiccoloException(:final message?) => message,
        _ => '$error',
      }),
    );
  }

  @override
  void listen({
    required void Function(ConnectionEnd end) onEnd,
    required void Function() onRemoteMute,
  }) {
    _onEnd = onEnd;
    _onRemoteMute = onRemoteMute;
    if (_pendingRemoteMute) {
      _pendingRemoteMute = false;
      _remoteMuted();
    }
    if (_pendingEnd case final end?) {
      _pendingEnd = null;
      onEnd(end);
    }
  }

  @override
  void stopListening() {
    _onEnd = null;
    _onRemoteMute = null;
    _pendingEnd = null;
    _pendingRemoteMute = false;
    unawaited(_muteWatch?.cancel());
    _muteWatch = null;
  }

  /// One change at a time, so that an unmute still on its way cannot undo a mute.
  @override
  Future<void> setMuted(bool muted) {
    _muting = muted;
    return _mutingWork ??= _changeMicrophone();
  }

  Future<void> _changeMicrophone() async {
    var changing = false;
    try {
      for (var next = _muting; next != null; next = _muting) {
        changing = next;
        await _call.audio.setMuted(muted: next);
        if (_muting == next) {
          _muting = null;
        }
      }
    } on PiccoloException catch (error) {
      throw TransportException(
        error,
        description:
            'the microphone could not be ${changing ? 'turned off' : 'opened'}: '
            '${error.message ?? error.code}',
      );
    } finally {
      _muting = null;
      _mutingWork = null;
    }
  }

  @override
  Future<void> setSpeakerEnabled(bool enabled) async {
    try {
      await _call.audio.setRoute(enabled ? AudioRoute.speaker : AudioRoute.earpiece);
    } on PiccoloException catch (error) {
      throw TransportException(
        error,
        description: 'the audio output could not be changed: ${error.message ?? error.code}',
      );
    }
  }

  @override
  Future<void> leave() => _leaving ??= _leave();

  Future<void>? _leaving;

  Future<void> _leave() async {
    _muting = null;
    stopListening();
    _finish(const ConnectionLost('the connection was left'));
    await _events?.cancel();
    try {
      await _call.leave();
    } on PiccoloException catch (error, stackTrace) {
      developer.log(
        'the connection to ${_edge.isEmpty ? 'the SFU' : _edge} was not left cleanly',
        name: 'stream_agents_piccolo',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  /// The token of the join, and none for a later request: the media server wants a new one, which
  /// only joining again through Stream Video gives.
  String? _token(String token, String? reason) {
    // Android does not say why it asks. Its first request is the join's.
    final isJoin = reason == null ? _tokenRequests == 0 : reason == 'join';
    _tokenRequests++;
    if (isJoin) {
      return token;
    }
    _finish(
      ConnectionMoved(
        'the SFU asked for a new token${reason == null ? '' : ' ($reason)'}',
        migratingFrom: reason == 'handover_join' && _edge.isNotEmpty ? _edge : null,
      ),
    );
    return null;
  }

  void _handle(CallEvent event) {
    if (_end != null) {
      return;
    }
    switch (event) {
      case AttachedEvent():
        _markAttached();
      case RemoteMutedEvent():
        _remoteMuted();
      default:
        if (_endOf(event, edge: _edge) case final end?) {
          _finish(end);
        } else if (event case ErrorEvent(:final code, :final message)) {
          // The call goes on, and a developer looking for a fault should see it.
          developer.log(
            'the connection to ${_edge.isEmpty ? 'the SFU' : _edge} reported $code: $message',
            name: 'stream_agents_piccolo',
          );
        }
    }
  }

  void _markAttached() {
    if (_end == null && !_attached) {
      _attached = true;
      _attach.complete();
    }
  }

  /// Ends the connection with [end], which fails a join under way and is otherwise told to whoever
  /// listens, now or once they do. Only the first end counts.
  void _finish(ConnectionEnd end) {
    if (_end != null) {
      return;
    }
    _end = end;
    if (!_attached) {
      _attach.completeError(end, StackTrace.current);
    } else if (_onEnd case final onEnd?) {
      onEnd(end);
    } else {
      _pendingEnd = end;
    }
  }

  void _remoteMuted() {
    if (_onRemoteMute == null) {
      _pendingRemoteMute = true;
      return;
    }
    if (_call.audio.state.isMuted) {
      _tellRemoteMute();
      return;
    }
    // The state that says the microphone went off can arrive after the event.
    unawaited(_muteWatch?.cancel());
    _muteWatch = _call.states
        .where((state) => state.audio.isMuted)
        .timeout(const Duration(seconds: 1), onTimeout: (sink) => sink.close())
        .take(1)
        .listen((_) => _tellRemoteMute());
  }

  void _tellRemoteMute() {
    // An unmute on its way would undo it.
    if (_muting != null) {
      _muting = true;
    }
    _onRemoteMute?.call();
  }
}

final class _PiccoloLinks implements PiccoloConnector {
  const _PiccoloLinks();

  @override
  Future<bool> requestMicrophone() async {
    try {
      return await PiccoloCall.requestMicrophonePermission();
    } on PiccoloException catch (error) {
      throw TransportException(
        error,
        description: 'the microphone could not be asked for: ${error.message ?? error.code}',
      );
    }
  }

  @override
  PiccoloConnection connect(
    CallCredentials credentials, {
    required String cid,
    required bool muted,
  }) => PiccoloLink(credentials, cid: cid, muted: muted);
}
