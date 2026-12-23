// Sibling Flutter package bridging internal hooks in stream_agents_core.
// ignore_for_file: invalid_use_of_internal_member

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:stream_agents_core/stream_agents_core.dart';

import 'package:stream_agents_ui/src/chat/chat.dart';
import 'agent_session_engine.dart';
import 'agent_session_state.dart';
import 'agent_session_turn_state.dart';
import 'message_composer_controller.dart';
import 'offline_error.dart';
import 'preview_agent_session_engine.dart';
import 'session_connection_state.dart';
import 'thinking_status.dart';

typedef _LifecycleHook = ({Future<void> Function()? onBeforeClose, VoidCallback? onDispose});

/// Unified Flutter state holder for a Stream Agents conversation.
///
/// Directly owns the message list, optimistic pending message, turn status, agent activity,
/// pagination, tool-call tracking, tool approvals, connector authorizations, and [composer] —
/// with zero transport-wrapper indirection.
///
/// Made with [AgentSessionController.create] for a session the app makes,
/// [AgentSessionController.fromSession] for one it already has, or [AgentSessionController.preview]
/// for previews, demos and tests that touch no network.
final class AgentSessionController extends ChangeNotifier {
  /// Opens the session [createSession] makes and follows its conversation.
  ///
  /// [createSession] is called again on each attempt to open after it threw or returned a session
  /// that has stopped, such as one closed, detached or ended, which fails the open, and on Retry
  /// after the session's socket stopped for good: a session that carries on the same id, such as
  /// from `agents.sessions.attach(id, start: false)`, keeps the conversation, while `agents.chat`
  /// starts an empty one.
  ///
  /// If [startsImmediately] is `false`, the session opens once the person asks something or starts
  /// voice, or when [open] is called. [close] and [dispose] end the session unless [closeOnDispose]
  /// is `false`, which detaches it; it is never deleted.
  AgentSessionController.create({
    required this._createSession,
    this._closeOnDispose = true,
    bool startsImmediately = true,
    MessageComposerController? composer,
    this._onSignIn,
    this._requestBuilder,
    this._onRate,
  }) : _ownsComposer = composer == null,
       _state = AgentSessionState(),
       _composer = composer ?? MessageComposerController() {
    _engine = _ControllerEngine(this);
    _start(startsImmediately);
  }

  /// Follows [session], which is already open. Opening fails if it has stopped.
  ///
  /// [close] and [dispose] detach it unless [closeOnDispose] is `true`.
  AgentSessionController.fromSession(
    AgentSession session, {
    this._closeOnDispose = false,
    MessageComposerController? composer,
    this._onSignIn,
    this._requestBuilder,
    this._onRate,
  }) : _createSession = (() async => session),
       _ownsComposer = composer == null,
       _state = AgentSessionState(),
       _composer = composer ?? MessageComposerController() {
    _engine = _ControllerEngine(this);
    _current = session;
    _state.update(session: session);
    _start(true);
  }

  /// Creates a zero-network session controller pre-populated with preview state for widget
  /// previews, demos, and tests.
  ///
  /// Seeds [messages] synchronously and uses [onSend] (when supplied) to answer user messages
  /// locally without touching any backend, router, or WebSocket.
  ///
  /// [connection] defaults to connecting when [isOpening] is true, failed with [error] when it is
  /// set, and ready otherwise. An `activity` gives its label and skills to a [status] of
  /// `ThinkingStatusThinking()` that has none of its own.
  AgentSessionController.preview({
    List<AIMessage> messages = const [],
    Future<String> Function(String text)? onSend,
    SessionConnectionState? connection,
    @Deprecated('Use connection instead.') bool isOpening = false,
    @Deprecated('No longer needed: a preview has no session.') bool isConnected = true,
    bool isReconnecting = false,
    bool isOffline = false,
    @Deprecated('Use status or connection instead.') AgentsException? error,
    @Deprecated('Use status instead: ThinkingStatusThinking carries the label and skills.')
    AIAgentActivity? activity,
    ThinkingStatus status = const ThinkingStatusIdle(),
    List<AIToolCallPart> activeToolCalls = const [],
    List<ToolApprovalRequest> pendingApprovals = const [],
    MessageComposerController? composer,
    this._onSignIn,
    this._onRate,
  }) : _createSession = _noSession,
       _closeOnDispose = false,
       _requestBuilder = null,
       _ownsComposer = composer == null,
       _state = AgentSessionState.seeded(
         messages: messages,
         connection:
             connection ??
             (isOpening
                 ? const SessionConnectionConnecting()
                 : error != null
                 ? SessionConnectionFailed(
                     message: error.message,
                     cause: error,
                     isOffline: isOfflineError(error),
                   )
                 : const SessionConnectionReady()),
         status: status,
         activeToolCalls: activeToolCalls,
         pendingApprovals: pendingApprovals,
         isReconnecting: isReconnecting,
         isOffline: isOffline || (connection is SessionConnectionFailed && connection.isOffline),
       ),
       _composer = composer ?? MessageComposerController() {
    _engine = PreviewAgentSessionEngine(
      _state,
      onSend: onSend,
      onSignIn: _onSignIn,
      isConnected: isConnected,
      error: error,
      activity: activity,
    );
    _followState();
  }

  /// The composer controller associated with this session.
  MessageComposerController get composer => _composer;

  /// The [AgentSession] this controller follows, from when it is made or given, before it is open.
  /// `null` before then and once closed.
  AgentSession? get session => _state.session.value;

  /// Current user id, if any.
  String? get currentUserId => _current?.backend.user?.id;

  /// Whether a connector sign-in handler was supplied to this controller.
  bool get hasSignInHandler => _onSignIn != null;

