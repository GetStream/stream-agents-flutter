// Sibling Flutter package bridging internal hooks in stream_agents_core.
// ignore_for_file: invalid_use_of_internal_member

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:stream_agents_core/internal.dart';
import 'package:stream_agents_core/stream_agents_core.dart';

import 'call/voice_call_joining.dart';
import 'call/voice_calls.dart';
import 'call_phase.dart';
import 'camera/call_camera.dart';
import 'camera_facing.dart';
import 'voice_agent_state.dart';
import 'voice_call_session.dart';
import 'voice_captions.dart';
import 'voice_phase_tracker.dart';
import 'voice_presence.dart';
import 'voice_speaker.dart';

const _kind = 'video';

/// A spoken conversation: the agent on a call, and this device on the same call.
///
/// Two things happen, in this order, and the order matters:
///
/// 1. The router starts a session, which puts the agent on the session's own call,
///    `agent:<session id>`.
/// 2. This device joins it with the agents' key, user and token, and audio starts flowing.
///
/// The transcript comes over the session socket rather than out of the call, so what is said
/// is readable even before anybody is listening to it. That is [session], the same
/// [AgentSession] a text conversation uses. A chat moved onto its call joins it on its own
/// session with [of].
final class VoiceSession {
  VoiceSession._(this.session, this._holding);

  /// Starts an agent on a new session's call and prepares to join it, so a person tapping
  /// "talk to the agent" needs no id from anywhere.
  static Future<VoiceSession> start(
    StreamAgents agents, {
    String? agent,
    List<AgentTool> tools = const [],
    SessionOptions options = const SessionOptions(),
  }) async {
    final resolved = options.withTools(tools);
    final session = await (agent == null
        ? agents.voice(options: resolved)
        : agents.agent(agent).voice(options: resolved));
    return VoiceSession._(session, _Holding.owned);
  }

  /// Joins a call an agent is already on, without creating a session.
  ///
  /// [sessionId] is the id the router holds the session by. A session this user did not open
  /// is not found, since reading one is reading a conversation.
  static Future<VoiceSession> attach(
    StreamAgents agents,
    String sessionId, {
    List<AgentTool> tools = const [],
  }) async =>
      VoiceSession._(await agents.sessions.attach(sessionId, tools: tools), _Holding.watching);

  /// Resumes a voice session by [sessionId]. The same as [attach].
  static Future<VoiceSession> resume(
    StreamAgents agents,
    String sessionId, {
    List<AgentTool> tools = const [],
  }) => attach(agents, sessionId, tools: tools);

  /// Joins the call of a session that already has voice on, on that session: a chat moved onto
  /// its call with [AgentSession.startVoice].
  ///
  /// There is no second socket: the chat's runs its tools and holds its approvals, since the
  /// conversation outlives the call. [leave] leaves the call only, and [session] goes on being
  /// followed; [end] closes it. Throws a [ConfigurationException] for a session held in writing,
  /// which has no call to join.
  static VoiceSession of(AgentSession session) {
    if (session.session.callId.isEmpty) {
      throw const ConfigurationException(
        'this conversation is held in writing, so there is no call to join: start voice with '
        'session.startVoice() first',
      );
    }
    return VoiceSession._(session, _Holding.handed);
  }

  /// How often smoothed speaker activity and captions tick while a call is joined and observed.
  static const _meterInterval = Duration(milliseconds: 33);

  /// The conversation: the transcript, and what the agent is doing.
  final AgentSession session;

  /// How [session] came, which says what [leave] does to it.
  final _Holding _holding;
  final _call = MutableStateEmitter<VoiceCallJoining?>(null);

  /// The user's calls, which [call] is one of.
  VoiceCalls? _joinedOn;

  /// The call a join is joining, which a leave stops.
  VoiceCallJoining? _dialing;

  /// The call that was left, once it was.
  VoiceCallJoining? _leftCall;
  final _isMuted = MutableStateEmitter(false);

  /// This device's camera, beside the call rather than on it. On only while the call is joined.
  late final _camera = CallCamera()..onEnded = _cameraEnded;
  final _isCameraEnabled = MutableStateEmitter(false);
  final _cameraFacing = MutableStateEmitter(CameraFacing.back);
  final _cameraFailure = MutableStateEmitter<AgentsException?>(null);
  MutableStateEmitter<AgentsException?> _failure = MutableStateEmitter(null);

