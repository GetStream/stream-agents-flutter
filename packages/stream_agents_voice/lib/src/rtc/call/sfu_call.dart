// Sibling Flutter package bridging internal hooks in stream_agents_core.
// ignore_for_file: invalid_use_of_internal_member

import 'dart:async';
import 'dart:collection';
import 'dart:developer' as developer;

import 'package:meta/meta.dart';
import 'package:stream_agents_core/internal.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_webrtc_interface/stream_webrtc_interface.dart';

import '../voice_call.dart';
import 'call_coordinator.dart';
import 'call_host.dart';
import 'call_media.dart';
import 'call_service.dart';
import 'proto/event/events.pb.dart' as sfu_events;
import 'proto/models/models.pb.dart' as sfu_models;
import 'sfu_session.dart';
import 'sfu_signal_client.dart' show SfuRefused, randomUuid, retryBackoff;
import 'sfu_socket.dart';

/// Somebody on a call, as its media server sees them.
@immutable
final class VoiceParticipant {
  /// Creates a participant.
  const VoiceParticipant({
    required this.isLocal,
    this.isAudioEnabled = false,
    this.isSpeaking = false,
    this.audioLevel = 0,
  });

  /// Whether it is this device.
  final bool isLocal;

  /// Whether they send audio, and it is not muted.
  final bool isAudioEnabled;

  /// Whether they are heard talking.
  final bool isSpeaking;

  /// How loud they are, 0 to 1.
  final double audioLevel;

  @override
  bool operator ==(Object other) =>
      other is VoiceParticipant &&
      other.isLocal == isLocal &&
      other.isAudioEnabled == isAudioEnabled &&
      other.isSpeaking == isSpeaking &&
      other.audioLevel == audioLevel;

  @override
  int get hashCode => Object.hash(isLocal, isAudioEnabled, isSpeaking, audioLevel);
}

/// The call a voice session is on, as this device is on it: its microphone sent to the call, and
/// the agent's audio played.
///
/// A call that loses its media server, or is told to move off it, comes back on its own.
final class SfuCall implements VoiceCall {
  /// Creates a call that is not joined yet, for [_host] and with the WebRTC of [engine].
  SfuCall({
    required this.callType,
    required this.callId,
    required this._host,
    required WebRtcEngine engine,
  }) : _media = CallMedia(engine);

  @override
  final String callType;

  @override
  final String callId;

  @override
  String get cid => '$callType:$callId';

  /// Told once when the call ends without [leave]: with null when it ended for everybody, and with
  /// why otherwise.
  void Function(AgentsException? failure)? onEnded;

  /// Whether the call is worth joining again: without the agent, there is nobody to come back to.
  bool Function() isWanted = () => true;

  /// Told when the app is swiped away while [CallService] runs for the call.
  void Function()? onAppClosed;

  /// Everybody on the call.
  StateEmitter<List<VoiceParticipant>> get participants => _participants;

  final CallHost _host;
  final CallMedia _media;
  late final _coordinator = CallCoordinator(_host, isOver: () => _over);
  final _participants = MutableStateEmitter<List<VoiceParticipant>>(const []);
  final _bySession = <String, VoiceParticipant>{};

  /// The same for every join of this call, so Stream counts one device however often it rejoins.
  final _unifiedSessionId = randomUuid();

  /// The session the call is on, while it is on one.
  SfuSession? _session;

  /// The session a join or a reconnect is opening.
  SfuSession? _connecting;

  /// The session a reconnect recovers or replaces. Kept until that worked, so its audio goes on
  /// as long as it can.
  SfuSession? _replaced;

  /// Where the first join was sent, for its next tries, and the last session there was.
  CallCredentials? _credentials;
  String? _lastSessionId;
  var _attempts = 0;
  var _muted = false;
  var _reconnecting = false;

  /// What was lost while a reconnect was under way, and on which session, for the next try or for
  /// a reconnect after it.
  (SfuSession?, SessionLost)? _held;
  var _neverConnected = 0;
  var _over = false;
  final _left = Completer<void>();