  /// Current conversation messages, oldest first.
  ValueListenable<List<AIMessage>> get messages => _state.messages;

  /// Optimistic user message currently being submitted, or `null`.
  ValueListenable<AIPendingMessage?> get pendingMessage => _state.pendingMessage;

  /// Whether the conversation shows anything: a message, or a question waiting to be sent.
  ValueListenable<bool> get hasMessages => _state.hasMessages;

  /// What the agent is doing about the latest question.
  ///
  /// Idle, thinking, streaming its reply, or the error a question, the agent's answer or older
  /// messages ran into.
  ValueListenable<ThinkingStatus> get status => _state.status;

  /// Whether older messages are available to load via [loadOlderMessages].
  ValueListenable<bool> get hasOlderMessages => _state.hasOlderMessages;

  /// Whether [loadOlderMessages] is currently fetching a page.
  ValueListenable<bool> get isLoadingOlderMessages => _state.isLoadingOlderMessages;

  /// Ratings given to replies in this session, keyed by [AIMessage.id].
  ValueListenable<Map<String, AIMessageRating>> get ratings => _state.ratings;

  /// Submission state of inline tool approval cards, keyed by tool call id.
  ValueListenable<Map<String, AIToolApprovalState>> get toolApprovalStates =>
      _state.toolApprovalStates;

  /// Submission state of inline tool authorization cards, keyed by tool call id.
  ValueListenable<Map<String, AIToolAuthorizationState>> get toolAuthorizationStates =>
      _state.toolAuthorizationStates;

  /// How far opening the session has got.
  ///
  /// Idle until a session that opens on demand is needed, then connecting, and ready once its
  /// conversation shows and its socket is open, or failed. A socket that drops or stops after that
  /// leaves it ready; the session's `isConnected` and `failure` report that.
  ValueListenable<SessionConnectionState> get connection => _state.connection;

  /// Whether a question was sent, even one stopped or taken back since.
  @internal
  bool get hasSent => _state.hasSent;

  /// Whether the open session's socket dropped and is being opened again: not once it stopped for
  /// good ([AgentSession.failure]) or ended, nor for a session opened with no socket.
  ValueListenable<bool> get isReconnecting => _state.isReconnecting;

  /// Whether what failed did so for want of a network: opening the session, a question, or the
  /// session's socket.
  ValueListenable<bool> get isOffline => _state.isOffline;

  /// Pending client tool approval requests waiting on the session.
  ValueListenable<List<ToolApprovalRequest>> get pendingApprovals => _state.pendingApprovals;

  /// The tool calls of the answer the agent is working on, every one since the person last spoke,
  /// before they show on its reply ([AIToolCallPart.latestAnswer]): all of them until it starts to
  /// write, then only those not finished. Empty once the agent is done. A call the session holds
  /// for the person's approval ([pendingApprovals]) shows as awaiting approval.
  ValueListenable<List<AIToolCallPart>> get activeToolCalls => _state.activeToolCalls;

  /// When the calls seen in the agent's answers began, keyed by id: when each was first seen, less
  /// how long it had run by then, on this device's clock.
  ValueListenable<Map<String, DateTime>> get toolCallStartTimes => _state.toolCallStartTimes;

  /// Live activity reported by the agent while answering a turn, or `null`.
  @Deprecated('Use status instead: ThinkingStatusThinking carries the label and skills.')
  ValueListenable<AIAgentActivity?> get activity => _state.activity;

  /// The id of the session once it is open, kept after [close].
  @Deprecated('Use session?.id instead.')
  ValueListenable<String?> get activeSessionId => _state.activeSessionId;

  /// Whether the session is being opened, its conversation and its socket included: [connection] is
  /// [SessionConnectionConnecting] and the controller is not closed.
  @Deprecated('Use connection instead.')
  ValueListenable<bool> get isOpening => _state.isOpening;

  /// Whether the underlying session socket is currently connected.
  @Deprecated('Use session?.isConnected instead.')
  ValueListenable<bool> get isConnected => _state.isConnected;

  /// Unified error covering open, send (photos that could not be read and generated UI actions
  /// included), loading older messages, the agent failing to answer, and session failures.
  /// [canRetry] says whether [retry] can help with it.
  ///
  /// [status] has a question, the answer or older messages that failed, [connection] a failure to
  /// open, and the session's [AgentSession.failure] its socket stopping for good.
  @Deprecated('Use status, connection or session?.failure instead.')
  ValueListenable<AgentsException?> get error => _state.error;

  /// Whether the user can send a message right now: until [close], a question asked before the
  /// session is open waits for it.
  @Deprecated('No longer needed: a question waits for the session to open.')
  bool get canSend => !_closed;

  /// Whether [retry] can help with [error]. False only for the agent failing to answer with no
  /// failed send, and for photos that could not be read, which fail the same way each time:
  /// [retry] then dismisses the error instead, as [clearError] does.
  @Deprecated('Use ThinkingStatusError.canRetry on status instead.')
  bool get canRetry => _engine.canRetry;

  /// Whether [clearError] clears [error], so a banner can offer to dismiss it: a failed send, the
  /// agent failing to answer, or a failed load of older messages.
  ///
  /// [clearError] dismisses any [ThinkingStatusError] in [status].
  @Deprecated('No longer needed: clearError dismisses any error in status.')
  bool get canClearError => _engine.canClearError;

  /// Current rating for [messageId], or `null` if unrated.
  AIMessageRating? ratingOf(String messageId) => _state.ratings.value[messageId];

  /// Current approval submission state for [toolCallId].
  AIToolApprovalState approvalStateOf(String toolCallId) =>
      _state.toolApprovalStates.value[toolCallId] ?? const AIToolApprovalIdle();