  /// Whether the call is being joined, is joined or was left, which says what a join, a leave
  /// and a change arriving at each other's awaits may do.
  var _phase = const CallPhase();

  /// Whether every emitter and subscription has been closed (via [CallStep.ended] or [dispose]).
  var _closed = false;

  /// Follows [session] while the call is joined, to hang up when it ends.
  StreamSubscription<AgentsException?>? _following;

  /// Why the call was left when [session] ended under it, which a later join says again.
  ConfigurationException? _hungUp;

  /// The call this device is on, once it has joined, or null.
  StateEmitter<VoiceCallSession?> get call => _call;

  /// Whether this device's microphone is off.
  StateEmitter<bool> get isMuted => _isMuted;

  /// Whether this device's camera is on.
  StateEmitter<bool> get isCameraEnabled => _isCameraEnabled;

  /// What the camera shows, null while it is not on.
  @internal
  ValueListenable<CameraPreview?> get cameraPreview => _camera.preview;

  /// Which camera lens this device is configured to use.
  StateEmitter<CameraFacing> get cameraFacing => _cameraFacing;

  /// Why the camera could not be turned on, or went off by itself, or null.
  ///
  /// The person did not allow it, the device has none, another app took it, or the app's Info.plist
  /// has no `NSCameraUsageDescription`. Off Android and iOS it is a [ConfigurationException]. The
  /// call goes on either way. Null again once the camera is next turned on or off, or the call is
  /// left.
  StateEmitter<AgentsException?> get cameraFailure => _cameraFailure;

  /// Why the last join, mute or speaker change failed, or why the session stopped under the joined
  /// call, or null. The camera's failures are [cameraFailure].
  ///
  /// A join that works clears it; a mute or speaker change that works leaves it as it is.
  /// Kept rather than thrown, so a join that nobody awaits still reports why it failed. A session
  /// that ended normally while the call was joined leaves the call, and this is a
  /// [ConfigurationException] saying so. One whose socket stopped for good keeps the call, since
  /// the agent may still be on it, and this is the session's [AgentSession.failure]. A socket that
  /// stopped for good before a join is shown again just after the join clears it. A socket that
  /// dropped and is being opened again is neither, nor is a call that ended for everybody. A call
  /// that was refused, or that ended under this device and could not be joined again, is a
  /// [CallFailedException], and what the network or the microphone threw is a [TransportException]
  /// holding it.
  ///
  /// A call that could not be joined again leaves [session] as it is: [leave] or [end] lets go of it.
  StateEmitter<AgentsException?> get failure => _failure;

  /// What the agent is doing on the call, for Stream Chat's `VoiceGlow` or
  /// `VoiceWave`.
  ///
  /// Connecting until this device has joined, then speaking or listening as the call's active
  /// speakers say, and between turns thinking while the session works on a reply. Speaking comes
  /// from the call, since a reply is written before it is spoken. Idle once this device has left
  /// the call, a join failed, or the session's socket stopped for good.
  StateEmitter<VoiceAgentState> get agentState {
    final existing = _agentState;
    if (existing != null) return existing;
    final created = _agentState = MutableStateEmitter(_agentNow());
    if (_closed || _phase.step == CallStep.ended) {
      unawaited(created.close());
    } else {
      _ensureFollowing();
    }
    return created;
  }

  /// Combined smoothed voice presence: indicator state, who is speaking (with echo-tail
  /// suppression and user onset debounce), and active skills.
  ///
  /// On the call each state holds for a moment, so that it doesn't flicker, and the agent thinks
  /// from the end of what the person said until its voice is heard. A reply that is written and not
  /// heard counts as thinking for ten seconds.
  ///
  /// Lazily initialized on first read. Starts a lightweight periodic update timer only while a
  /// call is actively joined, and stops it immediately when the call leaves or [dispose] is
  /// called.
  StateEmitter<VoicePresence> get presence {
    final existing = _presence;
    if (existing != null) return existing;
    final created = _presence = MutableStateEmitter(_presenceNow());
    if (_closed || _phase.step == CallStep.ended) {
      unawaited(created.close());
    } else {
      _ensureFollowing();
      _syncMeter();
      _updateVoiceActivity();
    }
    return created;
  }

