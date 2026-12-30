// Sibling Flutter package bridging internal hooks in stream_agents_core.
// ignore_for_file: invalid_use_of_internal_member
// ignore_for_file: deprecated_member_use_from_same_package, the values of the deprecated getters.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:stream_agents_core/internal.dart';
import 'package:stream_agents_core/stream_agents_core.dart';

import 'package:stream_agents_ui/src/chat/chat.dart';
import 'agent_session_engine.dart';
import 'agent_session_state.dart';
import 'agent_session_turn_state.dart';
import 'session_connection_state.dart';
import 'thinking_status.dart';

/// An [AgentSessionEngine] that follows a session through its chat and its socket.
@internal
final class LiveAgentSessionEngine implements AgentSessionEngine {
  /// Creates a [LiveAgentSessionEngine] that opens the session `createSession` makes.
  ///
  /// The [AgentSessionState.session] is `session` from the start, if given.
  LiveAgentSessionEngine(
    this._state, {
    required this._createSession,
    required this._closeOnDispose,
    required this.onReturned,
    this._onSignIn,
    this._requestBuilder,
    AgentSession? session,
  }) : _current = session {
    _state.update(session: session);
    _device.listen(_onDevice, onCall: () => false);
  }

  /// Called with a question that goes back to the composer, `without` its unreadable photos.
  final void Function(AIRequestContext question, {List<ComposerAttachment> without}) onReturned;

  final AgentSessionState _state;
  final Future<AgentSession> Function() _createSession;
  final bool _closeOnDispose;
  final Future<bool> Function(String url)? _onSignIn;
  final AgentRequestOptions Function(AIRequestContext request)? _requestBuilder;

  // The latest session, open or not. Unlike the published one, it stays until [close] releases it.
  AgentSession? _current;
  // Published last, as its listeners read the other values.
  SessionConnectionState _connection = const SessionConnectionIdle();
  Future<AgentSession>? _opening;
  AIChannelSync? _channel;
  final _following = <StreamSubscription<Object?>>[];
  AgentsException? _sessionFailure;
  final _startedAt = <String, DateTime>{};
  final DeviceSignals _device = deviceSignals();
  var _isNetworkGone = false;

  // Counts the stops, so a question being sent can tell that it was stopped.
  var _stops = 0;
  var _nextId = 0;
  var _closed = false;

  AgentSessionTurnState _turnValue = const AgentSessionTurnState();

  AgentSessionTurnState get _turn => _turnValue;

  // Publishes the change. To publish it together with others, set [_turnValue] instead.
  set _turn(AgentSessionTurnState next) {
    if (identical(next, _turnValue)) return;
    _turnValue = next;
    _state.batch(() => _state.update(pendingMessage: next.pending));
    _show();
  }

  // The session once open, also while its chat is lost.
  AgentSession? get _openedSession => _following.isEmpty ? null : _current;

  @override
  Future<AgentSession> open() {
    if (_closed) return Future<AgentSession>.error(const AIConversationCancelledException());
    if (_usableSession case final session?) {
      _openLostChat();
      return Future<AgentSession>.syncValue(session);
    }
    if ((_connection, _current) case (SessionConnectionReady(), final session?)) {
      return Future<AgentSession>.syncValue(session);
    }
    return _connect();
  }

  // The open session, unless it has stopped.
  AgentSession? get _usableSession => switch (_openedSession) {
    final session? when !_isOver(session) => session,
    _ => null,
  };

  void _openLostChat() {
    if (_closed || _usableSession == null || _connection is SessionConnectionReady) return;
    _connect().ignore();
  }

  // Leaves replacing a session that stopped to [retry], as another may be a new conversation.
  Future<AgentSession> _sessionToAsk() => switch ((_connection, _openedSession)) {
    (SessionConnectionFailed(:final cause), final session?) when _isOver(session) =>
      throw (session.failure.value ?? cause)!,
    _ => open(),
  };

  // Never makes a session, as another one didn't ask for the answer.
  Future<AgentSession> _sessionToAnswer() {
    final session = _current;
    if (_opening == null && (session == null || _isOver(session))) {
      throw session?.failure.value ??
          const ConfigurationException('there is no open session to answer');
    }
    return open();
  }