  /// Current authorization submission state for [toolCallId].
  AIToolAuthorizationState authorizationStateOf(String toolCallId) =>
      _state.toolAuthorizationStates.value[toolCallId] ?? const AIToolAuthorizationIdle();

  /// Opens the session and channel synchronizer idempotently (single-flight).
  ///
  /// The returned future fails with [AIConversationCancelledException] once this is closed, and
  /// always for a preview.
  Future<AgentSession> open() {
    if (_closed) return Future<AgentSession>.error(const AIConversationCancelledException());
    return _engine.open();
  }

  /// Tries again on what failed: opening the session, its socket, a question or older messages.
  ///
  /// An error trying again cannot help with ([ThinkingStatusError.canRetry] false) is dismissed
  /// instead. A call while a retry runs waits for that retry.
  Future<void> retry() {
    if (_closed || _disposed) return Future<void>.value();
    return _retrying ??= _engine.retry().whenComplete(() => _retrying = null);
  }

  /// Clears a failed send, taking back the question that could not be sent, the agent failing to
  /// answer, and a failed load of older messages.
  ///
  /// A question whose photos could not be read goes back to the composer without them. A failure
  /// to open stays in [connection] until [retry] or the next question opens the session again.
  void clearError() {
    if (_disposed) return;
    _engine.clearError();
  }

  /// Sends [text] with optional [attachments] and [chatOption] to the agent. [uiAction] is what
  /// the person did in the UI an earlier reply showed, which [text] says in words.
  Future<void> createResponse(
    String text, {
    List<ComposerAttachment> attachments = const [],
    ChatOption? chatOption,
    Map<String, Object?>? uiAction,
    bool isRegenerate = false,
  }) async {
    if (_closed || _disposed) return;
    final trimmed = text.trim();
    if (trimmed.isEmpty && attachments.isEmpty && uiAction == null) return;

    await _engine.send(
      AIRequestContext(
        text: text,
        attachments: List<ComposerAttachment>.unmodifiable(attachments),
        chatOption: chatOption,
        uiAction: uiAction,
        isRegenerate: isRegenerate,
      ),
    );
  }

  /// Sends a generated UI [action] as the person's next question: its label, with what they did.
  /// Waits for a session that is still opening, as an attached one is while its history shows.
  Future<void> sendUIAction(AIUIAction action) =>
      createResponse(action.label, uiAction: action.toJson());

  /// Stops the reply in flight and cancels any pending send still awaiting [open]. A question it
  /// cancels goes back into the composer if that is empty, also when the session then fails to
  /// open, and [retry] then opens the session again without sending it.
  Future<void> interrupt() async {
    if (_disposed) return;
    await _engine.interrupt();
  }

  /// Loads older channel messages if available.
  Future<void> loadOlderMessages() async {
    if (_closed || _disposed) return;
    await _engine.loadOlderMessages();
  }

  /// Records a thumbs-up or thumbs-down [rating] for [reply] (or clears it when `null`).
  Future<void> rate(AIMessage reply, AIMessageRating? rating) async {
    if (_disposed) return;
    _state.batch(() => _state.setRating(reply.id, rating));
    await _onRate?.call(reply, rating);
  }

  /// Re-asks the user prompt immediately preceding [reply], if one exists.
  Future<void> regenerate(AIMessage reply) async {
    if (_closed || _disposed) return;
    final current = _state.messages.value;
    final index = current.indexWhere((m) => m.id == reply.id);
    if (index <= 0) return;
    for (var i = index - 1; i >= 0; i--) {
      final candidate = current[i];
      if (candidate.role == MessageRole.user && candidate.text.trim().isNotEmpty) {
        await createResponse(
          candidate.text,
          chatOption: _composer.selectedChatOption,
          isRegenerate: true,
        );
        return;
      }
    }
  }

  /// Approves or declines a pending tool call directly on the session.
  Future<void> decideTool(String toolCallId, {required bool allowed, String summary = ''}) async {
    if (_closed || _disposed) return;
    await _engine.decideTool(toolCallId, allowed: allowed, summary: summary);
  }

  /// Opens [url], the sign-in page for [toolCallId], with `onSignIn`.
  ///
  /// Fails [toolCallId]'s sign-in instead unless the newest message that may ask this user
  /// ([AIMessage.canAsk]) shows it waiting for a sign-in at [url].
  Future<void> connectTool(String toolCallId, String url) =>
      _authorizeTool(toolCallId, Uri.tryParse(url), retry: false);

  /// Retries [call]'s connector sign-in that expired or failed.
  ///
  /// Opens the sign-in page again while [call] still waits for it, and otherwise asks the agent to
  /// start a new sign-in, unless an earlier one is on its way or the agent is answering.
  Future<void> retryToolAuthorization(AIToolCallPart call) async {
    if (_closed || _disposed) return;
    final shown = _shownAuthorizationCall(call.id, retry: true);
    final authorization = shown?.authorization;
    if (shown == null || authorization == null) {
      _setToolAuthorizationState(
        call.id,
        AIToolAuthorizationFailed(_authorizationNotShown(call.id)),
      );
    } else if (shown.canRetryAuthorization(userId: currentUserId)) {
      // The button stays while the session opens and the agent answers, so a second tap would ask
      // twice.
      if (_askingAgainToSignIn || _state.status.value.isBusy) return;
      _askingAgainToSignIn = true;
      try {
        await createResponse('Please try connecting ${_connectorName(authorization)} again.');
      } finally {
        _askingAgainToSignIn = false;
      }
    } else {
      await _authorizeTool(call.id, authorization.launchUrl, retry: false);
    }
  }