  /// Live closed caption for the spoken conversation, paced to the agent's audible speech and
  /// fading out after silence, or null before anything has been captioned.
  ///
  /// Lazily initialized on first read. Starts a lightweight periodic update timer only while a
  /// call is actively joined, and stops it immediately when the call leaves or [dispose] is
  /// called.
  StateEmitter<VoiceCaption?> get caption {
    final existing = _caption;
    if (existing != null) return existing;
    final created = _caption = MutableStateEmitter<VoiceCaption?>(null);
    if (_closed || _phase.step == CallStep.ended) {
      unawaited(created.close());
    } else {
      _ensureFollowing();
      _syncMeter();
      _updateVoiceActivity();
    }
    return created;
  }

  MutableStateEmitter<VoiceAgentState>? _agentState;
  MutableStateEmitter<VoicePresence>? _presence;
  MutableStateEmitter<VoiceCaption?>? _caption;

  /// What [agentState], [presence], and [caption] follow, from first read until ended or disposed.
  final _agentFollowing = <StreamSubscription<Object?>>[];

  /// The joined call's own state, which says who is speaking on it.
  StreamSubscription<Object?>? _speakers;
  VoiceCallJoining? _heard;

  final _clock = Stopwatch();
  VoiceSpeakerTracker? _speakerTracker;
  VoicePhaseTracker? _phaseTracker;
  VoiceCaptionTracker? _captionTracker;
  VoiceSpeaker? _speaker;

  /// IDs of the turns that existed when this device started joining the call; [presence] and
  /// [caption] skip them.
  Set<String> _turnsBeforeCall = const {};
  Timer? _meter;

  /// Joins the call from this device.
  ///
  /// The agent is already there: it joined when the session was created. The microphone is
  /// on unless [setMuted] turned it off before, and the speaker is the loudspeaker. With [camera],
  /// the camera is turned on once the call is joined, on [facing], as [setCameraEnabled] does; the
  /// join does not wait for it.
  ///
  /// It joins with the agents' key, user and token. A join that fails with an exception reports it
  /// in [failure] rather than throwing it. With no user set, or with no key, it joins nothing and
  /// that is a [ConfigurationException]. So is an app in which calls cannot be made, as one without
  /// a WebRTC plugin. Over PiccoloRTC the person is asked for the microphone first, also for a
  /// muted join, and a join without it fails. Signing out, another user or
  /// [StreamAgents.disconnect] leaves the call.
  ///
  /// A user is on one call at a time: joining leaves the call this device is on with another agent,
  /// whose [failure] then says so. A call this device is on already is not joined twice, which
  /// [failure] says.
  ///
  /// A join while one is under way, or once joined, does nothing. After [leave] or [end] it
  /// joins nothing and sets [failure] to a [ConfigurationException]; start or attach
  /// a new voice session instead. Leaving while a join is under way wins: the call it joined is
  /// left again. A join that failed can be tried again. Once [session] has ended it joins
  /// nothing, and sets [failure] to a [ConfigurationException] saying so.
  Future<void> join({bool camera = false, CameraFacing facing = CameraFacing.back}) async {
    final next = _phase.join();
    if (next == null) {
      if (_phase.step == CallStep.leaving || _phase.step == CallStep.ended) {
        _setFailure(
          _hungUp ??
              const ConfigurationException(
                'this voice session has left its call; start or attach a voice session again',
              ),
        );
      }
      return;
    }
    if (_sessionEnded) {
      _setFailure(_ended());
      return;
    }
    _phase = next;
    final generation = next.generation;
    // Before the join rather than once joined: the agent greets once this device is in the call,
    // which can be before `join` returns.
    _turnsBeforeCall = {for (final turn in session.turns) turn.id};
    Object? error;
    VoiceCalls? calls;
    VoiceCallJoining? dialed;
    VoiceCallJoining? published;
    var joinedMuted = false;
    try {
      final joining = calls = _joinedOn = await _calls();
      if (!_phase.isCurrent(generation)) {
        return;
      }
      if (_sessionEnded) {
        error = _ended();
        return;
      }
      final joined = _dialing = dialed = joining.call(
        type: session.session.callType,
        id: session.session.callId,
        backend: session.backend,
      );
      joined
        ..onAppClosed = (() => leave().ignore())
        ..isWanted = (() => session.isOnCall && session.failure.value == null)
        ..onRemoteMute = () {
          if (identical(_call.value, joined) || identical(_dialing, joined)) {
            _isMuted.tryEmit(joined.isMuted);
          }
        };
      joinedMuted = _isMuted.value;
      // `join` creates the call too: which of the agent and this device arrives first is a
      // race.
      await joining.join(joined, muted: joinedMuted);
      final on = _phase.joined(generation);
      if (on == null) {
        return;
      }
      _phase = on;
      _cameraFacing.tryEmit(facing);
      _setFailure(null);
      joined.onEnded = (failure) => _callEnded(joined, failure);
      _call.tryEmit(joined);
      if (camera) {
        setCameraEnabled(true).ignore();
      }
      _following = session.stopped.asStream().listen(_hangUpWhenEnded);
      published = joined;
      _syncMeter();
    } on Exception catch (exception) {
      error = exception;
    } finally {
      // Joined but not published, because it threw, failed or lost to a leave: left again
      // rather than kept open with its microphone on and nobody to hang it up.
      // Before the phase lets a join be tried again, so a retry is not dialled while this
      // call is still being left. One whose leave threw is reported, unless the join already
      // failed for a reason of its own.
      _dialing = null;
      if (dialed != null && !identical(dialed, published)) {
        calls?.forget(dialed);
        try {
          await dialed.leave();
        } on Exception catch (exception) {
          error ??= exception;
        }
      }
      // A join a leave overtook reports nothing: leaving is what was asked for.
      if (_phase.failed(generation) case final idle?) {
        _phase = idle;
        if (error != null) {
          _setFailure(AgentsException.reporting(error));
        }
      }
    }
    // Muted or unmuted while the call was being joined, which [setMuted] could only remember:
    // the call ends as the last word on it said, or muted when that fails.
    if (published != null && _isMuted.value != published.isMuted) {
      try {
        await _setMicrophone(published, muted: _isMuted.value);
      } on Exception catch (exception) {
        if (identical(_call.value, published)) {
          _isMuted.tryEmit(published.isMuted);
          _setFailure(AgentsException.reporting(exception));
        }
      }
    }
  }