  static bool _isOver(AgentSession session) => session.failure.value != null || session.hasStopped;

  Future<AgentSession> _connect() {
    if (_opening case final opening?) return opening;
    // Set before Connecting shows, as a listener may call open or close.
    final opening = Completer<AgentSession>();
    _opening = opening.future;
    opening.complete(_openSession().whenComplete(() => _opening = null));
    return opening.future;
  }

  Future<AgentSession> _openSession() async {
    _connection = const SessionConnectionConnecting();
    _showOpening();

    try {
      final AgentSession session;
      final previous = _current;
      if (previous != null && !_isOver(previous)) {
        // From an attempt that failed, or open with its chat lost.
        session = previous;
      } else {
        session = await _makeSession();
        if (!identical(previous, session)) _replace(previous, session);
      }
      if (session.hasStopped) {
        throw session.failure.value ??
            const ConfigurationException(
              'the session to open has stopped: it was closed, detached or ended',
            );
      }
      // Followed until the new channel opens, so the tool calls it shows can still be answered.
      final earlier = _channel;
      if (!identical(earlier?.session, session)) {
        earlier?.disconnect();
        _setChannel(null);
      }
      _showOpening();

      if (_closed) throw const AIConversationCancelledException();

      // Started alongside the channel, so the history shows while the socket opens.
      final watching = _openedSession == null && session.isWatched && !session.isConnected.value
          ? (session.start()..ignore())
          : null;

      final channel = await AIChannelSync.open(
        session,
        onMessages: (messages, hasOlderMessages) {
          earlier?.disconnect();
          _onMessages(messages, hasOlderMessages);
        },
        onAgentState: _onAgentState,
        onFailure: _onChannelFailure,
      );

      if (_closed) {
        channel.disconnect();
        throw const AIConversationCancelledException();
      }

      _setChannel(channel);

      if (watching != null) await watching;

      if (_closed) {
        channel.disconnect();
        _channel = null;
        throw const AIConversationCancelledException();
      }

      // Before Ready shows, as following publishes values too.
      _follow(session);
      if (channel.failure case final failure?) throw failure;
      _connection = const SessionConnectionReady();
      _state.batch(() {
        _state.update(activeSessionId: session.id);
        _update();
        return true;
      });
      return session;
    } on Object catch (error) {
      if (_closed) throw const AIConversationCancelledException();
      // The lost chat came back by itself meanwhile.
      if (_openedSession case final session? when !_isOver(session) && _channel?.failure == null) {
        _connection = const SessionConnectionReady();
        _show();
        return session;
      }
      _connection = _failed(reportingFailure(error));
      _show();
      rethrow;
    }
  }

  // Older messages the earlier channel still loads are not this one's.
  void _setChannel(AIChannelSync? channel) {
    _channel = channel;
    _state.update(isLoadingOlderMessages: false);
  }

  static SessionConnectionFailed _failed(AgentsException failure) => SessionConnectionFailed(
    message: failure.message,
    cause: failure,
    isOffline: isOfflineError(failure),
  );

  bool _isOfflineAfter(AgentsException? error) => _isNetworkGone || isOfflineError(error);

  void _onDevice(DeviceSignal signal) {
    switch (signal) {
      // A first reading of no network names none. It isn't believed, as a router on this device can
      // still be reached.
      case NetworkLost(:final network) when network != null:
        _isNetworkGone = true;
      case NetworkAvailable():
        _isNetworkGone = false;
      default:
        return;
    }
    _show();
  }