  static String _connectorName(AIToolAuthorization authorization) {
    final provider = authorization.providerName?.trim() ?? '';
    if (provider.isNotEmpty) return provider;
    final title = authorization.title.trim();
    const prefix = 'connect ';
    if (!title.toLowerCase().startsWith(prefix)) return title;
    final stripped = title.substring(prefix.length).trim();
    return stripped.isEmpty ? title : stripped;
  }

  /// Declines a connector tool's sign-in prompt ("Not now") at the router, when the newest message
  /// that may ask this user ([AIMessage.canAsk]) shows the call waiting for them to sign in.
  Future<void> declineToolAuthorization(AIToolCallPart call) async {
    if (_closed || _disposed) return;
    if (_shownAuthorizationCall(call.id, retry: false) == null) {
      _setToolAuthorizationState(
        call.id,
        AIToolAuthorizationFailed(_authorizationNotShown(call.id)),
      );
      return;
    }
    await _engine.declineToolAuthorization(call.id);
  }

  /// Disconnects channel sync and ends or detaches the underlying session according to
  /// `closeOnDispose`.
  Future<void> close() {
    // Called again from a listener the close tells, before [_closing] is set.
    if (_closed) return _closing ?? Future<void>.value();
    return _closing = _doClose();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    if (_ownsComposer) {
      _composer.dispose();
    }
    final hooks = List<_LifecycleHook>.of(_lifecycleHooks);
    _lifecycleHooks.clear();
    for (final hook in hooks) {
      hook.onDispose?.call();
    }
    // Disposed from a listener, the state throws in debug builds, and the session still has to go.
    try {
      _state
        ..update(session: null)
        ..dispose();
    } finally {
      if (!_closed) {
        unawaited(_closing = _doClose(extraHooks: hooks));
      }
      super.dispose();
    }
  }

  /// Retries opening the session after a failure, publishing any new failure to [error].
  @Deprecated('Use retry instead.')
  Future<void> retryOpen() async {
    if (_closed || _disposed) return;
    await _engine.retryOpen();
  }

  /// Use [createResponse].
  @Deprecated('Use createResponse instead.')
  Future<void> send(
    String text, {
    List<ComposerAttachment> attachments = const [],
    ChatOption? chatOption,
    Map<String, Object?>? uiAction,
    bool isRegenerate = false,
  }) => createResponse(
    text,
    attachments: attachments,
    chatOption: chatOption,
    uiAction: uiAction,
    isRegenerate: isRegenerate,
  );

  /// Use [interrupt].
  @Deprecated('Use interrupt instead.')
  Future<void> stop() => interrupt();

  /// Use [connectTool], or [retryToolAuthorization] for a sign-in that expired or failed.
  @Deprecated('Use connectTool or retryToolAuthorization instead.')
  Future<void> authorizeTool(AIToolCallPart call) async {
    if (call.authorization case final authorization?) {
      await _authorizeTool(call.id, authorization.launchUrl, retry: true);
    }
  }

  final Future<AgentSession> Function() _createSession;
  final bool _closeOnDispose;
  final Future<bool> Function(String url)? _onSignIn;
  final AgentRequestOptions Function(AIRequestContext request)? _requestBuilder;
  final Future<void> Function(AIMessage reply, AIMessageRating? rating)? _onRate;
  final bool _ownsComposer;
  final MessageComposerController _composer;

  final _lifecycleHooks = <_LifecycleHook>[];

  final AgentSessionState _state;
  late final AgentSessionEngine _engine;

  final _sessionSubscriptions = <StreamSubscription<Object?>>[];
  final _startTimesByCallId = <String, DateTime>{};

  var _nextLocalId = 0;

  late SessionConnectionState _connection;
  // The session in hand: [_readySession] once open, and before that one that is still opening
  // or that could not finish opening. Once closed, [session] is `null` while this one is let go of.
  AgentSession? _current;
  AIChannelSync? _channelSync;
  Future<AgentSession>? _opening;
  Future<void>? _closing;
  AgentsException? _sessionFailure;

  AgentSessionTurnState _turnValue = const AgentSessionTurnState();

  AgentSessionTurnState get _turn => _turnValue;

  // Shows each change. What shows along with something else sets [_turnValue] instead.
  set _turn(AgentSessionTurnState next) {
    if (identical(next, _turnValue)) return;
    _turnValue = next;
    _state.batch(
      () => _state.update(hasSent: next.lastRequest != null, pendingMessage: next.pending),
    );
    _syncDerivedState();
  }

  var _stops = 0;
  Future<void>? _retrying;
  var _closed = false;
  var _askingAgainToSignIn = false;
  var _disposed = false;

  void _start(bool opensNow) {
    _connection = opensNow ? const SessionConnectionConnecting() : const SessionConnectionIdle();
    _state.update(isOpening: opensNow, connection: _connection);
    _followState();
    if (opensNow) {
      unawaited(open().then<void>((_) {}, onError: (Object _) {}));
    }
  }

  void _followState() {
    _state
      ..addListener(_onStateChanged)
      ..status.addListener(_onStatusChanged);
    // A composer the app uses again may have been left generating by another conversation.
    _onStatusChanged();
  }

  static Future<AgentSession> _noSession() =>
      Future<AgentSession>.error(const AIConversationCancelledException());

  Future<AgentSession> _openSession() {
    if (_readySession case final existing?) return Future<AgentSession>.syncValue(existing);
    return _connect();
  }

  AgentSession? get _readySession => _connection is SessionConnectionReady ? _current : null;