  /// Whether [session] ended normally, so there is no conversation left to join.
  bool get _sessionEnded => session.hasStopped && session.failure.value == null;

  /// Turns this device's microphone on or off. The agent stays on the call either way.
  ///
  /// Before the call is joined it says how to join: muted, the microphone is never turned on over
  /// WebRTC, so the person is not asked for it.
  /// While the call is being joined, the join ends as the last word on it said.
  Future<void> setMuted(bool muted) async {
    final call = _call.value;
    if (call == null) {
      _isMuted.tryEmit(muted);
      return;
    }
    await _setMicrophone(call, muted: muted);
  }

  /// Turns this device's camera on or off, asking the person to allow it the first time.
  ///
  /// While it is on, the agent can look through it: when its vision skill asks, [session] answers
  /// with what the camera showed at the time of the question. Nothing of the camera is sent before
  /// that, and nothing over the call. When [facing] is given, it switches to that lens; otherwise
  /// it keeps [cameraFacing]. A device with one lens uses that one.
  ///
  /// It goes off by itself when the app goes to the background, and when the camera fails, which
  /// [cameraFailure] says; the call goes on either way. It is on Android and iOS only: elsewhere
  /// turning it on sets [cameraFailure] to a [ConfigurationException]. Does nothing before the call
  /// is joined.
  Future<void> setCameraEnabled(bool enabled, {CameraFacing? facing}) async {
    final call = _call.value;
    if (call == null) {
      return;
    }
    if (!enabled) {
      _cameraOff();
      _cameraFacing.tryEmit(facing ?? _cameraFacing.value);
      return;
    }
    final wanted = facing ?? _startingCamera?.$1 ?? _cameraFacing.value;
    if (_startingCamera case (final starting, final started) when starting == wanted) {
      return started;
    }
    if (_startingCamera == null && _isCameraEnabled.value && wanted == _cameraFacing.value) {
      return;
    }
    _cameraFailure.tryEmit(null);
    late final (CameraFacing, Future<void>) starting;
    starting = _startingCamera = (
      wanted,
      _startCamera(call, wanted).whenComplete(() {
        if (_startingCamera == starting) {
          _startingCamera = null;
        }
      }),
    );
    return starting.$2;
  }

  /// The lens the camera is being turned on with, and when it is.
  (CameraFacing, Future<void>)? _startingCamera;