  final _rejoins = _RateLimiter(maxAttempts: 10, window: const Duration(seconds: 120));
  final _longRejoins = _RateLimiter(maxAttempts: 20, window: const Duration(minutes: 30));
  static const _maxJoinAttempts = 3;
  static const _maxReconnectAttempts = 10;
  static const _maxNeverConnected = 2;
  static const _networkAvailabilityTimeout = Duration(minutes: 5);

  /// How long the network has to stay up before a new session is opened on it.
  @visibleForTesting
  static Duration rejoinStabilityWindow = const Duration(seconds: 3);

  late final DeviceSignals _signals = _host.deviceSignals();
  Completer<void>? _offline;

  /// How often the network went.
  var _drops = 0;

  /// Whether the device was on cellular alone, or null before it said.
  bool? _isCellular;

  /// Joins the call, creating it if the agent has not yet, and turns the microphone on unless
  /// [muted]. Throws what refused it; a call that throws is left.
  ///
  /// A call is joined once. While it is being joined and once it is, joining again changes nothing
  /// and ends as the first join does. After it is left or ended, or could not be joined, it throws
  /// a [CallFailedException].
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
    try {
      // Leaving stops it at once, whatever it is waiting for: what it opened it closes by itself.
      await Future.any([_tryConnect(), _left.future]);
    } on Object catch (error) {
      final failure = _endedWith ?? _failureOf(error);
      await leave('failure: ${failure.message}');
      throw failure;
    }
    if (_over) {
      throw _endedWith ?? const CallFailedException('the call was left');
    }
    _keepInBackground();
    _signals.listen(_onDevice, onCall: () => true);
  }

  void _keepInBackground() {
    if (!_over) {
      CallService.instance.hold(this, onAppClosed: () => onAppClosed?.call());
    }
  }

  /// Turns the microphone on, and has it go on in the background.
  Future<MediaStreamTrack> _openMicrophone() async {
    final track = await _media.microphone();
    _keepInBackground();
    return track;
  }

  static AgentsException _failureOf(Object error) => switch (error) {
    JoinRefused(:final failure) => failure,
    SessionEndedException(end: SessionOver(:final failure)) =>
      failure ?? const CallFailedException('The call has ended.'),
    SessionEndedException(end: SessionLost(:final reason)) => CallFailedException(reason),
    SfuRefused() => CallFailedException('$error'),
    _ => AgentsException.reporting(error),
  };

  /// Whether a join that failed with [error] is worth another try: nobody refused it.
  bool _mayWorkAgain(Object error) => switch (error) {
    _ when _over || identical(error, _media.microphoneFailure) => false,
    JoinRefused() || SessionEndedException(end: SessionOver()) || ConfigurationException() => false,
    _ => true,
  };

  /// Whether the call was left or ended, or is about to be.
  bool get isOver => _over;

  /// Whether this device is muted, as the last [setMuted] to come wants it.
  bool get isMuted => _muted;

  /// Mutes or unmutes this device, and tells everybody else.
  ///
  /// Muting silences it at once. Unmuting opens it again, and throws when it could not be.
  /// Nothing else fails it, and it does not wait for the SFU to hear of it.
  Future<void> setMuted(bool muted) async {
    _muted = muted;
    if (muted) {
      _media.silenceMicrophone();
      await _media.releaseMicrophone();
    } else if (!_over) {
      try {
        await _openMicrophone();
      } on Object {
        _muted = true;
        rethrow;
      }
    }
    unawaited(_syncMicrophone());
  }

  /// Plays out of the loudspeaker, or the earpiece.
  Future<void> setSpeakerEnabled(bool enabled) => _media.setSpeakerEnabled(speaker: enabled);

  /// Leaves the call, a join under way included, telling the SFU [reason].
  ///
  /// The first leave wins. A later one waits for it to finish, and succeeds also when it threw.
  Future<void> leave([String reason = 'user is leaving the call']) {
    if (_leaving case final leaving?) {
      return leaving.then((_) {}, onError: (_) {});
    }
    return _leaving = _leave(reason);
  }

  Future<void>? _leaving;

  Future<void> _leave(String reason) async {
    _over = true;
    _left.complete();
    _signals.cancel();
    _offline?.complete();
    _offline = null;
    _bySession.clear();
    unawaited(_participants.close());
    try {
      await _media.releaseMicrophone();
      await Future.wait([
        ?_session?.leave(reason),
        ?_connecting?.leave(reason),
        ?_replaced?.leave(reason),
      ]);
    } finally {
      _session = null;
      _replaced = null;
      try {
        await _media.dispose();
      } finally {
        CallService.instance.release(this);
      }
    }
  }

  // Joining.

  /// Connects, up to [_maxJoinAttempts] times, and off an SFU that keeps failing.
  Future<void> _tryConnect({
    String? sessionId,
    String? migratingFrom,
    sfu_events.ReconnectDetails? reconnect,
  }) async {
    final failed = _FailedSfus();
    for (var attempt = 0; ; attempt++) {
      try {
        return await _connect(
          sessionId: sessionId,
          migratingFrom: migratingFrom,
          reconnect: reconnect,
          failed: failed,
        );
      } on Object catch (error) {
        if (attempt == _maxJoinAttempts - 1 || !_mayWorkAgain(error)) {
          rethrow;
        }
      }
      await Future.any([Future<void>.delayed(retryBackoff(attempt)), _left.future]);
    }
  }

  /// Asks for an SFU, joins it and publishes the microphone. The session becomes the call's once
  /// all of it worked.
  Future<void> _connect({
    required String? sessionId,
    required String? migratingFrom,
    required sfu_events.ReconnectDetails? reconnect,
    required _FailedSfus failed,
  }) async {
    _checkCurrent();
    final CallCredentials credentials;
    if (_credentials case final known? when reconnect == null && failed.exclude == null) {
      credentials = known;
    } else {
      final location = await _coordinator.getLocation();
      _checkCurrent();
      credentials = _credentials = await _coordinator.join(
        type: callType,
        id: callId,
        location: location,
        unifiedSessionId: _unifiedSessionId,
        migratingFrom: failed.exclude ?? migratingFrom,
        migratingFromList: failed.excluded,
      );
      _checkCurrent();
    }
    late final SfuSession session;
    session = SfuSession(
      credentials: credentials,
      media: _media,
      sessionId: sessionId ?? (reconnect == null ? _unifiedSessionId : randomUuid()),
      client: _host.httpClient,
      onEvent: (event) => _onEvent(session, event),
      onEnd: (end) => _onSessionEnd(session, end),
      // Told of a mute before it had the track, the SFU may have missed it.
      onMicrophoneThrough: () {
        if (identical(session, _session)) {
          unawaited(_syncMicrophone(again: true));
        }
      },
    );
    if (reconnect != null && sessionId == null) {
      reconnect.previousSessionId = _lastSessionId ?? '';
    }
    _lastSessionId = session.sessionId;
    _connecting = session;
    try {
      final sfu_events.JoinResponse joined;
      try {
        joined = await session.start(
          cid: cid,
          attempt: ++_attempts,
          unifiedSessionId: _unifiedSessionId,
          reconnect: reconnect,
        );
      } on Object catch (error) {
        failed.add(credentials.sfuName, error);
        rethrow;
      }
      _checkCurrent();
      _takeParticipants(session, joined);
      await _media.prepareSession().onError<Object>(_log('the audio session was not set up'));
      await _publish(session);
      session.checkOpen();
      _checkCurrent();
      _session = session;
      _tellParticipants();
    } on Object {
      // Told it left: a later try joins anew, and would leave this one on the call until the SFU
      // gave up on it.
      await session.leave('the join did not finish');
      rethrow;
    } finally {
      if (identical(_connecting, session)) {
        _connecting = null;
      }
    }
    session.opened();
    // Muted or unmuted while it was being published.
    unawaited(_syncMicrophone());
    unawaited(_media.applyOutput().onError<Object>(_log('the audio output was not picked')));
  }

  void _takeParticipants(SfuSession session, sfu_events.JoinResponse joined) {
    _bySession.clear();
    for (final participant in joined.callState.participants) {
      _update(session, participant);
    }
  }

  void _checkCurrent() {
    if (_over) {
      throw const CallFailedException('the call was left');
    }
  }

  // The microphone.

  Future<void> _microphoneWork = Future.value();

  /// Brings the microphone and the SFU to what [_muted] says. One change at a time, always to the
  /// newest state.
  ///
  /// With [again], the SFU is told whether it is muted even when it was before.
  Future<void> _syncMicrophone({bool again = false}) =>
      _microphoneWork = _microphoneWork.then((_) async {
        if (_over) {
          return;
        }
        if (_muted) {
          await _media.releaseMicrophone();
        }
        final session = _session;
        if (session == null) {
          return;
        }
        final wasPublishing = session.isPublishing;
        try {
          await _publish(session);
        } on Object catch (error) {
          // One that did not open is for [setMuted] to report.
          if (!identical(session, _session) || identical(error, _media.microphoneFailure)) {
            return;
          }
          if (error is JoinRefused) {
            unawaited(_endWith(error.failure));
            return;
          }
          unawaited(
            _reconnect(
              SessionLost(
                'the SFU did not take the microphone: $error',
                // A session that would not take another track would not after a resume either.
                strategy: wasPublishing ? Reconnect.rejoin : Reconnect.fast,
              ),
            ),
          );
          return;
        }
        // Not awaited, so the microphone never waits for the SFU's answer.
        unawaited(
          session
              .sendMuteState(() => _muted, again: again)
              .onError<Object>(_log('the SFU was not told of the mute')),
        );
      });

  /// Sends the microphone on [session], unless it is muted: it is off then.
  Future<void> _publish(SfuSession session) async {
    if (_muted) {
      return;
    }
    final track = await _openMicrophone();
    if (_muted) {
      await _media.releaseMicrophone();
      return;
    }
    await session.publish(track);
  }

  // What the call says.

  void _onEvent(SfuSession session, sfu_events.SfuEvent event) {
    if (!identical(session, _session) && !identical(session, _connecting)) {
      return;
    }
    switch (event.whichEventPayload()) {
      case sfu_events.SfuEvent_EventPayload.participantJoined:
        _update(session, event.participantJoined.participant);
      case sfu_events.SfuEvent_EventPayload.participantUpdated:
        _update(session, event.participantUpdated.participant);
      case sfu_events.SfuEvent_EventPayload.participantLeft:
        _bySession.remove(event.participantLeft.participant.sessionId);
      case sfu_events.SfuEvent_EventPayload.trackPublished:
        final it = event.trackPublished;
        _setAudio(session, it.sessionId, it.type, enabled: true);
        if (_muted &&
            it.sessionId == session.sessionId &&
            it.type == sfu_models.TrackType.TRACK_TYPE_AUDIO) {
          unawaited(_syncMicrophone(again: true));
        }
      case sfu_events.SfuEvent_EventPayload.trackUnpublished:
        final it = event.trackUnpublished;
        _setAudio(session, it.sessionId, it.type, enabled: false);
      case sfu_events.SfuEvent_EventPayload.audioLevelChanged:
        for (final level in event.audioLevelChanged.audioLevels) {
          if (_bySession[level.sessionId] case final participant?) {
            _bySession[level.sessionId] = VoiceParticipant(
              isLocal: participant.isLocal,
              isAudioEnabled: participant.isAudioEnabled,
              isSpeaking: level.isSpeaking,
              audioLevel: level.level,
            );
          }
        }
      default:
        return;
    }
    _tellParticipants();
  }

  void _update(SfuSession session, sfu_models.Participant participant) {
    _bySession[participant.sessionId] = VoiceParticipant(
      isLocal: participant.sessionId == session.sessionId,
      isAudioEnabled: participant.publishedTracks.contains(sfu_models.TrackType.TRACK_TYPE_AUDIO),
      isSpeaking: participant.isSpeaking,
      audioLevel: participant.audioLevel,
    );
  }

  void _setAudio(
    SfuSession session,
    String sessionId,
    sfu_models.TrackType type, {
    required bool enabled,
  }) {
    if (type == sfu_models.TrackType.TRACK_TYPE_AUDIO) {
      _bySession[sessionId] = VoiceParticipant(
        isLocal: sessionId == session.sessionId,
        isAudioEnabled: enabled,
        isSpeaking: _bySession[sessionId]?.isSpeaking ?? false,
        audioLevel: _bySession[sessionId]?.audioLevel ?? 0,
      );
    }
  }

  /// Says nobody is speaking, as nothing says who is while the call is away.
  void _tellNobodySpeaks() {
    _bySession.updateAll(
      (_, it) => VoiceParticipant(isLocal: it.isLocal, isAudioEnabled: it.isAudioEnabled),
    );
    _tellParticipants();
  }

  void _tellParticipants() => _participants.tryEmit(UnmodifiableListView([..._bySession.values]));

  // Rejoining and ending.

  void _onSessionEnd(SfuSession session, SessionEnd end) {
    if (_over) {
      return;
    }
    if (!identical(session, _session)) {
      // One being opened fails the attempt opening it, which reads the end itself. One being
      // replaced still counts until there is another: then only the call ending does.
      if (identical(session, _replaced)) {
        final isWaiting = _session == null && _connecting == null;
        switch (end) {
          case SessionOver(:final failure) when failure == null || isWaiting:
            unawaited(_endWith(failure));
          case SessionLost() when isWaiting:
            _hold(end);
          default:
            break;
        }
      }
      return;
    }
    switch (end) {
      case SessionOver(:final failure):
        unawaited(_endWith(failure));
      case SessionLost():
        unawaited(_reconnect(end));
    }
  }

  /// Brings the call back: on the session it was on when that still works, and otherwise on a new
  /// one, until a try works, the call is left, or it is refused for good.
  Future<void> _reconnect(SessionLost lost) async {
    if (_reconnecting) {
      _hold(lost);
      return;
    }
    var from = _session;
    if (_over || from == null) {
      return;
    }
    final reason = lost.reason;
    _reconnecting = true;
    developer.log('$cid is reconnecting: $reason', name: 'stream_agents_voice');
    _session = null;
    _replaced = from;
    if (from.hasConnected) {
      _neverConnected = 0;
    }
    final elapsed = Stopwatch()..start();
    var next = lost.strategy;
    var resumes = 0;
    var rejoins = 0;
    AgentsException? failure = CallFailedException(reason);
    for (var attempt = 1; attempt <= _maxReconnectAttempts; attempt++) {
      _tellNobodySpeaks();
      final drops = _drops;
      final wasOffline = _offline != null;
      final waitedFor = next;
      if (!await _networkIsUp(next)) {
        failure = const CallFailedException('the device has been offline for too long');
        break;
      }
      if (_over) {
        return;
      }
      // A network that is up and never lets media through is not worth waiting on.
      if (attempt == 1 &&
          lost.neverConnected &&
          !from!.hasConnected &&
          !wasOffline &&
          drops == _drops) {
        if (++_neverConnected >= _maxNeverConnected) {
          failure = const CallFailedException('this network does not let calls through');
          break;
        }
      }
      if (next == Reconnect.fast &&
          (wasOffline || drops != _drops) &&
          from!.resumeDeadline > Duration.zero &&
          elapsed.elapsed > from.resumeDeadline) {
        next = Reconnect.rejoin;
      }
      if (_held case (_, final held) when held.strategy.index > next.index) {
        next = held.strategy;
      }
      if (next == Reconnect.fast && !from!.isHealthy) {
        next = Reconnect.rejoin;
      }
      if (waitedFor == Reconnect.fast && next != Reconnect.fast) {
        if (!await _networkIsUp(next)) {
          failure = const CallFailedException('the device has been offline for too long');
          break;
        }
        if (_over) {
          return;
        }
      }
      if (next != Reconnect.fast && !isWanted()) {
        failure = const CallFailedException('the agent is no longer on the call');
        break;
      }
      if (next != Reconnect.fast &&
          (!_rejoins.tryRegister() || next == Reconnect.rejoin && !_longRejoins.tryRegister())) {
        break;
      }
      _held = null;
      var isKept = true;
      try {
        if (next == Reconnect.fast) {
          await _resume(from!, attempt: attempt, reason: reason);
        } else {
          rejoins++;
          await _replace(from!, next, attempt: attempt, reason: reason);
        }
        _reconnecting = false;
        if (_held case (final session, final held)) {
          _held = null;
          if (identical(session, _session)) {
            unawaited(_reconnect(held));
          }
        }
        return;
      } on Object catch (error) {
        if (_over) {
          return;
        }
        failure = error is SessionEndedException && error.end is SessionOver
            ? (error.end as SessionOver).failure
            : _failureOf(error);
        if (error is JoinRefused ||
            error is SessionEndedException && error.end is SessionOver ||
            identical(error, _media.microphoneFailure)) {
          break;
        }
        isKept =
            error is! SessionEndedException ||
            (error.end as SessionLost).strategy != Reconnect.rejoin;
      }
      // A move the old SFU did not confirm leaves the call on the new one.
      if (_session case final newer?) {
        _session = null;
        _replaced = from = newer;
      }
      await Future.any([
        Future<void>.delayed(retryBackoff(next == Reconnect.fast ? resumes : rejoins)),
        _left.future,
      ]);
      if (_over) {
        return;
      }
      next =
          next == Reconnect.fast &&
              isKept &&
              from!.isHealthy &&
              resumes < _maxResumes - 1 &&
              elapsed.elapsed <= from.resumeDeadline
          ? Reconnect.fast
          : Reconnect.rejoin;
      if (next == Reconnect.fast) {
        resumes++;
      }
    }
    _reconnecting = false;
    await _endWith(failure, reason: 'reconnection failed');
  }

  /// Keeps the most that was lost on the newest session.
  void _hold(SessionLost lost) {
    final session = _connecting ?? _session ?? _replaced;
    if (_held case (
      final before,
      final held,
    ) when identical(before, session) && !lost.isStrongerThan(held)) {
      return;
    }
    _held = (session, lost);
  }

  static const _maxResumes = 3;

  /// Waits for the network, and before a [next] that opens a session, for it to be stable: one
  /// that goes again would end the session before it began. False when it stayed away too long.
  Future<bool> _networkIsUp(Reconnect next) async {
    final waited = Stopwatch()..start();
    while (!_over) {
      final left = _networkAvailabilityTimeout - waited.elapsed;
      if (left <= Duration.zero) {
        return false;
      }
      if (_offline case final offline?) {
        await offline.future.timeout(left, onTimeout: () {});
        continue;
      }
      if (next == Reconnect.fast) {
        return true;
      }
      final drops = _drops;
      await Future.any([Future<void>.delayed(rejoinStabilityWindow), _left.future]);
      if (drops == _drops) {
        return true;
      }
    }
    return true;
  }

  sfu_events.ReconnectDetails _detailsOf(
    SfuSession from,
    sfu_models.WebsocketReconnectStrategy strategy, {
    required int attempt,
    required String reason,
  }) => sfu_events.ReconnectDetails(
    strategy: strategy,
    announcedTracks: from.announcedTracks,
    reconnectAttempt: attempt,
    reason: reason,
  );

  /// Comes back on [from] itself, whose peer connections and microphone go on.
  Future<void> _resume(SfuSession from, {required int attempt, required String reason}) async {
    _connecting = from;
    try {
      await from.resume(
        cid: cid,
        attempt: ++_attempts,
        unifiedSessionId: _unifiedSessionId,
        reconnect: _detailsOf(
          from,
          sfu_models.WebsocketReconnectStrategy.WEBSOCKET_RECONNECT_STRATEGY_FAST,
          attempt: attempt,
          reason: reason,
        ),
        onJoined: (joined) => _takeParticipants(from, joined),
      );
      _checkCurrent();
      from.checkOpen();
    } finally {
      _connecting = null;
    }
    _replaced = null;
    _session = from;
    _tellParticipants();
    from.opened();
    unawaited(_syncMicrophone());
  }

  /// Opens a session in place of [from], which leaves once the new one is up: a moved one when its
  /// SFU says it is taken over.
  Future<void> _replace(
    SfuSession from,
    Reconnect strategy, {
    required int attempt,
    required String reason,
  }) async {
    final isMove = strategy == Reconnect.migrate;
    await _tryConnect(
      sessionId: isMove ? from.sessionId : null,
      migratingFrom: isMove ? from.credentials.sfuName : null,
      reconnect: _detailsOf(
        from,
        isMove
            ? sfu_models.WebsocketReconnectStrategy.WEBSOCKET_RECONNECT_STRATEGY_MIGRATE
            : sfu_models.WebsocketReconnectStrategy.WEBSOCKET_RECONNECT_STRATEGY_REJOIN,
        attempt: attempt,
        reason: reason,
      ),
    );
    if (!isMove) {
      _replaced = null;
      await from.leave('Closing previous WS after reconnect with strategy: rejoin');
      return;
    }
    final hasMoved = await Future.any([from.migrated(), _left.future.then((_) => false)]);
    _replaced = null;
    await from.close(SfuCloseCode.normalClosure);
    if (!hasMoved) {
      throw const CallFailedException('the call could not be moved to another server');
    }
  }

  /// For what a call goes on without, but a developer looking for a fault should see.
  void Function(Object, StackTrace) _log(String what) =>
      (error, stackTrace) => developer.log(
        '$cid: $what',
        name: 'stream_agents_voice',
        error: error,
        stackTrace: stackTrace,
      );

  /// Ends the call without [leave] being asked for, which [onEnded] is told of, or the join under
  /// way fails with: because of [failure], or as for everybody when it is null.
  Future<void> end([AgentsException? failure]) => _endWith(failure);

  /// Why the call ended, when it did not end by [leave].
  AgentsException? _endedWith;

  Future<void> _endWith(AgentsException? failure, {String? reason}) async {
    if (_over) {
      return leave();
    }
    _endedWith = failure;
    final onEnded = this.onEnded;
    try {
      await leave(reason ?? (failure == null ? 'call ended' : 'failure: ${failure.message}'));
    } finally {
      onEnded?.call(failure);
    }
  }

  void _onDevice(DeviceSignal signal) {
    switch (signal) {
      case NetworkLost():
        // Not believed before it said there is one: the call was just joined over one.
        if (_isCellular != null && _offline == null) {
          _drops++;
          _offline = Completer();
          unawaited(
            _reconnect(const SessionLost('network disconnected', strategy: Reconnect.fast)),
          );
        }
      case NetworkAvailable(:final cellular):
        final hasLeftWifi = cellular && _isCellular == false;
        _isCellular = cellular;
        if (_offline case final offline?) {
          offline.complete();
          _offline = null;
        } else if (hasLeftWifi) {
          // What the call goes over went with the Wi-Fi, long before anything times out.
          unawaited(
            _reconnect(const SessionLost('the device went to cellular', strategy: Reconnect.fast)),
          );
        }
      case Foreground():
        _keepInBackground();
      default:
        break;
    }
  }
}