  Future<AgentSession> _connect() {
    if (_opening case final inFlight?) return inFlight;
    late final Future<AgentSession> tracked;
    tracked = _doOpen().whenComplete(() {
      if (identical(_opening, tracked)) _opening = null;
    });
    return _opening = tracked;
  }

  Future<AgentSession> _doOpen() async {
    _connection = const SessionConnectionConnecting();
    _syncOpening();

    try {
      final AgentSession session;
      final previous = _current;
      if (previous != null && previous.failure.value == null && !previous.hasStopped) {
        // Made by an attempt that could not finish opening it.
        session = previous;
      } else {
        session = await _newSession();
        if (previous != null && !identical(previous, session)) {
          _cancelSessionSubscriptions();
          _sessionFailure = null;
          // Shows with the conversation of the new session.
          _turnValue = _turn.carriedInto(sameConversation: previous.id == session.id);
        }
        _hold(session);
        if (previous != null && !identical(previous, session)) {
          // Could not finish opening and has stopped since, so another takes its place. One the
          // new session carries on is only detached: ending it would end the new session too.
          unawaited(
            previous.id == session.id
                ? previous.detach().then<void>((_) {}, onError: (Object _) {})
                : _release(previous),
          );
        }
      }
      if (session.hasStopped) {
        throw session.failure.value ??
            const ConfigurationException(
              'the session to open has stopped: it was closed, detached or ended',
            );
      }
      // An earlier attempt's history, kept while it failed, gives way to this attempt's. Kept too
      // when this attempt fails before it has a session to open.
      _channelSync?.disconnect();
      _channelSync = null;
      _syncOpening();

      if (_closed) throw const AIConversationCancelledException();

      // Started alongside its channel, so a session returned before its socket opened shows its
      // history meanwhile. One already starting is not started twice.
      final watching = session.isWatched && !session.isConnected.value
          ? (session.start()..ignore())
          : null;

      final sync = await AIChannelSync.open(
        session,
        onMessages: _onSyncMessages,
        onAgentState: _onAgentState,
      );

      if (_closed) {
        sync.disconnect();
        throw const AIConversationCancelledException();
      }

      _channelSync = sync;

      if (watching != null) {
        await watching;
      }

      if (_closed) {
        sync.disconnect();
        _channelSync = null;
        throw const AIConversationCancelledException();
      }

      // Followed first, so an update it makes comes before the session shows as open.
      _followSession(session);
      _connection = const SessionConnectionReady();
      // One update, so what listens reads the open session, its socket and its id together.
      _state.batch(() {
        _state.update(activeSessionId: session.id);
        _applyDerivedState();
        return true;
      });
      return session;
    } on Object catch (error) {
      // The session stays in hand: the next attempt opens it again, or replaces it once it has
      // stopped, and closing lets go of it.
      if (_closed) throw const AIConversationCancelledException();
      final failure = reportingFailure(error);
      _connection = SessionConnectionFailed(
        message: failure.message,
        cause: failure,
        isOffline: isOfflineError(failure),
      );
      _syncDerivedState();
      rethrow;
    }
  }

