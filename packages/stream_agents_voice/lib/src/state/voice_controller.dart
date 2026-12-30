// Sibling Flutter package bridging internal hooks in stream_agents_ui and stream_agents_core.
// ignore_for_file: invalid_use_of_internal_member

import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:stream_agents_ui/internal.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';
import 'package:stream_agents_voice/src/rtc/rtc.dart';
import 'package:stream_video_flutter/stream_video_flutter.dart' as video;

import 'waiting_in_chat_tracker.dart';

final _sessionVoiceControllers = Expando<VoiceController>('AgentSessionController.voice');

/// Adds WebRTC voice and camera handoff to [AgentSessionController].
extension AgentSessionVoice on AgentSessionController {
  /// First-class voice controller attached to this session for seamless chat-to-voice handoff.
  ///
  /// Lazily allocated on first access and cached for the lifetime of this [AgentSessionController].
  /// Calling [AgentSessionController.close] leaves any active voice call before closing the
  /// underlying [AgentSession], and [AgentSessionController.dispose] disposes this controller
  /// automatically.
  ///
  /// Throws a [StateError] if accessed for the first time after this session has already been
  /// disposed.
  VoiceController get voice {
    final existing = _sessionVoiceControllers[this];
    if (existing != null) return existing;
    if (isDisposed) {
      throw StateError('Cannot access voice on a disposed AgentSessionController.');
    }
    final created = VoiceController._forSession(this);
    _sessionVoiceControllers[this] = created;
    return created;
  }
}

/// Idle voice presence used before a voice session starts and after it leaves.
const _idlePresence = VoicePresence(agentState: VoiceAgentState.idle);

/// Connecting voice presence shown while starting and joining a voice session.
const _connectingPresence = VoicePresence(agentState: VoiceAgentState.connecting);

/// Listening voice presence used when a preview voice session starts.
const _listeningPresence = VoicePresence(agentState: VoiceAgentState.listening);

/// Speaking voice presence used as the default for an already-joined preview voice session.
const _speakingPresence = VoicePresence(agentState: VoiceAgentState.speaking);

/// How long a start waits for the voice session of a failed call to be left.
const _leaveFailedLimit = Duration(seconds: 1);

/// Unified Flutter state holder for a Stream Agents voice call.
///
/// Make one with [VoiceController.create], or use the `session.voice` of an
/// [AgentSessionController] ([AgentSessionVoice]) to take a chat's conversation into voice and
/// back.
///
/// Every reactive property is exposed as a [ValueListenable] for granular rebuilds and also
/// notifies [VoiceController] listeners on change.
final class VoiceController extends ChangeNotifier {
  factory VoiceController._forSession(AgentSessionController session) {
    final controller = session.isPreview
        ? VoiceController.preview()
        : VoiceController.attached(
            openSession: session.openAndMarkUsed,
            onOver: session.voiceCallOver,
          );
    controller._detachFromSession = session.attachLifecycleHooks(
      onBeforeClose: controller._beforeSessionClose,
      onDispose: controller.dispose,
    );
    return controller;
  }

  VoiceController._live({
    required Future<VoiceSession> Function() this._createVoiceSession,
    this._onLeave,
    this._onOver,
  });

  /// Creates a voice controller whose [start] joins the call of the [VoiceSession] that
  /// [createVoiceSession] makes, such as with [VoiceSession.start] or [VoiceSession.attach].
  ///
  /// It has to make a new voice session each time: one that has left its call can't join again.
  VoiceController.create(Future<VoiceSession> Function() createVoiceSession)
    : this._live(createVoiceSession: () => _newVoiceSession(createVoiceSession));

  /// Creates a standalone voice controller that opens its own voice session via [agents].
  @Deprecated('Use VoiceController.create(() => VoiceSession.start(agents, ...)) instead.')
  VoiceController.standalone({
    required StreamAgents agents,
    String? agent,
    List<AgentTool> tools = const [],
    SessionOptions options = const SessionOptions(),
  }) : this._live(
         createVoiceSession: () =>
             VoiceSession.start(agents, agent: agent, tools: tools, options: options),
       );

  /// Creates a voice controller attached to an existing session provider (such as
  /// [AgentSessionController]).
  ///
  /// [hangUp] leaves the call and calls [AgentSession.stopVoice] while keeping the underlying chat
  /// session open.
  @visibleForTesting
  factory VoiceController.attached({
    required Future<AgentSession> Function() openSession,
    void Function(VoiceCallOutcome outcome, Duration? duration)? onOver,
  }) {
    AgentSession? opened;
    late final VoiceController controller;
    return controller = VoiceController._live(
      createVoiceSession: () async {
        final generation = controller._generation;
        final session = opened = await openSession();
        // Hung up while the session opened: the agent is not put on the call.
        if (controller._disposed || controller._generation != generation) {
          throw const _StartOvertaken();
        }
        // isOnCall can be true from another device's `joined` before this
        // device has a callId, so it isn't enough on its own.
        if (session.session.callId.isEmpty || !session.isOnCall) await session.startVoice();
        return VoiceSession.of(session);
      },
      onLeave: () async {
        // An agent that already left, as when voice stopped on another device, is not taken off
        // again, which would end a call started since.
        if (opened case final session? when session.isOnCall) await session.stopVoice();
      },
      onOver: onOver,
    );
  }