  Future<void> _startCamera(VoiceCallJoining call, CameraFacing facing) async {
    try {
      final got = await _camera.start(facing);
      if (got == null || !identical(_call.value, call)) {
        return;
      }
      _cameraFacing.tryEmit(got);
      session.camera = _camera.look;
      _isCameraEnabled.tryEmit(true);
    } on AgentsException catch (failure) {
      if (identical(_call.value, call)) {
        _cameraEnded(failure);
      }
    }
  }

  void _cameraOff() {
    _startingCamera = null;
    _camera.stop();
    session.camera = null;
    _isCameraEnabled.tryEmit(false);
    _cameraFailure.tryEmit(null);
  }

  /// The camera went off by itself, or could not be turned on.
  void _cameraEnded(AgentsException? failure) {
    _cameraOff();
    _cameraFailure.tryEmit(failure);
  }

  /// Switches between the front and back camera lenses.
  ///
  /// While the camera is off, it changes the one it is turned on with. Does nothing before the call
  /// is joined.
  Future<void> switchCamera() {
    final current = _startingCamera?.$1 ?? _cameraFacing.value;
    return setCameraFacing(current == CameraFacing.back ? CameraFacing.front : CameraFacing.back);
  }

  /// Changes to the [facing] lens, as [switchCamera] does.
  @internal
  Future<void> setCameraFacing(CameraFacing facing) async {
    if (_call.value == null) {
      return;
    }
    if (_isCameraEnabled.value || _startingCamera != null) {
      await setCameraEnabled(true, facing: facing);
    } else {
      _cameraFacing.tryEmit(facing);
    }
  }

  /// Routes call audio to the loudspeaker when [enabled], or the earpiece when false.
  ///
  /// Does nothing before the call is joined. Failures are reported in [failure].
  Future<void> setSpeakerEnabled(bool enabled) async {
    final call = _call.value;
    if (call == null) {
      return;
    }
    try {
      await call.setSpeakerEnabled(enabled);
    } on Object catch (error) {
      if (identical(_call.value, call)) {
        _setFailure(AgentsException.reporting(error));
      }
    }
  }

  /// Leaves this device's call.
  ///
  /// Closes the router session only if this device started it; an attached device navigating
  /// away leaves it running and closes only its own socket; a session handed over with [of] is
  /// left as it was, still followed, since whoever handed it over carries on with it.
  Future<void> leave() => _leave(_holding);

  /// Hangs up: leaves the call and ends the agent session, however it came.
  Future<void> end() => _leave(_Holding.owned);

  /// Releases this voice session's subscriptions, timers and emitters, and leaves the call if it
  /// is on one, without closing or detaching [session] as [leave] and [end] do.
  ///
  /// Neither leaves the call nor ends [session]. Idempotent. Call when discarding a
  /// [VoiceSession] after a failed [join] or without leaving so no subscriptions linger on
  /// [session].
  void dispose() {
    if (_closed) {
      return;
    }
    if (_phase.step != CallStep.ended) {
      _phase = _phase.leave().left();
    }
    _dialing?.leave().ignore();
    if (_call.value case final call?) {
      _cameraOff();
      _joinedOn?.forget(call);
      call.leave().ignore();
    }
    _call.tryEmit(null);
    _finishEnded();
  }

  /// Leaves [call] when it ended without this device leaving it.
  ///
  /// Without a [failure] it ended for everybody, or the user was let go, and [session] is detached
  /// unless it was handed over. With one it was lost for good, and [session] is left as it is.
  void _callEnded(VoiceCallJoining call, AgentsException? failure) {
    if (!identical(_call.value, call)) {
      return;
    }
    final held = switch (_holding) {
      _ when failure != null => _Holding.handed,
      _Holding.owned => _Holding.watching,
      final holding => holding,
    };
    unawaited(
      _leave(held, because: failure).catchError((Object error) {
        _setFailure(AgentsException.reporting(error));
      }),
    );
  }