  Future<AgentSession> _newSession() async {
    // A bug in the app's own function, which the failure to connect on screen would hide.
    try {
      return await _createSession();
      // ignore: avoid_catching_errors
    } on Error catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'stream_agents_ui',
          context: ErrorDescription('while createSession made the session'),
        ),
      );
      rethrow;
    }
  }

  void _hold(AgentSession? session) {
    if (identical(_current, session)) return;
    _current = session;
    _state.batch(() {
      if (!_closed) _state.update(session: session);
      return true;
    });
  }

  void _onSyncMessages(List<AIMessage> nextMessages, bool hasOlder) {
    if (_disposed) return;

    _turnValue = _turn.received(nextMessages);
    _state.batch(() {
      final changed = _state.update(
        messages: nextMessages,
        hasOlderMessages: hasOlder,
        pendingMessage: _turn.pending,
      );
      return _applyDerivedState() || changed;
    });
  }

  void _onAgentState(ConversationState? state) {
    if (_disposed) return;
    _turn = _turn.changed(state);
  }

  void _followSession(AgentSession session) {
    _cancelSessionSubscriptions();
    _sessionSubscriptions
      ..add(session.isConnected.stream.listen((_) => _syncDerivedState()))
      ..add(
        session.failure.stream.listen((failure) {
          _sessionFailure = failure;
          _syncDerivedState();
        }),
      )
      ..add(
        session.conversation.stream.listen((conversation) {
          _syncToolCalls(conversation);
          _syncDerivedState();
        }),
      )
      ..add(session.on(AgentEventKind.error, _onAgentEvent))
      ..add(session.on(AgentEventKind.responding, _onAgentEvent))
      ..add(
        session.approvals.stream.listen((approvals) {
          _state.batch(
            () =>
                _state.update(pendingApprovals: List<ToolApprovalRequest>.unmodifiable(approvals)),
          );
          _syncToolCalls(session.conversation.value, approvals: approvals);
        }),
      );
    _sessionFailure = session.failure.value;
    _state.batch(
      () => _state.update(
        pendingApprovals: List<ToolApprovalRequest>.unmodifiable(session.approvals.value),
      ),
    );
    _syncToolCalls(session.conversation.value, approvals: session.approvals.value);
  }

  // The model failing to write an answer means nothing more of it comes; the agent answering
  // again takes that back.
  void _onAgentEvent(AgentEvent event) {
    if (_disposed) return;
    if (event.kind == AgentEventKind.responding) {
      _turn = _turn.responding();
    } else if (const {'llm', 'sts'}.contains(event['context'])) {
      final error = event.error;
      _turn = _turn.couldNotAnswer(
        ReportedException(
          code: error?.code ?? '',
          type: error?.type ?? '',
          context: '${event['context']}',
          message: error?.message ?? '',
        ),
      );
    }
  }

  void _syncToolCalls(Conversation conversation, {List<ToolApprovalRequest>? approvals}) {
    if (_disposed) return;
    final known = _startTimesByCallId.length;
    final answer = AIToolCallPart.latestAnswer(conversation, startedAt: _startTimesByCallId);
    final startTimesAdded = _startTimesByCallId.length != known;

    final activeApprovals =
        approvals ?? _readySession?.approvals.value ?? _state.pendingApprovals.value;
    final waiting = {for (final request in activeApprovals) request.id};
    final nextCalls = waiting.isEmpty
        ? answer
        : List<AIToolCallPart>.unmodifiable([
            for (final call in answer)
              if (waiting.contains(call.id) && call.isRunning)
                call.copyWith(status: AIToolCallStatus.awaitingApproval)
              else
                call,
          ]);

    _state.batch(
      () => _state.update(
        activeToolCalls: nextCalls,
        toolCallStartTimes: startTimesAdded
            ? Map<String, DateTime>.unmodifiable(_startTimesByCallId)
            : null,
      ),
    );
  }

  void _syncOpening() => _state.batch(() {
    final error = _computeError();
    final changed = _state.update(
      isOffline: isOfflineError(error),
      isOpening: _computeOpening(),
      error: error,
    );
    return _state.update(connection: _connection) || changed;
  });

  void _cancelSessionSubscriptions() {
    for (final subscription in _sessionSubscriptions) {
      unawaited(subscription.cancel());
    }
    _sessionSubscriptions.clear();
  }

  Future<void> _send(AIRequestContext request) async {
    if (_closed || _disposed) return;
    await _performSend(request);
  }

  Future<void> _performSend(AIRequestContext request) async {
    _checkNotClosed();
    final pending = AIPendingMessage(
      id: 'pending-${++_nextLocalId}',
      text: request.text,
      attachments: [for (final item in request.attachments) item.toMessageAttachment()],
      createdAt: DateTime.now(),
    );
    _turn = _turn.asked(request, pending: pending, anchor: _state.messages.value.lastOrNull?.id);

    final stops = _stops;
    try {
      final session = await open();
      _checkNotStopped(stops, request);

      final encoded = await Photos.trySources(request.attachments);
      _checkNotStopped(stops, request);

      if (encoded.failed.isNotEmpty) {
        // The turn is another question's by now.
        if (!identical(_turn.lastRequest, request)) return;
        _turn = _turn.photosUnreadable(
          encoded.failed,
          UnreadablePhotosException([
            for (final file in encoded.failed)
              if (file.name.isNotEmpty) file.name else file.path,
          ]),
        );
        return;
      }

      final reqOptions = _requestBuilder?.call(request);
      _turn = _turn.posted();
      await session.responses.create(
        request.text,
        images: encoded.images,
        audio: reqOptions?.audio,
        maxOutputTokens: reqOptions?.maxOutputTokens,
        reasoningEffort: reqOptions?.reasoningEffort,
        uiAction: request.uiAction ?? reqOptions?.uiAction,
      );
      // Another question asked since would be stopped along with this one.
      if (stops != _stops && identical(_turn.lastRequest, request)) {
        await interrupt();
      }
    } on AIConversationCancelledException {
      // [interrupt] already cleared it, and another question may be waiting since.
      if (stops != _stops) return;
      _turn = _turn.stopped();
    } on Object catch (error) {
      // A stopped question isn't a failed send, so [retry] only opens the session again.
      if (stops != _stops) {
        if (!_closed) _restoreDraft(request);
        return;
      }
      // The turn is another question's by now.
      if (!identical(_turn.lastRequest, request)) return;
      // Kept with its error, also when the conversation showed it meanwhile.
      if (!_closed) _turn = _turn.sendFailed(reportingFailure(error), pending: pending);
    }
  }

  void _checkNotStopped(int stops, AIRequestContext request) {
    _checkNotClosed();
    if (stops == _stops) return;
    _restoreDraft(request);
    throw const AIConversationCancelledException();
  }

  void _clearError() => _dismiss(_turn.cleared());

  void _dismiss(AgentSessionTurnState next) {
    final dismissed = _turn;
    _turn = next;
    if ((dismissed.sendError, dismissed.lastRequest) case (
      UnreadablePhotosException(),
      final request?,
    )) {
      _restoreDraft(request, without: dismissed.unreadablePhotos);
    }
  }

  Future<void> _retryOnce() async {
    final unsent = _turn.unsent;
    final stopped = _connection is SessionConnectionReady && _current?.failure.value != null;
    if (_connection is SessionConnectionFailed || stopped) {
      // Sending the question that waited opens the session by itself.
      if (stopped || unsent == null) {
        try {
          await _connect();
        } on Object {
          return; // Shown through [connection].
        }
        // Dismissed or followed by another question while the session opened again.
        if (!identical(_turn.unsent, unsent)) return;
      }
      if (unsent != null) await _send(unsent);
      return;
    }
    final (:next, :question, :loadOlder) = _turn.retried();
    if (question != null) return _send(question);
    _dismiss(next);
    if (loadOlder) await loadOlderMessages();
  }

  Future<void> _interrupt() async {
    _stops += 1;
    _turn = _turn.stopped();

    final session = _readySession;
    if (session == null || !session.isWatched) return;
    try {
      session.interrupt();
    } on SocketClosedException {
      // The router wasn't told, so a reply it keeps writing keeps its stop button.
      return;
      // ignore: avoid_catching_errors, interrupt reports a session that isn't running this way.
    } on StateError {
      // Session not started or already closed.
      return;
    }
    // Only once the router was told: a reply it keeps writing keeps its stop button.
    _turn = _turn.routerStopped(_state.messages.value);
  }

  Future<void> _loadOlderMessages() async {
    if (!_state.hasOlderMessages.value || _state.isLoadingOlderMessages.value) return;
    final sync = _channelSync;
    if (sync == null) return;
    _state.batch(() => _state.update(isLoadingOlderMessages: true));
    try {
      await sync.loadOlderMessages();
      if (!_disposed) _turn = _turn.loadOlderSucceeded();
    } on Object catch (error) {
      if (!_disposed) _turn = _turn.loadOlderFailed(reportingFailure(error));
    } finally {
      if (!_disposed) {
        _state.batch(() => _state.update(isLoadingOlderMessages: false));
      }
    }
  }

  Future<void> _decideTool(
    String toolCallId, {
    required bool allowed,
    required String summary,
  }) async {
    final decision = allowed ? AIToolApprovalDecision.allowed : AIToolApprovalDecision.declined;

    _setToolApprovalState(toolCallId, AIToolApprovalSending(decision));
    try {
      await open();
      if (_closed || _disposed) return;
      _channelSync!.decideTool(toolCallId, allowed: allowed, summary: summary);
      _setToolApprovalState(toolCallId, AIToolApprovalSent(decision));
    } on Object catch (error) {
      if (_disposed) return;
      _setToolApprovalState(toolCallId, AIToolApprovalFailed(decision, error));
    }
  }

  void _setToolApprovalState(String toolCallId, AIToolApprovalState state) =>
      _state.batch(() => _state.setApprovalState(toolCallId, state));

  Future<void> _declineToolAuthorization(String toolCallId) async {
    _setToolAuthorizationState(toolCallId, const AIToolAuthorizationDeclining());
    try {
      final session = await open();
      if (_closed || _disposed) return;
      session.declineLogin(toolCallId);
      _setToolAuthorizationState(toolCallId, const AIToolAuthorizationDeclined());
    } on Object catch (error) {
      if (_disposed) return;
      _setToolAuthorizationState(toolCallId, AIToolAuthorizationFailed(error));
    }
  }

  Future<void> _retryOpen() async {
    try {
      await _connect();
    } on Object {
      // Published to [error].
    }
  }

  Future<void> _connectTool(String toolCallId, String url) async {
    final onSignIn = _onSignIn;
    if (onSignIn == null) return;
    _setToolAuthorizationState(toolCallId, const AIToolAuthorizationConnecting());
    try {
      final connected = await onSignIn(url);
      if (_disposed) return;
      _setToolAuthorizationState(
        toolCallId,
        connected ? const AIToolAuthorizationConnected() : const AIToolAuthorizationIdle(),
      );
    } on Object catch (error) {
      if (_disposed) return;
      _setToolAuthorizationState(toolCallId, AIToolAuthorizationFailed(error));
    }
  }

  void _restoreDraft(AIRequestContext request, {List<ComposerAttachment> without = const []}) {
    if (_disposed || _composer.hasContent) return;
    if (request.isRegenerate) return;
    _composer.textEditingController.text = request.text;
    _composer.addAttachments([
      for (final attachment in request.attachments)
        if (!without.any((failed) => identical(failed, attachment))) attachment,
    ]);
    if (request.chatOption case final option?) {
      _composer.selectChatOption(option);
    }
  }

  void _checkNotClosed() {
    if (_closed) throw const AIConversationCancelledException();
  }

  bool get _canRetry =>
      _turn.unsent != null || (_turn.sendError == null && _turn.agentFailure == null);

  Future<void> _authorizeTool(String toolCallId, Uri? url, {required bool retry}) async {
    if (_closed || _disposed) return;
    if (_onSignIn == null) return;
    final page = _shownAuthorizationCall(toolCallId, retry: retry)?.authorization?.launchUrl;
    if (page == null || page != url) {
      _setToolAuthorizationState(
        toolCallId,
        AIToolAuthorizationFailed(_authorizationNotShown(toolCallId)),
      );
      return;
    }

    await _engine.connectTool(toolCallId, '$page');
  }

  void _setToolAuthorizationState(String toolCallId, AIToolAuthorizationState state) =>
      _state.batch(() => _state.setAuthorizationState(toolCallId, state));

  /// Tool call [id] as the newest message that may ask this user shows it: waiting for them to
  /// sign in, or, with [retry], offering to sign in again. `null` when none does.
  AIToolCallPart? _shownAuthorizationCall(String id, {required bool retry}) {
    final userId = currentUserId;
    for (final message in _state.messages.value.reversed) {
      if (!message.canAsk) continue;
      for (final part in message.parts) {
        final call = part.toolCall;
        if (call == null || call.id != id) continue;
        if (call.isAwaitingAuthorization(userId: userId) ||
            (retry && call.canRetryAuthorization(userId: userId))) {
          return call;
        }
      }
    }
    return null;
  }

  static ConfigurationException _authorizationNotShown(String id) => ConfigurationException(
    "no reply of the agent's shows tool call $id waiting for you to sign in",
  );

  Future<void> _doClose({List<_LifecycleHook> extraHooks = const []}) {
    _closed = true;
    List<Future<void> Function()> beforeClose() => [
      for (final hook in [...extraHooks, ..._lifecycleHooks]) ?hook.onBeforeClose,
    ];
    if (beforeClose().isEmpty) return _engine.close(null);
    return _engine.close(() async {
      for (final run in beforeClose()) {
        await run().then<void>((_) {}, onError: (Object _) {});
      }
    });
  }

  Future<void> _closeSession(Future<void> Function()? beforeRelease) async {
    _turnValue = _turn.closed();
    _state.batch(() {
      _state.update(session: null);
      _applyDerivedState();
      return true;
    });

    if (beforeRelease != null) await beforeRelease();

    if (_opening case final opening?) {
      await opening.then<void>((_) {}, onError: (Object _) {});
    }
    _cancelSessionSubscriptions();
    _channelSync?.disconnect();
    _channelSync = null;
    final session = _current;
    _current = null;

    if (!_disposed) {
      _state.batch(() {
        final changed = _state.update(isOpening: false, isConnected: false, isReconnecting: false);
        return _state.update(
              pendingMessage: null,
              status: const ThinkingStatusIdle(),
              pendingApprovals: const [],
              activeToolCalls: const [],
            ) ||
            changed;
      });
    }

    if (session != null) await _release(session);
  }

  Future<void> _release(AgentSession session) async {
    if (_closeOnDispose) {
      await session.close().then<void>((_) {}, onError: (Object _) {});
    } else {
      await session.detach().then<void>((_) {}, onError: (Object _) {});
    }
  }

  void _syncDerivedState() {
    if (_disposed) return;
    _state.batch(_applyDerivedState);
  }

  bool _applyDerivedState() {
    final mergedError = _computeError();
    final nextStatus = _turn.status(_state.messages.value);
    final session = _readySession;
    final connected = !_closed && (session?.isConnected.value ?? false);
    final ended = session != null && (session.hasStopped || session.state is Ended);
    final reconnecting =
        !_closed &&
        session != null &&
        session.isWatched &&
        !connected &&
        _sessionFailure == null &&
        !ended;
    // What listens to one value may open again or close, so the connection is read again for each
    // step.
    var changed = _state.update(
      status: nextStatus,
      // ignore: deprecated_member_use_from_same_package, kept for the deprecated activity.
      activity: _currentActivity,
    );
    changed |= _state.update(
      isReconnecting: reconnecting,
      isOffline: isOfflineError(mergedError),
      isOpening: _computeOpening(),
      isConnected: connected,
      error: mergedError,
    );
    return _state.update(connection: _connection) || changed;
  }

  @Deprecated('Only for the deprecated AgentSessionController.activity.')
  AIAgentActivity? get _currentActivity => switch (_turn.agentState) {
    Responding() => const AIAgentActivity(state: AIAgentActivityState.thinking),
    Working(:final skills) => AIAgentActivity(
      state: AIAgentActivityState.checkingExternalSources,
      skills: skills,
    ),
    _ when _turn.agentFailure != null => const AIAgentActivity(state: AIAgentActivityState.error),
    _ => null,
  };

  bool _computeOpening() => _connection is SessionConnectionConnecting && !_closed;

  AgentsException? _computeError() =>
      _turn.sendError ??
      _turn.agentFailure ??
      _turn.loadOlderError ??
      _openFailure ??
      _sessionFailure;

  AgentsException? get _openFailure => switch (_connection) {
    SessionConnectionFailed(:final cause) => cause,
    _ => null,
  };

  void _onStateChanged() {
    if (!_disposed) notifyListeners();
  }

  void _onStatusChanged() => _composer.setGenerating(_state.status.value.isBusy);
}