  /// Creates a zero-network voice controller pre-populated with preview state for widget
  /// previews, demos, and tests.
  ///
  /// Performs no router, Stream Video, or hardware I/O. Interactive controls ([start], [hangUp],
  /// [end], [toggleMute], [setMuted], [toggleCamera], [setCameraEnabled], [switchCamera],
  /// [setCameraFacing], [decideTool], and [chatOpened]) update the exposed [ValueListenable]s
  /// directly in memory.
  VoiceController.preview({
    VoicePresence? presence,
    VoiceCaption? caption,
    bool isStarting = false,
    bool isJoined = false,
    DateTime? callStartedAt,
    bool isMuted = false,
    bool isCameraEnabled = false,
    CameraFacing cameraFacing = CameraFacing.back,
    AgentsException? failure,
    Turn? liveUITurn,
    ToolApprovalRequest? pendingApproval,
    List<AIToolCallPart> toolCalls = const [],
    AIToolApprovalState approvalState = const AIToolApprovalIdle(),
    bool hasWaitingInChat = false,
  }) : _createVoiceSession = null,
       _onLeave = null,
       _onOver = null {
    _presence.value =
        presence ??
        (isJoined
            ? _speakingPresence
            : isStarting
            ? _connectingPresence
            : _idlePresence);
    _caption.value = caption;
    _isStarting.value = isStarting;
    _isJoined.value = isJoined;
    _callStartedAt.value = callStartedAt;
    _isMuted.value = isMuted;
    _isCameraEnabled.value = isCameraEnabled;
    _cameraFacing.value = cameraFacing;
    _failure.value = failure;
    _liveUITurn.value = liveUITurn;
    _toolCalls.value = List<AIToolCallPart>.unmodifiable(toolCalls);
    _pendingApproval.value = pendingApproval;
    _approvalState.value = approvalState;
    _hasWaitingInChat.value = hasWaitingInChat;
  }