  /// Hangs up when [session] stops following the conversation under the joined call.
  ///
  /// Ended normally, such as closed from another screen or ended by the router, the
  /// conversation is over and so is the call: it is left, and [failure] says why. A socket that
  /// stopped for good, such as one the router refused back, is not proof of that, since the
  /// router may still hold the call with the agent on it, so the call is kept and only the
  /// failure is shown. A socket that dropped is opened again, and is not this either, nor is the
  /// agent moving between the call and writing, which sends a `left` that ends the
  /// conversation's state but not the socket.
  void _hangUpWhenEnded(AgentsException? failure) {
    if (failure != null) {
      _setFailure(failure);
      return;
    }
    final ended = _hungUp = _ended();
    // Nobody awaits this leave, so a call whose leave threw says so here.
    unawaited(
      _leave(
        _holding == _Holding.handed ? _Holding.handed : _Holding.watching,
        because: ended,
      ).catchError((Object error) {
        _setFailure(AgentsException.reporting(error));
      }),
    );
  }

  void _ensureFollowing() {
    if (_agentFollowing.isNotEmpty || _closed || _phase.step == CallStep.ended) {
      return;
    }
    _agentFollowing
      ..add(_call.listen((_) => _stateChanged()))
      ..add(_failure.listen((_) => _stateChanged()))
      ..add(session.conversation.listen((_) => _stateChanged()))
      ..add(session.failure.listen((_) => _stateChanged()));
  }

  void _stateChanged() {
    if (_closed) {
      return;
    }
    final call = _call.value;
    if (!identical(call, _heard)) {
      unawaited(_speakers?.cancel());
      _heard = call;
      _speakers = call?.participants.listen((_) => _stateChanged());
    }
    _syncMeter();
    if (_agentState case final state?) {
      state.tryEmit(_agentNow());
    }
    if (_presence != null || _caption != null) {
      _updateVoiceActivity();
    }
    if (_phase.step == CallStep.ended) {
      _finishEnded();
    }
  }

  void _syncMeter() {
    final needsMeter =
        !_closed &&
        _phase.step == CallStep.joined &&
        _call.value != null &&
        (_presence != null || _caption != null);
    if (needsMeter && _meter == null) {
      if (!_clock.isRunning) {
        _clock.start();
      }
      _meter = Timer.periodic(_meterInterval, (_) => _tick());
    } else if (!needsMeter && _meter != null) {
      _stopMeter();
    }
  }

  void _stopMeter() {
    _meter?.cancel();
    _meter = null;
  }

  void _tick() {
    if (_closed || _call.value == null) {
      _stopMeter();
      return;
    }
    _updateVoiceActivity();
  }

  void _updateVoiceActivity() {
    final call = _call.value;
    if (call != null) {
      if (!_clock.isRunning) {
        _clock.start();
      }
      final now = _clock.elapsed;
      final participants = call.participants.value;
      final local = participants.where((p) => p.isLocal).firstOrNull;
      final agent = participants.where((p) => !p.isLocal && p.isAudioEnabled).firstOrNull;
      final agentIsAudible = agent?.isSpeaking ?? false;
      final turn = liveCaptionTurn(session.turns, excluding: _turnsBeforeCall);

      if (_presence != null) {
        final tracker = _speakerTracker ??= VoiceSpeakerTracker(elapsed: () => _clock.elapsed);
        final speaker = _speaker = tracker.update(
          agentIsSpeaking: agentIsAudible,
          agentLevel: agent?.audioLevel ?? 0.0,
          userIsSpeaking: local?.isSpeaking ?? false,
          userLevel: local?.audioLevel ?? 0.0,
          now: now,
        );
        (_phaseTracker ??= VoicePhaseTracker(now: now)).update(
          agentIsAudible: agentIsAudible,
          userIsSpeaking: speaker?.isUser ?? false,
          state: session.state,
          turn: turn,
          now: now,
        );
      }

      if (_caption case final caption?) {
        final tracker = _captionTracker ??= VoiceCaptionTracker(elapsed: () => _clock.elapsed);
        final next = tracker.update(
          turn: turn,
          agentIsAudible: agentIsAudible,
          agentIsAnswering: switch (session.state) {
            Responding() || Working() => true,
            _ => false,
          },
          now: now,
        );
        caption.tryEmit(next);
      }
    } else {
      _speaker = null;
      _speakerTracker?.reset();
      _phaseTracker = null;
      if (_caption case final caption?) {
        _captionTracker?.reset();
        caption.tryEmit(null);
      }
    }

    if (_presence case final presence?) {
      presence.tryEmit(_presenceNow());
    }
  }

  bool get _isOver {
    final step = _phase.step;
    return _closed ||
        step == CallStep.leaving ||
        step == CallStep.ended ||
        session.failure.value != null ||
        (_failure.value != null && _call.value == null);
  }