// Puts the controller's own work on a session behind the engine's interface, until it has an
// engine of its own.
final class _ControllerEngine implements AgentSessionEngine {
  _ControllerEngine(this._controller);

  final AgentSessionController _controller;

  @override
  Future<AgentSession> open() => _controller._openSession();

  @override
  Future<void> send(AIRequestContext question) => _controller._send(question);

  @override
  Future<void> interrupt() => _controller._interrupt();

  @override
  Future<void> retry() => _controller._retryOnce();

  @override
  void clearError() => _controller._clearError();

  @override
  Future<void> loadOlderMessages() => _controller._loadOlderMessages();

  @override
  Future<void> decideTool(String toolCallId, {required bool allowed, String summary = ''}) =>
      _controller._decideTool(toolCallId, allowed: allowed, summary: summary);

  @override
  Future<void> connectTool(String toolCallId, String url) =>
      _controller._connectTool(toolCallId, url);

  @override
  Future<void> declineToolAuthorization(String toolCallId) =>
      _controller._declineToolAuthorization(toolCallId);

  @override
  Future<void> close(Future<void> Function()? beforeRelease) =>
      _controller._closeSession(beforeRelease);

  @override
  Future<void> retryOpen() => _controller._retryOpen();

  @override
  bool get canRetry => _controller._canRetry;

  @override
  bool get canClearError =>
      _controller._turn.sendError != null ||
      _controller._turn.agentFailure != null ||
      _controller._turn.loadOlderError != null;
}

/// Internal lifecycle and preview hooks for sibling packages such as `stream_agents_voice`.
@internal
extension AgentSessionControllerInternal on AgentSessionController {
  /// Whether this session controller was created via [AgentSessionController.preview].
  bool get isPreview => _engine is PreviewAgentSessionEngine;

  /// Whether [AgentSessionController.dispose] has already been called.
  bool get isDisposed => _disposed;

  /// Opens the session and verifies it has not been closed.
  Future<AgentSession> openAndMarkUsed() async {
    final session = await open();
    _checkNotClosed();
    return session;
  }

  /// Registers optional [onBeforeClose] and [onDispose] hooks on this session controller.
  VoidCallback attachLifecycleHooks({
    Future<void> Function()? onBeforeClose,
    VoidCallback? onDispose,
  }) {
    final hook = (onBeforeClose: onBeforeClose, onDispose: onDispose);
    _lifecycleHooks.add(hook);
    return () => _lifecycleHooks.remove(hook);
  }
}
