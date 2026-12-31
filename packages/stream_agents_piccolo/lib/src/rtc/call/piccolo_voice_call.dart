// Sibling Flutter package bridging internal hooks in stream_agents_core.
// ignore_for_file: invalid_use_of_internal_member

import 'dart:async';
import 'dart:developer' as developer;
import 'dart:math' as math;

import 'package:meta/meta.dart';
import 'package:stream_agents_core/internal.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_voice_internal/engine.dart';

import 'piccolo_connection.dart';
import 'piccolo_link.dart';

/// The call a voice session is on, as this device is on it over PiccoloRTC: its microphone sent to
/// the call, and the agent's audio played.
///
/// A call that loses its media server, or is told to move off it, joins again on its own.
final class PiccoloVoiceCall implements VoiceCallJoining {
  /// Creates a call that is not joined yet, for [_host], on the connections [_connector] makes.
  PiccoloVoiceCall({
    required this.callType,
    required this.callId,
    required this._host,
    this._connector = PiccoloLink.connector,
  });

  @override
  final String callType;

  @override
  final String callId;

  @override
  String get cid => '$callType:$callId';

  @override
  void Function(AgentsException? failure)? onEnded;

  @override
  bool Function() isWanted = () => true;

  @override
  void Function()? onAppClosed;

  @override
  void Function()? onRemoteMute;

  /// The agent and this device, each speaking as the audio played and sent says, once joined.
  @override
  StateEmitter<List<VoiceParticipant>> get participants => _participants;

  final CallHost _host;
  final PiccoloConnector _connector;
  late final _coordinator = CallCoordinator(_host, isOver: () => _over);
  final _participants = MutableStateEmitter<List<VoiceParticipant>>(const []);

  /// The same for every join of this call, so Stream counts one device however often it rejoins.
  final _unifiedSessionId = randomUuid();
  String? _location;

  /// The connection the call is on, while it is on one.
  PiccoloConnection? _link;

  /// The connection a join or a rejoin is opening.
  PiccoloConnection? _connecting;

  /// The connections being left, which leaving the call waits for.
  final _dropping = <Future<void>>{};
  StreamSubscription<({double agent, double user})>? _levels;
  final _clock = Stopwatch()..start();
  final _agentMeter = _VoiceMeter(audible: 0.04);
  final _userMeter = _VoiceMeter(audible: 0.02);

  var _muted = false;

  /// Where the audio plays, once the app said: the loudspeaker, or the earpiece.
  bool? _speaker;
  var _joined = false;
  var _rejoining = false;
  var _over = false;
  final _left = Completer<void>();

  /// When the connection the call is on was made.
  Duration _linkedAt = Duration.zero;

  /// How many connections in a row failed or went before [steadyAfter].
  var _failures = 0;

  /// How often a join under way follows the media server elsewhere.
  static const _maxMoves = 3;

  /// How long a connection has to stay before the next loss is joined again at once.
  @visibleForTesting
  static Duration steadyAfter = const Duration(seconds: 10);

  /// How long to wait before joining again after `failures` connections in a row failed or did not
  /// stay.
  @visibleForTesting
  static Duration Function(int failures) rejoinWait = _growingWait;

  static final _random = math.Random();

  /// Not at all after none, then about two seconds longer for each, up to 25 s. Picked at random
  /// around that, so that the devices one media server dropped do not all come back at once.
  static Duration _growingWait(int failures) {
    if (failures <= 0) {
      return Duration.zero;
    }
    const longest = 25.0;
    final most = math.min(0.5 + failures * 2, longest);
    final least = math.min(math.max(0.25, (failures - 1) * 2.0), longest);
    final seconds = least + _random.nextDouble() * (most - least);
    return Duration(milliseconds: (seconds * 1000).round());
  }

  late final DeviceSignals _signals = _host.deviceSignals();
  Completer<void>? _offline;
  var _networkSaid = false;