  Future<AgentSession> _makeSession() async {
    // Reported, as the failure to connect on screen would hide a bug in the app's function.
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

  void _replace(AgentSession? previous, AgentSession session) {
    if (previous != null) {
      _stopFollowing();
      _sessionFailure = null;
      _turnValue = _turn.carriedInto(sameConversation: previous.id == session.id);
    }
    _current = session;
    _state.batch(() {
      if (!_closed) _state.update(session: session);
      return true;
    });
    if (previous == null) return;
    // Ending a session also ends another with the same id.
    unawaited(
      previous.id == session.id
          ? previous.detach().then<void>((_) {}, onError: (Object _) {})
          : _release(previous),
    );
  }

  void _onMessages(List<AIMessage> messages, bool hasOlderMessages) {
    if (_closed) return;
    _turnValue = _turn.received(messages);
    _state.batch(() {
      final changed = _state.update(
        messages: messages,
        hasOlderMessages: hasOlderMessages,
        pendingMessage: _turn.pending,
      );
      final forgotten = _forgetSettledAnswers(messages);
      return _update() || changed || forgotten;
    });
  }

  // A call that no longer waits for an answer may wait for another later.
  bool _forgetSettledAnswers(List<AIMessage> messages) {
    if (_state.toolApprovalStates.value.isEmpty && _state.toolAuthorizationStates.value.isEmpty) {
      return false;
    }
    final shown = <String>{};
    final awaitingApproval = <String>{};
    final awaitingSignIn = <String>{};
    for (final message in messages) {
      for (final part in message.parts) {
        final call = part.toolCall;
        if (call == null) continue;
        shown.add(call.id);
        if (call.status == AIToolCallStatus.awaitingApproval) awaitingApproval.add(call.id);
        if (call.status == AIToolCallStatus.awaitingAuthorization) awaitingSignIn.add(call.id);
      }
    }
    var changed = false;
    for (final id in shown.difference(awaitingApproval)) {
      if (!_state.toolApprovalStates.value.containsKey(id)) continue;
      if (_state.setApprovalState(id, const AIToolApprovalIdle())) changed = true;
    }
    for (final id in shown.difference(awaitingSignIn)) {
      if (!_state.toolAuthorizationStates.value.containsKey(id)) continue;
      if (_state.setAuthorizationState(id, const AIToolAuthorizationIdle())) changed = true;
    }
    return changed;
  }

  void _onAgentState(ConversationState? state) {
    if (_closed) return;
    _turn = _turn.changed(state);
  }

  void _onChannelFailure(AgentsException? failure) {
    // An attempt to open publishes its own result.
    if (_closed || _connection is SessionConnectionConnecting || _openedSession == null) return;
    // A stopped socket already shows its own failure.
    if (failure != null && _current?.failure.value != null) return;
    _connection = failure == null ? const SessionConnectionReady() : _failed(failure);
    _show();
  }

  void _follow(AgentSession session) {
    _stopFollowing();
    _following
      ..add(session.isConnected.stream.listen((_) => _show()))
      ..add(
        session.failure.stream.listen((failure) {
          _sessionFailure = failure;
          // Always notifies, as apps read the failure from the session itself.
          _state.batch(() {
            _update();
            return true;
          });
        }),
      )
      ..add(
        session.conversation.stream.listen((conversation) {
          _showToolCalls(session, conversation, session.approvals.value);
          _show();
        }),
      )
      ..add(session.on(AgentEventKind.error, _onAgentError))
      ..add(session.on(AgentEventKind.responding, (_) => _turn = _turn.responding()))
      ..add(session.on(AgentEventKind.toolApprovalIgnored, _onAnswerIgnored))
      ..add(
        session.approvals.stream.listen((approvals) {
          _showApprovals(approvals);
          _showToolCalls(session, session.conversation.value, approvals);
        }),
      );
    _sessionFailure = session.failure.value;
    _showApprovals(session.approvals.value);
    _showToolCalls(session, session.conversation.value, session.approvals.value);
  }

  void _stopFollowing() {
    for (final subscription in _following) {
      unawaited(subscription.cancel());
    }
    _following.clear();
  }

  void _onAgentError(AgentEvent event) {
    if (!const {'llm', 'sts'}.contains(event['context'])) return;
    final error = event.error;
    _turn = _turn.couldNotAnswer(
      ReportedException(
        code: error?.code ?? '',
        type: error?.type ?? '',
        docUrl: error?.docUrl ?? '',
        context: '${event['context']}',
        message: error?.message ?? '',
      ),
    );
  }

  // The router took no answer for the call, so it shows as not answered.
  void _onAnswerIgnored(AgentEvent event) {
    final id = event['tool_call_id'];
    if (_closed || id is! String) return;
    _state.batch(() {
      final approval =
          _state.toolApprovalStates.value.containsKey(id) &&
          _state.setApprovalState(id, const AIToolApprovalIdle());
      final signIn =
          _state.toolAuthorizationStates.value.containsKey(id) &&
          _state.setAuthorizationState(id, const AIToolAuthorizationIdle());
      return approval || signIn;
    });
  }

  void _showApprovals(List<ToolApprovalRequest> approvals) => _state.batch(
    () => _state.update(pendingApprovals: List<ToolApprovalRequest>.unmodifiable(approvals)),
  );

  void _showToolCalls(
    AgentSession session,
    Conversation conversation,
    List<ToolApprovalRequest> approvals,
  ) {
    final known = _startedAt.length;
    final answer = AIToolCallPart.latestAnswer(conversation, startedAt: _startedAt);
    final startTimesAdded = _startedAt.length != known;

    final waiting = {for (final request in approvals) request.id};
    final calls = List<AIToolCallPart>.unmodifiable([
      for (final call in answer)
        call.copyWith(
          status: waiting.contains(call.id) && call.isRunning
              ? AIToolCallStatus.awaitingApproval
              : null,
          // On a voice call the tool's time starts only once the person said yes.
          timeout: conversation.isOnCall ? null : session.toolTimeout(call.name),
        ),
    ]);

    _state.batch(
      () => _state.update(
        activeToolCalls: calls,
        toolCallStartTimes: startTimesAdded ? Map<String, DateTime>.unmodifiable(_startedAt) : null,
      ),
    );
  }

  @override
  Future<void> send(AIRequestContext question) async {
    if (_closed) return;
    final pending = AIPendingMessage(
      id: 'pending-${++_nextId}',
      text: question.text,
      attachments: [for (final item in question.attachments) item.toMessageAttachment()],
      createdAt: DateTime.now(),
    );
    _turn = _turn.asked(question, pending: pending, messages: _state.messages.value);

    final stops = _stops;
    try {
      final session = _usableSession ?? await _sessionToAsk();
      _checkNotStopped(stops, question);

      final encoded = await Photos.trySources(question.attachments);
      _checkNotStopped(stops, question);

      if (encoded.failed.isNotEmpty) {
        // The turn is another question's by now.
        if (!identical(_turn.lastRequest, question)) return;
        _turn = _turn.photosUnreadable(
          encoded.failed,
          UnreadablePhotosException([
            for (final file in encoded.failed)
              if (file.name.isNotEmpty) file.name else file.path,
          ]),
        );
        return;
      }

      final options = _requestBuilder?.call(question);
      // Another question may have been asked since.
      if (identical(_turn.lastRequest, question)) _turn = _turn.posted();
      await session.responses.create(
        question.text,
        images: encoded.images,
        audio: options?.audio,
        maxOutputTokens: options?.maxOutputTokens,
        reasoningEffort: question.reasoningEffort ?? options?.reasoningEffort,
        uiAction: question.uiAction,
      );
      // Another question asked since would be stopped along with this one.
      if (stops != _stops && identical(_turn.lastRequest, question) && !_state.isDisposed) {
        await interrupt();
      }
    } on AIConversationCancelledException {
      // [interrupt] already cleared it, and another question may be waiting by now.
      if (stops != _stops) return;
      _turn = _turn.stopped();
    } on Object catch (error) {
      if (stops != _stops) {
        if (!_closed) onReturned(question);
        return;
      }
      // The turn is another question's by now.
      if (!identical(_turn.lastRequest, question)) return;
      // Kept with its error, also when the conversation showed it meanwhile.
      if (!_closed) _turn = _turn.sendFailed(reportingFailure(error), pending: pending);
    } finally {
      // Only now: messages loaded before the question is posted would take it off the screen.
      _openLostChat();
    }
  }

  void _checkNotStopped(int stops, AIRequestContext question) {
    if (_closed) throw const AIConversationCancelledException();
    if (stops == _stops) return;
    onReturned(question);
    throw const AIConversationCancelledException();
  }

  @override
  Future<void> interrupt() async {
    _stops += 1;
    _turn = _turn.stopped();

    final session = _openedSession;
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
    _turn = _turn.routerStopped(_state.messages.value);
  }

  @override
  Future<void> retry() async {
    final unsent = _turn.unsent;
    final stopped = _connection is SessionConnectionReady && _current?.failure.value != null;
    if (_connection is SessionConnectionFailed || stopped) {
      final opened = _openedSession;
      // Sending the question that waited opens the session by itself, but replaces none.
      if (unsent == null || (opened != null && _isOver(opened))) {
        try {
          await _connect();
        } on Object {
          return; // Shown through [AgentSessionState.connection].
        }
        // Dismissed, or replaced by another question, while the session opened.
        if (!identical(_turn.unsent, unsent)) return;
      }
      if (unsent != null) await send(unsent);
      return;
    }
    final (:next, :question, :loadOlder) = _turn.retried();
    if (question != null) return send(question);
    _dismiss(next);
    if (loadOlder) await loadOlderMessages();
  }

  @override
  void clearError() => _dismiss(_turn.cleared());

  void _dismiss(AgentSessionTurnState next) {
    final dismissed = _turn;
    _turn = next;
    if ((dismissed.sendError, dismissed.lastRequest) case (
      UnreadablePhotosException(),
      final question?,
    )) {
      onReturned(question, without: dismissed.unreadablePhotos);
    }
  }

  @override
  Future<void> loadOlderMessages() async {
    if (_closed || !_state.hasOlderMessages.value || _state.isLoadingOlderMessages.value) return;
    final channel = _channel;
    if (channel == null) return;
    _state.batch(() => _state.update(isLoadingOlderMessages: true));
    AgentsException? failure;
    try {
      await channel.loadOlderMessages();
    } on Object catch (error) {
      failure = reportingFailure(error);
    }
    // Closed, or another channel replaced this one meanwhile.
    if (!identical(channel, _channel)) return;
    _turn = failure == null ? _turn.loadOlderSucceeded() : _turn.loadOlderFailed(failure);
    _state.update(isLoadingOlderMessages: false);
  }

  @override
  Future<void> decideTool(String toolCallId, {required bool allowed, String summary = ''}) async {
    final decision = allowed ? AIToolApprovalDecision.allowed : AIToolApprovalDecision.declined;
    _setApprovalState(toolCallId, AIToolApprovalSending(decision));
    AIToolApprovalState ended;
    try {
      await _sessionToAnswer();
      if (_closed) return;
      _channel!.decideTool(toolCallId, allowed: allowed, summary: summary);
      ended = AIToolApprovalSent(decision);
    } on Object catch (error) {
      ended = AIToolApprovalFailed(decision, error);
    }
    // The call may have gone on before the answer was sent.
    if (_state.toolApprovalStates.value[toolCallId] is AIToolApprovalSending) {
      _setApprovalState(toolCallId, ended);
    }
  }

  void _setApprovalState(String toolCallId, AIToolApprovalState state) {
    if (_closed) return;
    _state.batch(() => _state.setApprovalState(toolCallId, state));
  }

  @override
  Future<void> connectTool(String toolCallId, String url) async {
    final onSignIn = _onSignIn;
    if (onSignIn == null) return;
    _setAuthorizationState(toolCallId, const AIToolAuthorizationConnecting());
    AIToolAuthorizationState ended;
    try {
      final connected = await onSignIn(url);
      ended = connected ? const AIToolAuthorizationConnected() : const AIToolAuthorizationIdle();
    } on Object catch (error) {
      ended = AIToolAuthorizationFailed(error);
    }
    // The call may have gone on before the page returned.
    if (_state.toolAuthorizationStates.value[toolCallId] is AIToolAuthorizationConnecting) {
      _setAuthorizationState(toolCallId, ended);
    }
  }

  @override
  Future<void> declineToolAuthorization(String toolCallId) async {
    _setAuthorizationState(toolCallId, const AIToolAuthorizationDeclining());
    AIToolAuthorizationState ended;
    try {
      final session = await _sessionToAnswer();
      if (_closed) return;
      session.declineLogin(toolCallId);
      ended = const AIToolAuthorizationDeclined();
    } on Object catch (error) {
      ended = AIToolAuthorizationFailed(error);
    }
    // The call may have gone on before the answer was sent.
    if (_state.toolAuthorizationStates.value[toolCallId] is AIToolAuthorizationDeclining) {
      _setAuthorizationState(toolCallId, ended);
    }
  }

  void _setAuthorizationState(String toolCallId, AIToolAuthorizationState state) {
    if (_closed) return;
    _state.batch(() => _state.setAuthorizationState(toolCallId, state));
  }

  @override
  Future<void> close(Future<void> Function()? beforeRelease) async {
    _closed = true;
    _device.cancel();
    _isNetworkGone = false;
    final opened = _openedSession;
    _stopFollowing();
    _channel?.disconnect();
    _channel = null;
    _turnValue = _turn.closed();
    _state.batch(() {
      _state.update(session: null, pendingMessage: _turn.pending, isLoadingOlderMessages: false);
      _update();
      return true;
    });

    await beforeRelease?.call();

    // An attempt may still make a session, which has to go too. Reopening a chat makes none.
    final reopens = opened != null && !_isOver(opened);
    if (_opening case final opening? when !reopens) {
      await opening.then<void>((_) {}, onError: (Object _) {});
    }
    final session = _current;
    _current = null;
    // Again, as an update that was running when a listener called this may have set them since.
    _state.batch(() {
      final changed = _state.update(
        pendingMessage: null,
        pendingApprovals: const [],
        activeToolCalls: const [],
      );
      return _update() || changed;
    });

    if (session != null) await _release(session);
  }

  Future<void> _release(AgentSession session) async {
    if (_closeOnDispose) {
      await session.close().then<void>((_) {}, onError: (Object _) {});
    } else {
      await session.detach().then<void>((_) {}, onError: (Object _) {});
    }
  }

  void _showOpening() => _state.batch(() {
    final error = _error;
    final changed = _state.update(
      isOffline: _isOfflineAfter(error),
      isOpening: _isOpening,
      error: error,
    );
    return _state.update(connection: _connection) || changed;
  });

  void _show() => _state.batch(_update);

  bool _update() {
    final error = _error;
    // A reply cut off by the close still counts as being written.
    final status = _closed ? const ThinkingStatusIdle() : _turn.status(_state.messages.value);
    final session = _openedSession;
    final connected = !_closed && (session?.isConnected.value ?? false);
    final ended = session != null && (session.hasStopped || session.state is Ended);
    final reconnecting =
        !_closed &&
        session != null &&
        session.isWatched &&
        !connected &&
        _sessionFailure == null &&
        !ended;
    // A listener of one value may open or close, so each step reads the connection again.
    var changed = _state.update(status: status, activity: _activity);
    changed |= _state.update(
      isReconnecting: reconnecting,
      isOffline: _isOfflineAfter(error),
      isOpening: _isOpening,
      isConnected: connected,
      error: error,
    );
    return _state.update(connection: _connection) || changed;
  }

  AgentsException? get _error =>
      _turn.sendError ??
      _turn.agentFailure ??
      _turn.loadOlderError ??
      switch (_connection) {
        SessionConnectionFailed(:final cause) => cause,
        _ => null,
      } ??
      _sessionFailure;

  // The members below back only deprecated members of the controller, and go with them in 1.0.0.

  bool get _isOpening => _connection is SessionConnectionConnecting && !_closed;

  AIAgentActivity? get _activity => switch (_turn.agentState) {
    Responding() => const AIAgentActivity(state: AIAgentActivityState.thinking),
    Working(:final skills) => AIAgentActivity(
      state: AIAgentActivityState.checkingExternalSources,
      skills: skills,
    ),
    _ when _turn.agentFailure != null => const AIAgentActivity(state: AIAgentActivityState.error),
    _ => null,
  };
}