/// The SFUs that failed a join, for its next tries to go elsewhere.
final class _FailedSfus {
  final _failures = <String, int>{};

  /// The SFU to be sent away from, once one refuses joins or failed twice.
  String? exclude;

  /// Every SFU that had failed by then.
  List<String> excluded = const [];

  void add(String sfuName, Object error) {
    final failures = _failures.update(sfuName, (count) => count + 1, ifAbsent: () => 1);
    final refusesJoins = switch (error) {
      SessionEndedException(end: SessionLost(refusesJoins: true)) => true,
      _ => false,
    };
    if (refusesJoins || failures >= 2) {
      exclude = sfuName;
      excluded = [..._failures.keys];
    }
  }
}

/// Allows at most [maxAttempts] attempts within any rolling [window].
final class _RateLimiter {
  _RateLimiter({required this.maxAttempts, required this.window});

  final int maxAttempts;
  final Duration window;
  final _clock = Stopwatch()..start();
  final _attempts = Queue<Duration>();

  bool tryRegister() {
    final now = _clock.elapsed;
    while (_attempts.isNotEmpty && now - _attempts.first >= window) {
      _attempts.removeFirst();
    }
    if (_attempts.length >= maxAttempts) {
      return false;
    }
    _attempts.addLast(now);
    return true;
  }
}