  /// Joins once: a second join ends as the first does, and one after the call is over throws what
  /// ended it, or a [CallFailedException] when it was left or could not be joined. The person is
  /// asked for the microphone first, also when [muted], and a join without it throws a
  /// [TransportException].
  @override
  Future<void> join({required bool muted}) {
    if (_over) {
      return Future.error(
        _endedWith ?? const CallFailedException('this call is over: join it again with a new one'),
        StackTrace.current,
      );
    }
    return _joining ??= _join(muted: muted);
  }

  Future<void>? _joining;

  Future<void> _join({required bool muted}) async {
    _muted = muted;
    PiccoloConnection? link;
    try {
      // Leaving stops it at once, whatever it is waiting for: what it opened it closes by itself.
      link = await Future.any([_open(), _left.future.then((_) => null)]);
    } on Object catch (error) {
      final failure = _endedWith ?? _failureOf(error);
      await leave();
      throw failure;
    }
    if (_over || link == null) {
      if (link != null) {
        unawaited(_drop(link));
      }
      throw _endedWith ?? const CallFailedException('the call was left');
    }
    _joined = true;
    _keepInBackground();
    _signals.listen(_onDevice, onCall: () => true);
    _take(link);
    // Ended by what the connection had to say since it joined.
    if (_over) {
      throw _endedWith ?? const CallFailedException('The call has ended.');
    }
  }

  Future<PiccoloConnection> _open() async {
    if (!await _connector.requestMicrophone()) {
      throw microphoneNotAllowed;
    }
    return _connect();
  }

  void _keepInBackground() {
    if (!_over) {
      CallService.instance.hold(this, onAppClosed: () => onAppClosed?.call());
    }
  }

  static AgentsException _failureOf(Object error) => switch (error) {
    JoinRefused(:final failure) => failure,
    ConnectionOver(:final failure) => failure ?? const CallFailedException('The call has ended.'),
    ConnectionLost(:final reason) => CallFailedException(reason),
    _ => AgentsException.reporting(error),
  };

  @override
  bool get isOver => _over;

  /// As [setMuted] was last asked and the microphone is, or muted once the media server muted this
  /// device.
  @override
  bool get isMuted => _muted;

  @override
  Future<void> setMuted(bool muted) async {
    _muted = muted;
    if (!_joined || _over) {
      return;
    }
    _tellParticipants();
    final link = _link;
    if (link == null) {
      return;
    }
    try {
      await link.setMuted(muted);
    } on Object {
      // On a connection that went meanwhile, the next one is made as asked.
      if (!identical(link, _link)) {
        return;
      }
      _muted = link.isMuted;
      _tellParticipants();
      rethrow;
    }
  }

  @override
  Future<void> setSpeakerEnabled(bool enabled) async {
    _speaker = enabled;
    await _link?.setSpeakerEnabled(enabled);
  }

  /// The first leave wins. A later one waits for it to finish, and succeeds also when it threw.
  @override
  Future<void> leave() {
    if (_leaving case final leaving?) {
      return leaving.then((_) {}, onError: (_) {});
    }
    return _leaving = _leave();
  }

  Future<void>? _leaving;

  Future<void> _leave() async {
    _over = true;
    _left.complete();
    _signals.cancel();
    _offline?.complete();
    _offline = null;
    final link = _link;
    final connecting = _connecting;
    _link = null;
    _connecting = null;
    link?.stopListening();
    unawaited(_levels?.cancel());
    _levels = null;
    unawaited(_participants.close());
    try {
      await Future.wait([?link?.leave(), ?connecting?.leave(), ..._dropping]);
    } finally {
      CallService.instance.release(this);
    }
  }

  // Joining.

