// Sibling Flutter package bridging internal hooks in stream_agents_core.
// ignore_for_file: invalid_use_of_internal_member
// ignore_for_file: deprecated_member_use_from_same_package, the values of the deprecated getters.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:stream_agents_core/stream_agents_core.dart';

import 'package:stream_agents_ui/src/chat/chat.dart';
import 'agent_session_engine.dart';
import 'agent_session_state.dart';
import 'agent_session_turn_state.dart';
import 'session_connection_state.dart';
import 'thinking_status.dart';

/// An [AgentSessionEngine] that follows a session: its conversation through [AIChannelSync], and
/// what the agent is doing through its socket.
@internal
final class LiveAgentSessionEngine implements AgentSessionEngine {
  /// Creates a [LiveAgentSessionEngine] that opens the session `createSession` makes.
  ///
  /// Starts with `session` in hand when it is given. Letting go of a session closes it if
  /// `closeOnDispose` is `true`, and detaches it otherwise.
  ///
  /// The `requestBuilder` adds options to each question, and `onSignIn` has the person sign in to
  /// a connector. The [onReturned] callback takes back a question that is not sent.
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
  }

  /// Called with a question stopped before it was sent, or dismissed as some of its photos could
  /// not be read, which are in `without`.
  final void Function(AIRequestContext question, {List<ComposerAttachment> without}) onReturned;

  final AgentSessionState _state;
  final Future<AgentSession> Function() _createSession;
  final bool _closeOnDispose;
  final Future<bool> Function(String url)? _onSignIn;
  final AgentRequestOptions Function(AIRequestContext request)? _requestBuilder;

  // The session in hand: [_openedSession] once open, and before that one that is still opening or
  // that could not finish opening. Kept apart from the published one, which is `null` once closed,
  // while this one is let go of.
  AgentSession? _current;
  // Published last, after the values that follow from it. What listens to those may already act on
  // it, as a retry does.
  SessionConnectionState _connection = const SessionConnectionIdle();
  Future<AgentSession>? _opening;
  AIChannelSync? _channel;
  final _following = <StreamSubscription<Object?>>[];
  AgentsException? _sessionFailure;
  final _startedAt = <String, DateTime>{};

  // A question being sent compares it to know that it was stopped.
  var _stops = 0;
  var _nextId = 0;
  var _closed = false;

  AgentSessionTurnState _turnValue = const AgentSessionTurnState();

  AgentSessionTurnState get _turn => _turnValue;

  // Shows each change. What shows along with something else sets [_turnValue] instead.
  set _turn(AgentSessionTurnState next) {
    if (identical(next, _turnValue)) return;
    _turnValue = next;
    _state.batch(
      () => _state.update(hasSent: next.lastRequest != null, pendingMessage: next.pending),
    );
    _show();
  }

  // Open and followed, also while its channel is lost or opened again.
  AgentSession? get _openedSession => _following.isEmpty ? null : _current;

  @override
  Future<AgentSession> open() {
    if (_closed) return Future<AgentSession>.error(const AIConversationCancelledException());
    if ((_connection, _current) case (SessionConnectionReady(), final session?)) {
      return Future<AgentSession>.syncValue(session);
    }
    return _connect();
  }

  @override
  Future<AgentSession> openSocket() {
    final session = _usableSession;
    if (session == null) return open();
    _openLostChat();
    return Future<AgentSession>.syncValue(session);
  }

  // The open session unless it has stopped, whatever its chat does.
  AgentSession? get _usableSession => switch (_openedSession) {
    final session? when !_isOver(session) => session,
    _ => null,
  };

  // How it goes shows in [AgentSessionState.connection].
  void _openLostChat() {
    if (_closed || _usableSession == null || _connection is SessionConnectionReady) return;
    _connect().ignore();
  }

  // The session that asked for what is answered. Making another would leave the conversation.
  Future<AgentSession> _sessionToAnswer() {
    final session = _current;
    if (_opening == null && (session == null || _isOver(session))) {
      throw session?.failure.value ??
          const ConfigurationException('there is no open session to answer');
    }
    return openSocket();
  }

  static bool _isOver(AgentSession session) => session.failure.value != null || session.hasStopped;

  Future<AgentSession> _connect() {
    if (_opening case final opening?) return opening;
    // Set before Connecting shows, as what listens to it may open again or close.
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
        // Made by an attempt that could not finish opening it, or open with its channel lost.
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
      // An earlier channel goes on being followed until this attempt has one, so that a tool call
      // it shows can be answered meanwhile. One of another session has nothing more to tell.
      final earlier = _channel;
      if (!identical(earlier?.session, session)) earlier?.disconnect();
      _showOpening();

      if (_closed) throw const AIConversationCancelledException();

      // Started alongside its channel, so a session returned before its socket opened shows its
      // history meanwhile. One already starting is not started twice.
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

      _channel = channel;

      if (watching != null) await watching;

      if (_closed) {
        channel.disconnect();
        _channel = null;
        throw const AIConversationCancelledException();
      }

      // Followed first, so an update it makes comes before the session shows as open.
      _follow(session);
      if (channel.failure case final failure?) throw failure;
      _connection = const SessionConnectionReady();
      // One update, so what listens reads the open session, its socket and its id together.
      _state.batch(() {
        _state.update(activeSessionId: session.id);
        _update();
        return true;
      });
      return session;
    } on Object catch (error) {
      // The session stays in hand: the next attempt opens it again, or replaces it once it has
      // stopped, and closing lets go of it.
      if (_closed) throw const AIConversationCancelledException();
      // The channel lost before is back by itself meanwhile.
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

  static SessionConnectionFailed _failed(AgentsException failure) => SessionConnectionFailed(
    message: failure.message,
    cause: failure,
    isOffline: isOfflineError(failure),
  );

  Future<AgentSession> _makeSession() async {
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

  // Takes [session] in hand, in place of a [previous] one that has stopped.
  void _replace(AgentSession? previous, AgentSession session) {
    if (previous != null) {
      _stopFollowing();
      _sessionFailure = null;
      // Shows with the conversation of the new session.
      _turnValue = _turn.carriedInto(sameConversation: previous.id == session.id);
    }
    _current = session;
    _state.batch(() {
      if (!_closed) _state.update(session: session);
      return true;
    });
    if (previous == null) return;
    // One the new session carries on is only detached: ending it would end the new session too.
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
      return _update() || changed;
    });
  }

  void _onAgentState(ConversationState? state) {
    if (_closed) return;
    _turn = _turn.changed(state);
  }

  // The channel stopped following the conversation, or follows it again by itself.
  void _onChannelFailure(AgentsException? failure) {
    // An open on its way, or one that failed, says how it went itself.
    if (_closed || _connection is SessionConnectionConnecting || _openedSession == null) return;
    // A session that stopped comes first.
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
          // Told always: the session itself has the failure, not one of the values that stay.
          _state.batch(() {
            _update();
            return true;
          });
        }),
      )
      ..add(
        session.conversation.stream.listen((conversation) {
          _showToolCalls(conversation, session.approvals.value);
          _show();
        }),
      )
      ..add(session.on(AgentEventKind.error, _onAgentError))
      ..add(session.on(AgentEventKind.responding, (_) => _turn = _turn.responding()))
      ..add(
        session.approvals.stream.listen((approvals) {
          _showApprovals(approvals);
          _showToolCalls(session.conversation.value, approvals);
        }),
      );
    _sessionFailure = session.failure.value;
    _showApprovals(session.approvals.value);
    _showToolCalls(session.conversation.value, session.approvals.value);
  }

  void _stopFollowing() {
    for (final subscription in _following) {
      unawaited(subscription.cancel());
    }
    _following.clear();
  }

  // The model failing to write an answer means nothing more of it comes, until the agent answers
  // again.
  void _onAgentError(AgentEvent event) {
    if (!const {'llm', 'sts'}.contains(event['context'])) return;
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

  void _showApprovals(List<ToolApprovalRequest> approvals) => _state.batch(
    () => _state.update(pendingApprovals: List<ToolApprovalRequest>.unmodifiable(approvals)),
  );

  void _showToolCalls(Conversation conversation, List<ToolApprovalRequest> approvals) {
    final known = _startedAt.length;
    final answer = AIToolCallPart.latestAnswer(conversation, startedAt: _startedAt);
    final startTimesAdded = _startedAt.length != known;

    final waiting = {for (final request in approvals) request.id};
    final calls = waiting.isEmpty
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
      final session = _usableSession ?? await open();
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
      _turn = _turn.posted();
      await session.responses.create(
        question.text,
        images: encoded.images,
        audio: options?.audio,
        maxOutputTokens: options?.maxOutputTokens,
        reasoningEffort: options?.reasoningEffort,
        uiAction: question.uiAction,
      );
      // Another question asked since would be stopped along with this one.
      if (stops != _stops && identical(_turn.lastRequest, question) && !_state.isDisposed) {
        await interrupt();
      }
    } on AIConversationCancelledException {
      // [interrupt] already cleared it, and another question may be waiting since.
      if (stops != _stops) return;
      _turn = _turn.stopped();
    } on Object catch (error) {
      // A stopped question isn't a failed send, so [retry] only opens the session again.
      if (stops != _stops) {
        if (!_closed) onReturned(question);
        return;
      }
      // The turn is another question's by now.
      if (!identical(_turn.lastRequest, question)) return;
      // Kept with its error, also when the conversation showed it meanwhile.
      if (!_closed) _turn = _turn.sendFailed(reportingFailure(error), pending: pending);
    } finally {
      // Only now, as a page read before the question is posted would take it off the screen.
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
      // Sending the question that waited opens the session by itself.
      if (stopped || unsent == null) {
        try {
          await _connect();
        } on Object {
          return; // Shown through [AgentSessionState.connection].
        }
        // Dismissed or followed by another question while the session opened again.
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
    try {
      await channel.loadOlderMessages();
      _turn = _turn.loadOlderSucceeded();
    } on Object catch (error) {
      if (!_closed) _turn = _turn.loadOlderFailed(reportingFailure(error));
    } finally {
      _state.batch(() => _state.update(isLoadingOlderMessages: false));
    }
  }

  @override
  Future<void> decideTool(String toolCallId, {required bool allowed, String summary = ''}) async {
    final decision = allowed ? AIToolApprovalDecision.allowed : AIToolApprovalDecision.declined;
    _setApprovalState(toolCallId, AIToolApprovalSending(decision));
    try {
      await _sessionToAnswer();
      if (_closed) return;
      _channel!.decideTool(toolCallId, allowed: allowed, summary: summary);
      _setApprovalState(toolCallId, AIToolApprovalSent(decision));
    } on Object catch (error) {
      _setApprovalState(toolCallId, AIToolApprovalFailed(decision, error));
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
    try {
      final connected = await onSignIn(url);
      _setAuthorizationState(
        toolCallId,
        connected ? const AIToolAuthorizationConnected() : const AIToolAuthorizationIdle(),
      );
    } on Object catch (error) {
      _setAuthorizationState(toolCallId, AIToolAuthorizationFailed(error));
    }
  }

  @override
  Future<void> declineToolAuthorization(String toolCallId) async {
    _setAuthorizationState(toolCallId, const AIToolAuthorizationDeclining());
    try {
      final session = await _sessionToAnswer();
      if (_closed) return;
      session.declineLogin(toolCallId);
      _setAuthorizationState(toolCallId, const AIToolAuthorizationDeclined());
    } on Object catch (error) {
      _setAuthorizationState(toolCallId, AIToolAuthorizationFailed(error));
    }
  }

  void _setAuthorizationState(String toolCallId, AIToolAuthorizationState state) {
    if (_closed) return;
    _state.batch(() => _state.setAuthorizationState(toolCallId, state));
  }

  @override
  Future<void> close(Future<void> Function()? beforeRelease) async {
    _closed = true;
    final opened = _openedSession;
    _stopFollowing();
    _channel?.disconnect();
    _channel = null;
    _turnValue = _turn.closed();
    _state.batch(() {
      _state.update(session: null, pendingMessage: _turn.pending);
      _update();
      return true;
    });

    await beforeRelease?.call();

    // An attempt to open may still make a session, unless it only opens the chat of this one again.
    final reopens = opened != null && !_isOver(opened);
    if (_opening case final opening? when !reopens) {
      await opening.then<void>((_) {}, onError: (Object _) {});
    }
    final session = _current;
    _current = null;
    // Once more, as an update whose listener closed this has set its other values since.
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
      isOffline: isOfflineError(error),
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
    // What listens to one value may open again or close, so the connection is read again for each
    // step.
    var changed = _state.update(status: status, activity: _activity);
    changed |= _state.update(
      isReconnecting: reconnecting,
      isOffline: isOfflineError(error),
      isOpening: _isOpening,
      isConnected: connected,
      error: error,
    );
    return _state.update(connection: _connection) || changed;
  }

  // What failed, which also says whether it did for want of a network.
  AgentsException? get _error =>
      _turn.sendError ??
      _turn.agentFailure ??
      _turn.loadOlderError ??
      switch (_connection) {
        SessionConnectionFailed(:final cause) => cause,
        _ => null,
      } ??
      _sessionFailure;

  // The members below, and what is given to [AgentSessionState.update] for them, back only
  // deprecated members of the controller and go with them in 1.0.0.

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

  @override
  Future<void> retryOpen() async {
    try {
      await open();
    } on Object {
      // Shown through [AgentSessionState.connection].
    }
  }
}