  VoiceAgentState _agentNow() {
    final call = _call.value;
    return voiceAgentState(
      over: _isOver,
      joined: call != null,
      speakers: [
        for (final participant in call?.participants.value ?? const <VoiceParticipant>[])
          if (participant.isSpeaking) participant.isLocal,
      ],
      state: session.state,
    );
  }

  VoicePresence _presenceNow() {
    final call = _call.value;
    return computeVoicePresence(
      over: _isOver,
      joined: call != null,
      phase: _phaseTracker?.phase ?? VoicePhaseTracker.ready,
      speaker: _speaker,
    );
  }

  void _cancelSubscriptions() {
    unawaited(_following?.cancel());
    _following = null;
    for (final subscription in [..._agentFollowing, ?_speakers]) {
      unawaited(subscription.cancel());
    }
    _agentFollowing.clear();
    _speakers = null;
    _heard = null;
  }

  void _finishEnded() {
    if (_closed) {
      return;
    }
    _stopMeter();
    _speaker = null;
    _speakerTracker?.reset();
    _phaseTracker = null;
    _captionTracker?.reset();
    if (_agentState case final state?) {
      state.tryEmit(_agentNow());
    }
    if (_presence case final presence?) {
      presence.tryEmit(_presenceNow());
    }
    if (_caption case final caption?) {
      caption.tryEmit(null);
    }
    _cancelSubscriptions();
    _closed = true;
    unawaited(_call.close());
    unawaited(_isMuted.close());
    unawaited(_isCameraEnabled.close());
    unawaited(_cameraFacing.close());
    unawaited(_cameraFailure.close());
    unawaited(_failure.close());
    unawaited(_agentState?.close());
    unawaited(_presence?.close());
    unawaited(_caption?.close());
  }

  void _setFailure(AgentsException? next) {
    if (_closed) {
      if (next == _failure.value) {
        return;
      }
      _failure = MutableStateEmitter<AgentsException?>(next);
      unawaited(_failure.close());
      return;
    }
    _failure.tryEmit(next);
  }

  ConfigurationException _ended() =>
      const ConfigurationException('this session has ended; start or attach a voice session again');

  Future<void> _leave(_Holding held, {AgentsException? because}) async {
    // A leave of its own is not the session ending under the call.
    unawaited(_following?.cancel());
    _following = null;
    _phase = _phase.leave();
    _stopMeter();
    final call = _call.value;
    // One being joined stops at once, rather than after its next answer.
    _dialing?.leave().ignore();
    if (because != null) {
      _setFailure(because);
    }
    if (call != null) {
      _cameraOff();
    }
    _call.tryEmit(null);
    try {
      if (call != null) {
        _joinedOn?.forget(call);
        _leftCall = call;
      }
      // A second leave waits for the first.
      await _leftCall?.leave();
    } finally {
      // Even when the call's leave threw: the session is let go of either way.
      _phase = _phase.left();
      _finishEnded();
      switch (held) {
        case _Holding.owned:
          await session.close();
        case _Holding.watching:
          await session.detach();
        case _Holding.handed:
          break;
      }
    }
  }

  /// Turns [call]'s microphone off when [muted], or on, and shows what came of it: another change
  /// may have overtaken this one.
  Future<void> _setMicrophone(VoiceCallJoining call, {required bool muted}) async {
    AgentsException? failed;
    try {
      await call.setMuted(muted);
    } on AgentsException catch (failure) {
      failed = failure;
    }
    if (identical(_call.value, call)) {
      _isMuted.tryEmit(call.isMuted);
      if (failed != null) {
        _setFailure(failed);
      }
    }
  }

  /// The calls of the user set now, which signing out leaves.
  Future<VoiceCalls> _calls() => session.backend.shared<VoiceCalls>(
    _kind,
    open: (_) async => VoiceCalls(),
    disconnect: (calls) => calls.endAll(),
  );
}

/// How a voice session holds its [AgentSession], which says what [VoiceSession.leave] does to it.
enum _Holding {
  /// [VoiceSession.start] opened it: leaving closes it, ending the session.
  owned,

  /// [VoiceSession.attach] opened a socket of its own on a session something else holds:
  /// leaving detaches it.
  watching,

  /// Handed over by whoever holds it, such as a chat moved onto its call: leaving leaves the
  /// call only.
  handed,
}