  /// Asks for a media server and joins it. The connection is the call's once [_take] has it.
  ///
  /// A join the media server sends elsewhere goes there, up to [_maxMoves] times, until the call
  /// was joined once: after that the rejoin decides.
  Future<PiccoloConnection> _connect({String? migratingFrom}) async {
    var from = migratingFrom;
    for (var moves = 0; ; moves++) {
      _checkCurrent();
      final location = _location ??= await _coordinator.getLocation();
      _checkCurrent();
      final credentials = await _coordinator.join(
        type: callType,
        id: callId,
        location: location,
        unifiedSessionId: _unifiedSessionId,
        migratingFrom: from,
      );
      _checkCurrent();
      final link = _connecting = _connector.connect(credentials, cid: cid, muted: _muted);
      try {
        await link.join();
        _checkCurrent();
        return link;
      } on Object catch (error) {
        await _drop(link);
        if (error is! ConnectionMoved || _joined || _over || moves == _maxMoves) {
          rethrow;
        }
        from = error.migratingFrom;
      } finally {
        if (identical(_connecting, link)) {
          _connecting = null;
        }
      }
    }
  }

  void _checkCurrent() {
    if (_over) {
      throw const CallFailedException('the call was left');
    }
  }

  /// Makes [link] the call's: listens to it, and brings it to what was asked for while it was
  /// being joined.
  void _take(PiccoloConnection link) {
    _link = link;
    _linkedAt = _clock.elapsed;
    _levels = link.levels.listen(_onLevels);
    _tellParticipants();
    link.listen(
      onEnd: (end) => _onConnectionEnd(link, end),
      onRemoteMute: () {
        if (identical(link, _link)) {
          _muted = true;
          _tellParticipants();
          onRemoteMute?.call();
        }
      },
    );
    if (!identical(link, _link)) {
      return;
    }
    if (link.isMuted != _muted) {
      unawaited(link.setMuted(_muted).onError<Object>(_log('the microphone was not changed')));
    }
    if (_speaker case final speaker?) {
      unawaited(
        link.setSpeakerEnabled(speaker).onError<Object>(_log('the audio output was not picked')),
      );
    }
  }

  // Who is speaking.

  void _onLevels(({double agent, double user}) levels) {
    final now = _clock.elapsed;
    _tellParticipants(
      agent: _agentMeter.read(levels.agent, now),
      user: _muted ? null : _userMeter.read(levels.user, now),
    );
  }

  /// Says who is on the call, each speaking at their level, or silent when it is null.
  void _tellParticipants({double? agent, double? user}) => _participants.tryEmit([
    VoiceParticipant(
      isLocal: false,
      isAudioEnabled: true,
      isSpeaking: agent != null,
      audioLevel: agent ?? 0,
    ),
    VoiceParticipant(
      isLocal: true,
      isAudioEnabled: !_muted,
      isSpeaking: user != null,
      audioLevel: user ?? 0,
    ),
  ]);

  // Rejoining and ending.

  void _onConnectionEnd(PiccoloConnection link, ConnectionEnd end) {
    if (_over || !identical(link, _link)) {
      return;
    }
    switch (end) {
      case ConnectionOver(:final failure):
        unawaited(_endWith(failure));
      case ConnectionMoved(:final reason, :final migratingFrom):
        unawaited(_rejoin(reason, migratingFrom: migratingFrom));
      case ConnectionLost(:final reason):
        unawaited(_rejoin(reason));
    }
  }