  // A bug in the app's own function, which the failure to start on screen would hide.
  static Future<VoiceSession> _newVoiceSession(
    Future<VoiceSession> Function() createVoiceSession,
  ) async {
    try {
      return await createVoiceSession();
      // ignore: avoid_catching_errors
    } on Error catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'stream_agents_voice',
          context: ErrorDescription('while createVoiceSession made the voice session'),
        ),
      );
      rethrow;
    }
  }

  /// Makes the voice session of a call. Null for a preview.
  final Future<VoiceSession> Function()? _createVoiceSession;

  /// What leaving a call also does, once its voice session is left.
  final Future<void> Function()? _onLeave;

  /// Told once of each call as it is over: how it ended, and how long it lasted once joined.
  final void Function(VoiceCallOutcome outcome, Duration? duration)? _onOver;

  bool get _isPreview => _createVoiceSession == null;

  final _presence = ValueNotifier<VoicePresence>(_idlePresence);
  final _caption = ValueNotifier<VoiceCaption?>(null);
  final _isStarting = ValueNotifier<bool>(false);
  final _isJoined = ValueNotifier<bool>(false);
  final _callStartedAt = ValueNotifier<DateTime?>(null);
  final _isMuted = ValueNotifier<bool>(false);
  final _isCameraEnabled = ValueNotifier<bool>(false);
  final _cameraFacing = ValueNotifier<CameraFacing>(CameraFacing.back);
  final _failure = _LoggedFailure();
  final _call = ValueNotifier<video.Call?>(null);
  final _localParticipant = ValueNotifier<video.CallParticipantState?>(null);
  final _liveUITurn = ValueNotifier<Turn?>(null);
  final _toolCalls = ValueNotifier<List<AIToolCallPart>>(const []);
  final _pendingApproval = ValueNotifier<ToolApprovalRequest?>(null);
  final _approvalState = ValueNotifier<AIToolApprovalState>(const AIToolApprovalIdle());
  final _hasWaitingInChat = ValueNotifier<bool>(false);

  final _subscriptions = <StreamSubscription<Object?>>[];
  StreamSubscription<video.CallParticipantState?>? _localParticipantSub;
  final _approvalStates = <String, AIToolApprovalState>{};
  VoidCallback? _detachFromSession;

  VoiceSession? _voice;
  Set<String> _turnsBeforeVoice = const {};
  final _toolCallStarts = <String, DateTime>{};
  final _waitingInChat = WaitingInChatTracker();
  bool? _pendingMuted;

  AgentsException? _startFailure;
  AgentsException? _voiceFailure;
  AgentsException? _agentError;

  /// Whether a call was started that [_onOver] was not told of yet.
  var _isUnderWay = false;

  var _generation = 0;

  /// The voice session a start has in hand: the one it makes or, once a hang-up overtook it before
  /// it made one, the failed one it left. Null when it has none, or making it failed.
  Future<VoiceSession?>? _creating;
  Future<void>? _starting;
  Future<void>? _stopping;

  /// The voice sessions whose call is being left, which has the microphone until then.
  final _leaving = <VoiceSession>{};
  var _disposed = false;

  /// Combined voice presence (glow/wave indicator state, speaker, active skills).
  ValueListenable<VoicePresence> get presence => _presence;

  /// Live closed caption for the current spoken turn, or null before anything is captioned.
  ValueListenable<VoiceCaption?> get caption => _caption;

  /// Whether [start] is currently creating or joining the voice call.
  ValueListenable<bool> get isStarting => _isStarting;

  /// Whether this device is currently joined to the voice call.
  ValueListenable<bool> get isJoined => _isJoined;

  /// When this device joined the voice call, or null while it is on none.
  ValueListenable<DateTime?> get callStartedAt => _callStartedAt;

  /// Whether this device's microphone is muted.
  ValueListenable<bool> get isMuted => _isMuted;

  /// Whether this device's camera is enabled on the call.
  ValueListenable<bool> get isCameraEnabled => _isCameraEnabled;

  /// Which camera lens is currently configured.
  ValueListenable<CameraFacing> get cameraFacing => _cameraFacing;

  /// Unified failure covering start/join errors, [VoiceSession.failure], and agent-side error
  /// events (automatically cleared when the agent hears, responds, or speaks again).
  ValueListenable<AgentsException?> get failure => _failure;

  /// The active Stream Video [video.Call], or null when not joined.
  ValueListenable<video.Call?> get call => _call;

  /// Distinct local participant updates from [call], for rendering a camera preview.
  ValueListenable<video.CallParticipantState?> get localParticipant => _localParticipant;

  /// Latest agent turn with generated UI that arrived after voice mode started, or null.
  ValueListenable<Turn?> get liveUITurn => _liveUITurn;

  /// The tool calls of the agent's answer on the call, as the chat shows them
  /// ([AIToolCallPart.latestAnswer]): all of them until the agent starts to talk, then only those
  /// still running, and none once the answer is done. Turns from before the call are left out.
  ValueListenable<List<AIToolCallPart>> get toolCalls => _toolCalls;

  /// First tool approval request currently waiting for the user on this voice session, or null.
  ValueListenable<ToolApprovalRequest?> get pendingApproval => _pendingApproval;

  /// Approval submission state for [pendingApproval].
  ValueListenable<AIToolApprovalState> get approvalState => _approvalState;

  /// Whether the agent put something in the chat that waits for the person, such as interactive UI
  /// or a tool call to approve there, since they last said, typed or tapped something.
  ///
  /// A tool call that the call itself asks about, in [pendingApproval] or out loud, does not count.
  ///
  /// It is `false` again after [chatOpened], [hangUp] or the next [start]. A call that ends by itself
  /// does not clear it.
  ValueListenable<bool> get hasWaitingInChat => _hasWaitingInChat;

  /// Escape hatch exposing the active [VoiceSession], or null when not started.
  VoiceSession? get voiceSession => _voice;

  /// Current submission state of the answer to the tool call [toolCallId].
  AIToolApprovalState approvalStateOf(String toolCallId) =>
      _approvalStates[toolCallId] ?? const AIToolApprovalIdle();

  /// Starts and joins the voice call in a single step. A call being joined or on is left as it is.
  ///
  /// The microphone is on, unless it was muted since the last call ended or failed. Errors from
  /// making the voice session or joining the call are published to [failure] rather than thrown.
  Future<void> start({bool camera = false, CameraFacing facing = CameraFacing.back}) {
    if (_disposed) return Future<void>.value();
    if (_isPreview) {
      _batchUpdate(() {
        var changed = false;
        if (_set(_isStarting, false)) changed = true;
        if (_set(_isJoined, true)) changed = true;
        if (_set(_callStartedAt, _callStartedAt.value ?? DateTime.now())) changed = true;
        if (_set(_presence, _listeningPresence)) changed = true;
        if (_set(_failure, null)) changed = true;
        if (_set(_isCameraEnabled, camera)) changed = true;
        if (_set(_cameraFacing, facing)) changed = true;
        return changed;
      });
      return Future<void>.value();
    }
    if (_starting case final inFlight?) return inFlight;
    if (_voice?.call.value != null) return Future<void>.value();

    late final Future<void> tracked;
    tracked = _runStart(camera: camera, facing: facing).whenComplete(() {
      if (identical(_starting, tracked)) {
        _starting = null;
      }
    });
    _starting = tracked;
    return tracked;
  }

  Future<void> _runStart({required bool camera, required CameraFacing facing}) async {
    final generation = ++_generation;
    _isUnderWay = true;
    // Kept from a call that failed, or that went without a hang-up.
    final failed = _voice;
    if (failed != null) _unbindVoice();
    _startFailure = null;
    _voiceFailure = null;
    _agentError = null;
    _approvalStates.clear();
    _toolCallStarts.clear();
    _batchUpdate(() {
      var changed = false;
      if (_set(_isStarting, true)) changed = true;
      if (_toolCalls.value.isNotEmpty && _set(_toolCalls, const <AIToolCallPart>[])) changed = true;
      if (_set(_presence, _connectingPresence)) changed = true;
      if (_set(_failure, null)) changed = true;
      if (_forgetWaitingInChat()) changed = true;
      if (failed != null && _clearCallValues()) changed = true;
      return changed;
    });
    _reportVoiceActivity();

    try {
      final creatingVoiceSession = _makeVoiceSession(
        generation,
        failed: failed,
        hangingUp: _stopping,
      );
      final creating = creatingVoiceSession.then<VoiceSession?>(
        (created) => created,
        onError: (Object _) => null,
      );
      _creating = creating;
      final VoiceSession? voice;
      try {
        voice = await creatingVoiceSession;
      } finally {
        if (identical(_creating, creating)) {
          _creating = null;
        }
      }
      // Hung up meanwhile: the hang-up leaves what was made.
      if (voice == null || _disposed || generation != _generation) return;
      _bindVoice(voice);

      if (_pendingMuted case final muted?) {
        _pendingMuted = null;
        await voice.setMuted(muted);
        if (_disposed || generation != _generation) return;
      }

      await voice.join(camera: camera, facing: facing);
      if (!_disposed && generation == _generation) {
        // The voice session's streams tell of the join a moment after this start completes.
        _onCallChanged(voice.call.value);
        // Hung up by whoever was just told of it.
        if (_disposed || generation != _generation) return;
        final nextPresence = voice.presence.value;
        _voiceFailure = voice.failure.value;
        if (voice.call.value == null) _over(VoiceCallOutcome.failed);
        _batchUpdate(() {
          var changed = false;
          if (_set(_failure, _computeFailure())) changed = true;
          if (_set(_presence, nextPresence)) changed = true;
          return changed;
        });
      }
    } on Object catch (error) {
      if (!_disposed && generation == _generation) {
        _over(VoiceCallOutcome.failed);
        _startFailure = AgentsException.reporting(error);
        _batchUpdate(() {
          var changed = false;
          if (_set(_failure, _computeFailure())) changed = true;
          if (_voice == null && _set(_presence, _idlePresence)) changed = true;
          return changed;
        });
      }
    } finally {
      if (!_disposed && generation == _generation) {
        _batchUpdate(() {
          var changed = false;
          if (_set(_isStarting, false)) changed = true;
          if (_voice == null && _set(_presence, _idlePresence)) changed = true;
          if (_voice?.call.value == null && _clearMute()) changed = true;
          return changed;
        });
        _reportVoiceActivity();
      }
    }
  }

  /// Makes the voice session of the start [generation].
  ///
  /// [failed] is left first, for no longer than [_leaveFailedLimit]: a router that does not answer
  /// would hold the start up. [hangingUp] is waited for, so that a chat's agent is put on the call
  /// after it was taken off, not before. Once a hang-up overtook the start, it makes none and
  /// returns [failed], so that an [end] still ends its session.
  Future<VoiceSession?> _makeVoiceSession(
    int generation, {
    required VoiceSession? failed,
    required Future<void>? hangingUp,
  }) async {
    if (failed != null) {
      await failed
          .leave()
          .then<void>((_) {}, onError: (Object _) {})
          .timeout(_leaveFailedLimit, onTimeout: () {});
    }
    if (hangingUp != null) {
      await hangingUp.then<void>((_) {}, onError: (Object _) {});
    }
    if (_disposed || generation != _generation) return failed;
    return _createVoiceSession!();
  }

  /// Leaves the active voice call. The next one starts with the microphone on, unless it is muted
  /// again before.
  ///
  /// The `voice` of an [AgentSessionController] takes the agent back to writing and keeps the
  /// chat's session open. A voice session made with [VoiceSession.start] is closed.
  Future<void> hangUp() => _stop(endSession: false);

  /// Leaves the active voice call.
  @Deprecated('Use hangUp instead.')
  Future<void> leave() => hangUp();

  /// Leaves the active voice call and ends the underlying [AgentSession].
  Future<void> end() => _stop(endSession: true);

  /// Leaves the call, as [hangUp] does, and completes once it is left. Does nothing on a preview.
  Future<void> close() => _isPreview ? Future<void>.value() : hangUp();

  Future<void> _stop({required bool endSession}) {
    if (_disposed) return Future<void>.value();
    if (_isPreview) {
      _approvalStates.clear();
      _resetState();
      return Future<void>.value();
    }
    if (_voice == null && _creating == null) {
      // What a call that did not open left behind.
      _startFailure = null;
      _pendingMuted = null;
      _resetState();
      return _stopping ?? Future<void>.value();
    }

    ++_generation;
    final previousStop = _stopping;
    final creating = _voice == null ? _creating : null;
    final voice = _voice;
    if (voice != null && _isConnectingOrOn) _keepMicrophoneUntilLeft(voice);

    // This hang-up leaves what the start has in hand: another one finds nothing to leave, and
    // another start does not take the overtaken one for its own.
    _creating = null;
    _starting = null;
    _over(VoiceCallOutcome.cancelled);
    _unbindVoice();
    _approvalStates.clear();
    _startFailure = null;
    _voiceFailure = null;
    _agentError = null;
    _pendingMuted = null;
    _toolCallStarts.clear();
    _resetState();
    _batchUpdate(() => _toolCalls.value.isNotEmpty && _set(_toolCalls, const <AIToolCallPart>[]));

    return _scheduleStop(
      endSession: endSession,
      previousStop: previousStop,
      creating: creating,
      voice: voice,
    );
  }

  Future<void> _scheduleStop({
    required bool endSession,
    required Future<void>? previousStop,
    required Future<VoiceSession?>? creating,
    required VoiceSession? voice,
  }) {
    late final Future<void> tracked;
    tracked =
        _performStop(
          endSession: endSession,
          previousStop: previousStop,
          creating: creating,
          voice: voice,
        ).whenComplete(() {
          if (identical(_stopping, tracked)) {
            _stopping = null;
          }
          _reportVoiceActivity();
          if (_disposed) {
            _detachFromSession?.call();
            _detachFromSession = null;
          }
        });
    _stopping = tracked;
    _reportVoiceActivity();
    return tracked;
  }

  Future<void> _performStop({
    required bool endSession,
    required Future<void>? previousStop,
    required Future<VoiceSession?>? creating,
    required VoiceSession? voice,
  }) async {
    if (previousStop != null) {
      await previousStop.then<void>((_) {}, onError: (Object _) {});
    }
    // A call still being joined is left once its voice session is made. One never made can still
    // have put the agent on the call.
    final createdVoiceSession = voice ?? await creating;
    if (endSession && createdVoiceSession != null) {
      await createdVoiceSession.end().then<void>((_) {}, onError: (Object _) {});
      return;
    }
    // With no voice session to end, an end still takes the agent off the call.
    await createdVoiceSession?.leave().then<void>((_) {}, onError: (Object _) {});
    await _onLeave?.call().then<void>((_) {}, onError: (Object _) {});
  }

  /// Tells [_onOver] of the call under way, once, before its values are cleared. One that was
  /// joined ended, however it went after that; one that was not is over with [unjoined].
  void _over(VoiceCallOutcome unjoined) {
    if (!_isUnderWay) return;
    _isUnderWay = false;
    switch (_callStartedAt.value) {
      case final startedAt?:
        final lasted = DateTime.now().difference(startedAt);
        _onOver?.call(VoiceCallOutcome.ended, lasted.isNegative ? Duration.zero : lasted);
      case null:
        _onOver?.call(unjoined, null);
    }
  }

  /// Tells dictation whether this call uses the microphone: from when it starts connecting until it
  /// is left, or failed to join.
  void _reportVoiceActivity() {
    if (_isPreview) return;
    voiceActivity.setLive(this, isLive: (!_disposed && _isConnectingOrOn) || _leaving.isNotEmpty);
  }

  void _keepMicrophoneUntilLeft(VoiceSession voice) {
    if (!_leaving.add(voice)) return;
    // A voice session closes its values once its call is left.
    voice.call.stream.listen(
      null,
      onDone: () {
        _leaving.remove(voice);
        _reportVoiceActivity();
      },
    );
  }

  bool get _isConnectingOrOn => _isStarting.value || _isJoined.value;

  /// Toggles microphone mute state.
  Future<void> toggleMute() => setMuted(!_isMuted.value);

  /// Turns the microphone off when [muted] is true, or on when false.
  Future<void> setMuted(bool muted) async {
    if (_disposed) return;
    if (_isPreview) {
      _batchUpdate(() => _set(_isMuted, muted));
      return;
    }
    final voice = _voice;
    // With no call joined or being joined, it is for the next start, which makes a voice session.
    if (voice == null || (!_isStarting.value && voice.call.value == null)) {
      _pendingMuted = muted;
      _batchUpdate(() => _set(_isMuted, muted));
      return;
    }
    await voice.setMuted(muted);
  }

  /// Toggles the camera on or off, optionally switching to [facing].
  Future<void> toggleCamera({CameraFacing? facing}) =>
      setCameraEnabled(!_isCameraEnabled.value, facing: facing);

  /// Enables or disables the camera on the active call, optionally selecting [facing].
  Future<void> setCameraEnabled(bool enabled, {CameraFacing? facing}) async {
    if (_disposed) return;
    if (_isPreview) {
      _batchUpdate(() {
        var changed = false;
        if (_set(_isCameraEnabled, enabled)) changed = true;
        if (facing != null && _set(_cameraFacing, facing)) changed = true;
        return changed;
      });
      return;
    }
    final voice = _voice;
    if (voice == null) return;
    await voice.setCameraEnabled(enabled, facing: facing);
  }

  /// Switches between the front and back camera lenses.
  Future<void> switchCamera() async {
    if (_disposed) return;
    if (_isPreview) {
      final next = _cameraFacing.value == CameraFacing.back
          ? CameraFacing.front
          : CameraFacing.back;
      _batchUpdate(() => _set(_cameraFacing, next));
      return;
    }
    final voice = _voice;
    if (voice == null) return;
    await voice.switchCamera();
  }

  /// Selects the specified camera lens [facing].
  Future<void> setCameraFacing(CameraFacing facing) async {
    if (_disposed) return;
    if (_isPreview) {
      _batchUpdate(() => _set(_cameraFacing, facing));
      return;
    }
    if (_cameraFacing.value == facing) return;
    final voice = _voice;
    if (voice == null) return;
    if (_isCameraEnabled.value) {
      await voice.setCameraEnabled(true, facing: facing);
    } else {
      await voice.switchCamera();
    }
  }

  /// Routes call audio to the loudspeaker when [enabled] is true, or the earpiece otherwise.
  Future<void> setSpeakerEnabled(bool enabled) async {
    if (_disposed || _isPreview) return;
    final voice = _voice;
    if (voice == null) return;
    await voice.setSpeakerEnabled(enabled);
  }

  /// Allows or declines the tool call [toolCallId], which waits for the person. A declined call's
  /// step shows [summary].
  Future<void> decideTool(String toolCallId, {required bool allowed, String summary = ''}) async {
    if (_disposed) return;
    if (_isPreview) {
      _approvalStates.remove(toolCallId);
      if (_pendingApproval.value?.id == toolCallId) {
        _batchUpdate(() {
          var changed = false;
          if (_set(_pendingApproval, null)) changed = true;
          if (_set(_approvalState, const AIToolApprovalIdle())) changed = true;
          return changed;
        });
      }
      return;
    }
    final decision = allowed ? AIToolApprovalDecision.allowed : AIToolApprovalDecision.declined;
    final session = _voice?.session;
    if (session == null) {
      _setApprovalState(
        toolCallId,
        AIToolApprovalFailed(decision, StateError('No active voice session')),
      );
      return;
    }

    _setApprovalState(toolCallId, AIToolApprovalSending(decision));
    try {
      session.decide(toolCallId, allowed: allowed, summary: summary);
      if (_disposed) return;
      _approvalStates[toolCallId] = AIToolApprovalSent(decision);
      _syncApprovals(session.approvals.value);
    } on Object catch (error) {
      if (_disposed) return;
      _setApprovalState(toolCallId, AIToolApprovalFailed(decision, error));
    }
  }

  /// Says that the person sees the chat: [hasWaitingInChat] is `false` until the agent puts
  /// something new there.
  ///
  /// The voice views call it as they open the chat; call it too when the person gets there another
  /// way, and when they come back from it.
  void chatOpened() {
    _waitingInChat.markSeen();
    _batchUpdate(() => _set(_hasWaitingInChat, false));
  }

  /// Approves a pending tool call [request] on the active voice session.
  @Deprecated('Use decideTool(request.id, allowed: true) instead.')
  Future<void> approve(ToolApprovalRequest request) => decideTool(request.id, allowed: true);

  /// Declines a pending tool call [request] on the active voice session.
  @Deprecated('Use decideTool(request.id, allowed: false) instead.')
  Future<void> decline(ToolApprovalRequest request, {String summary = ''}) =>
      decideTool(request.id, allowed: false, summary: summary);

  void _setApprovalState(String toolCallId, AIToolApprovalState state) {
    _approvalStates[toolCallId] = state;
    if (_pendingApproval.value?.id == toolCallId) {
      _batchUpdate(() => _set(_approvalState, state));
    }
  }

  void _bindVoice(VoiceSession voice) {
    _voice = voice;
    final session = voice.session;
    _turnsBeforeVoice = {for (final turn in session.turns) turn.id};

    _subscriptions
      ..add(voice.presence.stream.listen((next) => _batchUpdate(() => _set(_presence, next))))
      ..add(voice.caption.stream.listen((next) => _batchUpdate(() => _set(_caption, next))))
      ..add(voice.call.stream.listen(_onCallChanged))
      ..add(voice.isMuted.stream.listen((next) => _batchUpdate(() => _set(_isMuted, next))))
      ..add(
        voice.isCameraEnabled.stream.listen(
          (next) => _batchUpdate(() => _set(_isCameraEnabled, next)),
        ),
      )
      ..add(
        voice.cameraFacing.stream.listen((next) => _batchUpdate(() => _set(_cameraFacing, next))),
      )
      ..add(
        voice.failure.stream.listen((next) {
          _voiceFailure = next;
          _batchUpdate(() => _set(_failure, _computeFailure()));
        }),
      )
      ..add(session.conversation.stream.listen(_onConversationChanged))
      ..add(session.approvals.stream.listen(_syncApprovals));

    if (session.isWatched) {
      _subscriptions.add(session.events().listen(_onSessionEvent, onError: (Object _) {}));
    }

    _syncFromVoice(voice);
  }

  void _syncFromVoice(VoiceSession voice) {
    _voiceFailure = voice.failure.value;
    _onCallChanged(voice.call.value);
    _onConversationChanged(voice.session.conversation.value);
    _syncApprovals(voice.session.approvals.value);
    _batchUpdate(() {
      var changed = false;
      if (_set(_presence, voice.presence.value)) changed = true;
      if (_set(_caption, voice.caption.value)) changed = true;
      if (_set(_isMuted, voice.isMuted.value)) changed = true;
      if (_set(_isCameraEnabled, voice.isCameraEnabled.value)) changed = true;
      if (_set(_cameraFacing, voice.cameraFacing.value)) changed = true;
      if (_set(_failure, _computeFailure())) changed = true;
      return changed;
    });
  }

  void _unbindVoice() {
    _voice = null;
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _subscriptions.clear();
    unawaited(_localParticipantSub?.cancel());
    _localParticipantSub = null;
  }

  void _onCallChanged(video.Call? next) {
    if (_disposed) return;
    final previous = _call.value;
    if (!identical(previous, next)) {
      unawaited(_localParticipantSub?.cancel());
      _localParticipantSub = null;
      if (next != null) {
        final initialLocal = next.state.value.localParticipant;
        _localParticipantSub = next.state.valueStream
            .map((state) => state.localParticipant)
            .distinct()
            .listen((participant) => _batchUpdate(() => _set(_localParticipant, participant)));
        _batchUpdate(() {
          var changed = false;
          if (_set(_call, next)) changed = true;
          if (_set(_callStartedAt, _callStartedAt.value ?? DateTime.now())) changed = true;
          if (_set(_localParticipant, initialLocal)) changed = true;
          // Last, so that whoever is told of it finds the rest of the call.
          if (_set(_isJoined, true)) changed = true;
          return changed;
        });
        _reportVoiceActivity();
        return;
      }
      if (_voice case final voice? when previous != null) _keepMicrophoneUntilLeft(voice);
    }
    if (previous != null && next == null) _over(VoiceCallOutcome.failed);
    _batchUpdate(() {
      var changed = false;
      if (_set(_call, next)) changed = true;
      if (_set(_isJoined, next != null)) changed = true;
      if (previous != null && next == null && _clearMute()) changed = true;
      if (next == null && _set(_callStartedAt, null)) changed = true;
      if (next == null && _set(_localParticipant, null)) changed = true;
      return changed;
    });
    _reportVoiceActivity();
  }

  void _onConversationChanged(Conversation conversation) {
    if (_disposed) return;
    Turn? latest;
    final turns = conversation.turns;
    for (var i = turns.length - 1; i >= 0; i--) {
      final turn = turns[i];
      if (!_turnsBeforeVoice.contains(turn.id) && turn.speaker.isAgent && turn.ui != null) {
        latest = turn;
        break;
      }
    }
    final session = _voice?.session;
    // On a call the router says the question of a tool of this session that asks first, and waits
    // for a spoken yes. A connector's call that waits is not asked aloud.
    bool isAskedAloud(AIToolCallPart call) =>
        call.status == AIToolCallStatus.awaitingApproval &&
        (session?.asksFirst(call.name) ?? false);
    final answer = AIToolCallPart.latestAnswer(
      conversation,
      excluding: _turnsBeforeVoice,
      startedAt: _toolCallStarts,
    );
    final calls = [for (final call in answer) call.copyWith(isAskedAloud: isAskedAloud(call))];
    _batchUpdate(() {
      var changed = false;
      if (_set(_liveUITurn, latest)) changed = true;
      if (!listEquals(_toolCalls.value, calls) && _set(_toolCalls, calls)) changed = true;
      if (_syncWaitingInChat()) changed = true;
      return changed;
    });
  }

  /// Inside a [_batchUpdate].
  bool _syncWaitingInChat() {
    if (_voice?.session case final session?) {
      _waitingInChat.update(
        session.turns,
        before: _turnsBeforeVoice,
        approvals: {for (final request in session.approvals.value) request.id},
        asksFirst: session.asksFirst,
      );
    }
    return _set(_hasWaitingInChat, _waitingInChat.hasWaiting);
  }

  /// Inside a [_batchUpdate].
  bool _forgetWaitingInChat() {
    _waitingInChat.clear();
    return _set(_hasWaitingInChat, false);
  }

  void _onSessionEvent(AgentEvent event) {
    if (_disposed) return;
    switch (event.kind) {
      case AgentEventKind.error:
        if (event.error case final error?) {
          _agentError = ReportedException(
            code: error.code,
            type: error.type,
            docUrl: error.docUrl,
            context: error.context,
            message: error.message,
          );
          _batchUpdate(() => _set(_failure, _computeFailure()));
        }
      case AgentEventKind.heard || AgentEventKind.responding || AgentEventKind.spoke:
        if (_agentError != null) {
          _agentError = null;
          _batchUpdate(() => _set(_failure, _computeFailure()));
        }
      default:
        break;
    }
  }

  void _syncApprovals(List<ToolApprovalRequest> approvals) {
    if (_disposed) return;
    final activeIds = {for (final request in approvals) request.id};
    _approvalStates.removeWhere((id, _) => !activeIds.contains(id));
    final first = approvals.firstOrNull;
    final nextState = first == null
        ? const AIToolApprovalIdle()
        : (_approvalStates[first.id] ?? const AIToolApprovalIdle());
    _batchUpdate(() {
      var changed = false;
      if (_set(_pendingApproval, first)) changed = true;
      if (_set(_approvalState, nextState)) changed = true;
      if (_syncWaitingInChat()) changed = true;
      return changed;
    });
  }

  AgentsException? _computeFailure() => _startFailure ?? _voiceFailure ?? _agentError;

  void _resetState() {
    _batchUpdate(() {
      var changed = false;
      // First that the call is over, so that what goes on showing it keeps its last values.
      if (_set(_isStarting, false)) changed = true;
      if (_clearCallValues()) changed = true;
      if (_set(_isMuted, false)) changed = true;
      if (_set(_presence, _idlePresence)) changed = true;
      if (_set(_failure, null)) changed = true;
      if (_forgetWaitingInChat()) changed = true;
      return changed;
    });
  }

  /// Turns the microphone back on after a call that failed or went. Inside a [_batchUpdate].
  bool _clearMute() {
    _pendingMuted = null;
    return _set(_isMuted, false);
  }

  /// Clears what follows a voice session and its call. Inside a [_batchUpdate].
  bool _clearCallValues() {
    var changed = false;
    if (_set(_isJoined, false)) changed = true;
    if (_set(_callStartedAt, null)) changed = true;
    if (_set(_caption, null)) changed = true;
    if (_set(_isCameraEnabled, false)) changed = true;
    if (_set(_call, null)) changed = true;
    if (_set(_localParticipant, null)) changed = true;
    if (_set(_liveUITurn, null)) changed = true;
    if (_set(_pendingApproval, null)) changed = true;
    if (_set(_approvalState, const AIToolApprovalIdle())) changed = true;
    return changed;
  }

  bool _set<T>(ValueNotifier<T> notifier, T next) {
    if (_disposed || notifier.value == next) return false;
    notifier.value = next;
    return true;
  }

  void _batchUpdate(bool Function() mutate) {
    if (_disposed) return;
    if (mutate() && !_disposed) {
      notifyListeners();
    }
  }

  Future<void> _beforeSessionClose() {
    if (_disposed) {
      return _stopping ?? Future<void>.value();
    }
    if (_isPreview) {
      if (_isJoined.value || _isStarting.value) {
        return hangUp();
      }
      return Future<void>.value();
    }
    if (_voice != null || _creating != null || _stopping != null) {
      return hangUp();
    }
    return Future<void>.value();
  }

  @override
  void dispose() {
    if (_disposed) return;
    ++_generation;
    final previousStop = _stopping;
    final creating = _voice == null ? _creating : null;
    final voice = _voice;
    if (voice != null && _isConnectingOrOn) _keepMicrophoneUntilLeft(voice);

    _disposed = true;
    _unbindVoice();
    _approvalStates.clear();

    _presence.dispose();
    _caption.dispose();
    _isStarting.dispose();
    _isJoined.dispose();
    _callStartedAt.dispose();
    _isMuted.dispose();
    _isCameraEnabled.dispose();
    _cameraFacing.dispose();
    _failure.dispose();
    _call.dispose();
    _localParticipant.dispose();
    _liveUITurn.dispose();
    _toolCalls.dispose();
    _pendingApproval.dispose();
    _approvalState.dispose();
    _hasWaitingInChat.dispose();

    if (voice != null || creating != null) {
      unawaited(
        _scheduleStop(
          endSession: false,
          previousStop: previousStop,
          creating: creating,
          voice: voice,
        ),
      );
    } else if (_stopping == null) {
      _detachFromSession?.call();
      _detachFromSession = null;
    }

    _reportVoiceActivity();
    super.dispose();
  }
}

// The views say an agent's report in a few fixed words, so this logs all of it, once per report.
class _LoggedFailure extends ValueNotifier<AgentsException?> {
  _LoggedFailure() : super(null);

  @override
  set value(AgentsException? next) {
    if (next is ReportedException && next != value) {
      developer.log(
        'the agent reported a failure: code ${next.code}, type ${next.type}, '
        'context ${next.context}: ${next.message}',
        name: 'stream_agents_voice',
        error: next,
      );
    }
    super.value = next;
  }
}

/// Thrown by a chat's start that a hang-up overtook while its session opened.
final class _StartOvertaken implements Exception {
  const _StartOvertaken();
}