  /// Joins the call again on a new connection, until one takes, the call is left or refused for
  /// good, or the agent has gone. It waits for the network however long that is away, and longer
  /// after each connection that failed or did not stay.
  Future<void> _rejoin(String reason, {String? migratingFrom}) async {
    final previous = _link;
    if (_over || previous == null || _rejoining) {
      return;
    }
    _rejoining = true;
    developer.log('$cid is joining again: $reason', name: 'stream_agents_piccolo');
    _link = null;
    previous.stopListening();
    unawaited(_levels?.cancel());
    _levels = null;
    // Nothing says who is speaking while the call is away.
    _tellParticipants();
    // A connection that went soon after it was made counts as a failure, so the waits grow: a
    // media server that takes every join and drops it is dialled less and less often.
    final wasShortLived = _clock.elapsed - _linkedAt < steadyAfter;
    if (!wasShortLived) {
      _failures = 0;
    }
    await _drop(previous);
    var from = migratingFrom;
    AgentsException failure = CallFailedException(reason);
    for (var attempt = 0; !_over; attempt++) {
      if (attempt > 0 || wasShortLived) {
        await Future.any([Future<void>.delayed(rejoinWait(_failures++)), _left.future]);
      }
      // Leaving the call ends the wait too.
      for (var offline = _offline; offline != null; offline = _offline) {
        await offline.future;
      }
      if (_over) {
        return;
      }
      if (!isWanted()) {
        failure = const CallFailedException('the agent is no longer on the call');
        break;
      }
      try {
        final link = await _connect(migratingFrom: from);
        if (_over) {
          unawaited(_drop(link));
          return;
        }
        _rejoining = false;
        _take(link);
        return;
      } on Object catch (error, stackTrace) {
        if (_over) {
          return;
        }
        _log('an attempt to join again failed')(error, stackTrace);
        failure = _failureOf(error);
        if (error case ConnectionOver(failure: null)) {
          _rejoining = false;
          return _endWith(null);
        }
        if (error is ConnectionOver || error is JoinRefused || error is ConfigurationException) {
          break;
        }
        if (error is ConnectionMoved) {
          from = error.migratingFrom;
        }
      }
    }
    if (_over) {
      return;
    }
    _rejoining = false;
    await _endWith(failure);
  }

  /// Leaves [link], which is not the call's, and has leaving the call wait for it.
  Future<void> _drop(PiccoloConnection link) {
    late final Future<void> leaving;
    leaving = link
        .leave()
        .onError<Object>(_log('a connection was not left cleanly'))
        .whenComplete(() => _dropping.remove(leaving));
    _dropping.add(leaving);
    return leaving;
  }

  /// For what a call goes on without, but a developer looking for a fault should see.
  void Function(Object, StackTrace) _log(String what) =>
      (error, stackTrace) => developer.log(
        '$cid: $what',
        name: 'stream_agents_piccolo',
        error: error,
        stackTrace: stackTrace,
      );

  /// A join under way fails with [failure] too.
  @override
  Future<void> end([AgentsException? failure]) => _endWith(failure);

  /// Why the call ended, when it did not end by [leave].
  AgentsException? _endedWith;

  Future<void> _endWith(AgentsException? failure) async {
    if (_over) {
      return leave();
    }
    _endedWith = failure;
    final onEnded = this.onEnded;
    try {
      await leave();
    } finally {
      onEnded?.call(failure);
    }
  }

  void _onDevice(DeviceSignal signal) {
    switch (signal) {
      case NetworkLost():
        // Not believed before it said there is one: the call was just joined over one. The
        // connection follows the network itself, so this only holds a rejoin back.
        if (_networkSaid) {
          _offline ??= Completer();
        }
      case NetworkAvailable():
        _networkSaid = true;
        _offline?.complete();
        _offline = null;
      case Foreground():
        _keepInBackground();
      default:
        break;
    }
  }
}

/// How loud one side of a call is, and whether it counts as talking.
final class _VoiceMeter {
  _VoiceMeter({required this.audible});

  /// The level, from 0 to 1, below which the voice counts as silent.
  final double audible;

  /// How long a voice counts as talking after it was last heard, so the gaps between words read as
  /// pauses rather than the end of what is being said.
  static const _hold = Duration(milliseconds: 600);

  Duration? _lastAudible;

  /// The voice's level from 0 to 1 for a measure of [rms], or null when it is not talking.
  double? read(double rms, Duration now) {
    // Scaled so that normal speech peaks near 1.
    final level = math.min(1, math.max(0, rms) * 4.2).toDouble();
    if (level > audible) {
      _lastAudible = now;
    }
    return switch (_lastAudible) {
      final last? when now - last < _hold => level,
      _ => null,
    };
  }
}
