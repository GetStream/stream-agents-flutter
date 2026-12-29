// Sibling Flutter package bridging internal hooks in stream_agents_core.
// ignore_for_file: invalid_use_of_internal_member

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:stream_agents_core/stream_agents_core.dart';

import 'package:stream_agents_ui/src/chat/chat.dart';

import 'message_composer_controller.dart';
import 'session_connection_state.dart';
import 'thinking_status.dart';
import 'thinking_status_notifier.dart';

typedef _LifecycleHook = ({Future<void> Function()? onBeforeClose, VoidCallback? onDispose});

/// Unified Flutter state holder for a Stream Agents conversation.
///
/// Directly owns the message list, optimistic pending message, turn status, agent activity,
/// pagination, tool-call tracking, tool approvals, connector authorizations, and [composer] —
/// with zero transport-wrapper indirection.
///
/// Supports three connection modes plus zero-network [AgentSessionController.preview]:
///
/// * **Eager** (`lazy: false`, `sessionId: null`): opens immediately on construction (unless
///   `autoOpen: false`).
/// * **Lazy** (`lazy: true`, `sessionId: null`): waits until the user starts drafting in
///   [composer], sends a message, triggers a UI action, or starts voice (`session.voice` from
///   `stream_agents_voice`); deletes an unused session on [close]/[dispose].
/// * **Progressive attach** (`sessionId != null`): attaches with `start: false`, opens the Stream
///   Chat channel immediately so history renders right away, and connects the session socket in
///   parallel.
final class AgentSessionController extends ChangeNotifier {
  /// Creates a session controller backed by [agents].
  ///
  /// When [closeOnDispose] is `true` (the default), [close] and [dispose] end the underlying
  /// session on the router. Pass `closeOnDispose: false` for a persistent conversation the user
  /// can come back to so [close] and [dispose] call [AgentSession.detach] instead (leaving the
  /// session running on the router while still closing and deleting an unused pre-warmed lazy
  /// session).
  AgentSessionController({
    required StreamAgents this._agents,
    String? agent,
    this._sessionId,
    List<AgentTool> tools = const [],
    SessionOptions options = const SessionOptions(),
    bool lazy = false,
    bool? autoOpen,
    this._closeOnDispose = true,
    MessageComposerController? composer,
    this._onSignIn,
    this._requestBuilder,
    this._onRate,
    this._onSessionStarted,
  }) : _createSession = (() => _sessionOf(_agents, agent, _sessionId, options.withTools(tools))),
       _opensWhileWriting = lazy && _sessionId == null,
       _announcesOnOpen = !lazy && _sessionId == null,
       _ownsComposer = composer == null,
       _isPreview = false,
       _previewOnSend = null,
       _composer = composer ?? MessageComposerController() {
    _start(autoOpen ?? (!lazy || _sessionId != null), activeSessionId: _sessionId);
  }

  /// Opens the session [createSession] makes and follows its conversation.
  ///
  /// [createSession] is called again when opening is retried after it threw or returned a session
  /// that has stopped, such as one closed, detached or ended, which fails the open. If
  /// [startsImmediately] is `false`, the session opens once the person writes in [composer], asks
  /// something or starts voice, or when [open] is called. [close] and [dispose] end the session
  /// unless [closeOnDispose] is `false`, which detaches it; it is never deleted.
  AgentSessionController.create({
    required this._createSession,
    this._closeOnDispose = true,
    bool startsImmediately = true,
    MessageComposerController? composer,
    this._onSignIn,
    this._requestBuilder,
    this._onRate,
  }) : _agents = null,
       _sessionId = null,
       _opensWhileWriting = !startsImmediately,
       _announcesOnOpen = startsImmediately,
       _onSessionStarted = null,
       _ownsComposer = composer == null,
       _isPreview = false,
       _previewOnSend = null,
       _composer = composer ?? MessageComposerController() {
    _start(startsImmediately);
  }

  /// Follows [session], which is already open. Opening fails if it has stopped.
  ///
  /// [close] and [dispose] detach it unless [closeOnDispose] is `true`.
  AgentSessionController.fromSession(
    AgentSession session, {
    bool closeOnDispose = false,
    MessageComposerController? composer,
    Future<bool> Function(String url)? onSignIn,
    AgentRequestOptions Function(AIRequestContext request)? requestBuilder,
    Future<void> Function(AIMessage reply, AIMessageRating? rating)? onRate,
  }) : this.create(
         createSession: () async => session,
         closeOnDispose: closeOnDispose,
         composer: composer,
         onSignIn: onSignIn,
         requestBuilder: requestBuilder,
         onRate: onRate,
       );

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
    bool isConnected = true,
    bool isReconnecting = false,
    bool isOffline = false,
    AgentsException? error,
    @Deprecated('Use status instead: ThinkingStatusThinking carries the label and skills.')
    AIAgentActivity? activity,
    ThinkingStatus status = const ThinkingStatusIdle(),
    List<AIToolCallPart> activeToolCalls = const [],
    List<ToolApprovalRequest> pendingApprovals = const [],
    MessageComposerController? composer,
    this._onSignIn,
    this._onRate,
  }) : _agents = null,
       _sessionId = null,
       _createSession = _noSession,
       _opensWhileWriting = false,
       _announcesOnOpen = false,
       _closeOnDispose = false,
       _requestBuilder = null,
       _onSessionStarted = null,
       _ownsComposer = composer == null,
       _isPreview = true,
       _previewOnSend = onSend,
       _composer = composer ?? MessageComposerController() {
    final state =
        connection ??
        (isOpening
            ? const SessionConnectionConnecting()
            : error != null
            ? SessionConnectionFailed(
                message: error.message,
                cause: error,
                isOffline: isOfflineError(error),
              )
            : const SessionConnectionReady());
    _state = state;
    _previewConnected = isConnected;
    _previewReconnecting = isReconnecting;
    _previewOffline = isOffline || (connection is SessionConnectionFailed && connection.isOffline);
    _previewError = error ?? (state is SessionConnectionFailed ? state.cause : null);
    _previewMessages.addAll(messages);

    _activeSessionId = ValueNotifier<String?>(null);
    _isOpening = ValueNotifier<bool>(state is SessionConnectionConnecting);
    _connection = ValueNotifier<SessionConnectionState>(state);
    _messages.value = List<AIMessage>.unmodifiable(_previewMessages);
    _status.value = status == const ThinkingStatusThinking()
        ? _thinkingFrom(activity) ?? status
        : status;
    _activity.value = activity;
    _isConnected.value = isConnected;
    _isReconnecting.value = isReconnecting;
    _error.value = _previewError;
    _isOffline.value = _previewOffline || isOfflineError(_previewError);
    _pendingApprovals.value = List<ToolApprovalRequest>.unmodifiable(pendingApprovals);
    _activeToolCalls.value = List<AIToolCallPart>.unmodifiable(activeToolCalls);
    for (final call in activeToolCalls) {
      if (call.startedAt case final startedAt?) {
        _startTimesByCallId[call.id] = startedAt;
      }
    }
    _toolCallStartTimes.value = Map<String, DateTime>.unmodifiable(_startTimesByCallId);
    _composer.setGenerating(status.isBusy);
  }

  final StreamAgents? _agents;
  final String? _sessionId;
  final Future<AgentSession> Function() _createSession;
  final bool _opensWhileWriting;
  final bool _announcesOnOpen;
  final bool _closeOnDispose;
  final Future<bool> Function(String url)? _onSignIn;
  final AgentRequestOptions Function(AIRequestContext request)? _requestBuilder;
  final Future<void> Function(AIMessage reply, AIMessageRating? rating)? _onRate;
  final ValueChanged<String>? _onSessionStarted;
  final bool _ownsComposer;
  final bool _isPreview;
  final Future<String> Function(String text)? _previewOnSend;
  final MessageComposerController _composer;

  final _lifecycleHooks = <_LifecycleHook>[];

  late final ValueNotifier<String?> _activeSessionId;
  late final ValueNotifier<bool> _isOpening;
  late final ValueNotifier<SessionConnectionState> _connection;
  final _messages = ValueNotifier<List<AIMessage>>(const []);
  final _pendingMessage = ValueNotifier<AIPendingMessage?>(null);
  final _status = ThinkingStatusNotifier();
  final _activity = ValueNotifier<AIAgentActivity?>(null);
  final _hasOlderMessages = ValueNotifier<bool>(false);
  final _isLoadingOlderMessages = ValueNotifier<bool>(false);
  final _ratings = ValueNotifier<Map<String, AIMessageRating>>(const {});
  final _toolApprovalStates = ValueNotifier<Map<String, AIToolApprovalState>>(const {});
  final _toolAuthorizationStates = ValueNotifier<Map<String, AIToolAuthorizationState>>(const {});
  final _isConnected = ValueNotifier<bool>(false);
  final _isReconnecting = ValueNotifier<bool>(false);
  final _isOffline = ValueNotifier<bool>(false);
  final _error = ValueNotifier<AgentsException?>(null);
  final _pendingApprovals = ValueNotifier<List<ToolApprovalRequest>>(const []);
  final _activeToolCalls = ValueNotifier<List<AIToolCallPart>>(const []);
  final _toolCallStartTimes = ValueNotifier<Map<String, DateTime>>(const {});

  final _sessionSubscriptions = <StreamSubscription<Object?>>[];
  final _startTimesByCallId = <String, DateTime>{};
  final _previewMessages = <AIMessage>[];

  var _previewConnected = false;
  var _previewReconnecting = false;
  var _previewOffline = false;
  AgentsException? _previewError;
  var _nextLocalId = 0;

  late SessionConnectionState _state;
  // The session in hand: [_readySession] once open, and before that one that is still opening
  // or, from `createSession`, that could not finish opening.
  AgentSession? _current;
  AIChannelSync? _channelSync;
  // Why the conversation's channel stopped following it, which shows as the session failing.
  AgentsException? _channelFailure;
  Future<AgentSession>? _opening;
  Future<void>? _reopening;
  var _reopeningChannel = false;
  Future<void>? _closing;
  AIRequestContext? _lastRequest;
  var _messageCountAtSubmit = 0;
  // The messages there when the question was sent: a newest message not among them answers it.
  var _idsAtSubmit = const <String>{};

  AgentsException? _sendError;
  List<ComposerAttachment> _unreadablePhotos = const [];
  AgentsException? _sessionFailure;
  AgentsException? _agentFailure;
  AgentsException? _loadOlderError;

  var _used = false;
  var _announcedSession = false;
  var _restoringDraft = false;
  var _awaitingReply = false;
  var _stops = 0;
  var _closed = false;
  var _askingAgainToSignIn = false;
  var _disposed = false;

  /// The composer controller associated with this session.
  MessageComposerController get composer => _composer;

  /// The underlying [AgentSession], once opened, or `null`.
  AgentSession? get session => _readySession;

  AgentSession? get _readySession => _state is SessionConnectionReady ? _current : null;

  /// Current user id, if any.
  String? get currentUserId => (_agents?.backend ?? _current?.backend)?.user?.id;

  /// Whether a connector sign-in handler was supplied to this controller.
  bool get hasSignInHandler => _onSignIn != null;

  /// Current conversation messages, oldest first.
  ValueListenable<List<AIMessage>> get messages => _messages;

  /// Optimistic user message currently being submitted, or `null`.
  ValueListenable<AIPendingMessage?> get pendingMessage => _pendingMessage;

  /// What the agent is doing about the latest question.
  ///
  /// Idle, thinking, streaming its reply, or the error a question, the agent's answer or older
  /// messages ran into.
  ValueListenable<ThinkingStatus> get status => _status;

  /// Live activity reported by the agent while answering a turn, or `null`.
  @Deprecated('Use status instead: ThinkingStatusThinking carries the label and skills.')
  ValueListenable<AIAgentActivity?> get activity => _activity;

  /// Whether older messages are available to load via [loadOlderMessages].
  ValueListenable<bool> get hasOlderMessages => _hasOlderMessages;

  /// Whether [loadOlderMessages] is currently fetching a page.
  ValueListenable<bool> get isLoadingOlderMessages => _isLoadingOlderMessages;

  /// Ratings given to replies in this session, keyed by [AIMessage.id].
  ValueListenable<Map<String, AIMessageRating>> get ratings => _ratings;

  /// Submission state of inline tool approval cards, keyed by tool call id.
  ValueListenable<Map<String, AIToolApprovalState>> get toolApprovalStates => _toolApprovalStates;

  /// Submission state of inline tool authorization cards, keyed by tool call id.
  ValueListenable<Map<String, AIToolAuthorizationState>> get toolAuthorizationStates =>
      _toolAuthorizationStates;

  /// Active session id: non-null immediately for an attached session, upon open for an eager new
  /// session, or once a lazy session has been used.
  ValueListenable<String?> get activeSessionId => _activeSessionId;

  /// How far opening the session has got.
  ///
  /// Idle until a session that opens on demand is needed, then connecting, and ready once its
  /// conversation shows and its socket is open, or failed. A socket that drops or stops after that
  /// leaves it ready; [isReconnecting] and [error] report that.
  ValueListenable<SessionConnectionState> get connection => _connection;

  /// Whether the controller is initially opening the session or loading channel history.
  ///
  /// An existing session's socket can still be opening once this is false, after its history
  /// loaded: [isConnected] turns true once it is open.
  @Deprecated('Use connection instead.')
  ValueListenable<bool> get isOpening => _isOpening;

  /// Whether this is a new lazy conversation, which can be written in before it opens.
  ///
  /// Stays true after the session opens.
  @internal
  bool get opensWhileWriting => _opensWhileWriting;

  /// Whether a question was sent, even one stopped or taken back since.
  @internal
  bool get hasSent => _lastRequest != null;

  /// Whether the underlying session socket is currently connected.
  ValueListenable<bool> get isConnected => _isConnected;

  /// Whether the session socket dropped and is reconnecting.
  ValueListenable<bool> get isReconnecting => _isReconnecting;

  /// Whether the active error indicates an offline or unreachable network.
  ValueListenable<bool> get isOffline => _isOffline;

  /// Unified error covering open, send (photos that could not be read and generated UI actions
  /// included), loading older messages, the agent failing to answer, session failures, and the
  /// conversation's channel no longer following it.
  /// [canRetry] says whether [retry] can help with it.
  ValueListenable<AgentsException?> get error => _error;

  /// Pending client tool approval requests waiting on the session.
  ValueListenable<List<ToolApprovalRequest>> get pendingApprovals => _pendingApprovals;

  /// The tool calls of the answer the agent is working on, every one since the person last spoke,
  /// before they show on its reply ([AIToolCallPart.latestAnswer]): all of them until it starts to
  /// write, then only those not finished. Empty once the agent is done. A call the session holds
  /// for the person's approval ([pendingApprovals]) shows as awaiting approval.
  ValueListenable<List<AIToolCallPart>> get activeToolCalls => _activeToolCalls;

  /// When the calls seen in the agent's answers began, keyed by id: when each was first seen, less
  /// how long it had run by then, on this device's clock.
  ValueListenable<Map<String, DateTime>> get toolCallStartTimes => _toolCallStartTimes;

  /// Whether the composer should offer to send now: false while an attached session opens, or
  /// after it failed to open. [createResponse] still sends then, opening the session first.
  bool get canSend =>
      !_closed &&
      (_isPreview
          ? _state is! SessionConnectionConnecting
          : (_sessionId == null || _readySession != null));

  /// Current rating for [messageId], or `null` if unrated.
  AIMessageRating? ratingOf(String messageId) => _ratings.value[messageId];

  /// Current approval submission state for [toolCallId].
  AIToolApprovalState approvalStateOf(String toolCallId) =>
      _toolApprovalStates.value[toolCallId] ?? const AIToolApprovalIdle();

  /// Current authorization submission state for [toolCallId].
  AIToolAuthorizationState authorizationStateOf(String toolCallId) =>
      _toolAuthorizationStates.value[toolCallId] ?? const AIToolAuthorizationIdle();

  /// Opens the session and channel synchronizer idempotently (single-flight).
  Future<AgentSession> open() {
    _checkNotClosed();
    if (_isPreview) {
      return Future<AgentSession>.error(const AIConversationCancelledException());
    }
    if (_readySession case final existing?) return Future<AgentSession>.syncValue(existing);
    if (_opening case final inFlight?) return inFlight;

    late final Future<AgentSession> tracked;
    tracked = _doOpen().whenComplete(() {
      if (identical(_opening, tracked)) {
        _opening = null;
      }
    });
    _opening = tracked;
    return tracked;
  }

  /// Retries opening the session after a failure, or opens again the channel that stopped
  /// following an open conversation, publishing any new failure to [error].
  Future<void> retryOpen() async {
    if (_closed || _disposed) return;
    if (_isPreview) {
      _state = const SessionConnectionReady();
      _previewError = null;
      _sendError = null;
      _agentFailure = null;
      _loadOlderError = null;
      _sessionFailure = null;
      _previewOffline = false;
      _previewConnected = true;
      _previewReconnecting = false;
      _syncDerivedState(forceNotify: true);
      return;
    }
    if (_reopening case final reopening?) return reopening;
    if (_readySession case final session? when _channelFailure != null) {
      // A channel still trying to watch the conversation again is asked to now, keeping what it
      // holds; one that stopped following it for good is opened again.
      if (_channelSync?.watchAgainNow() ?? false) return;
      return _reopening = _reopenChannel(session).whenComplete(() => _reopening = null);
    }
    try {
      await open();
    } on Object {
      // Published to [error].
    }
  }

  Future<void> _reopenChannel(AgentSession session) async {
    _channelFailure = null;
    _channelSync?.disconnect();
    _channelSync = null;
    _reopeningChannel = true;
    _syncDerivedState();
    try {
      final sync = await AIChannelSync.open(
        session,
        onMessages: _onSyncMessages,
        onActivity: _onSyncActivity,
        onFailure: _onSyncFailure,
      );
      if (_closed || _disposed || !identical(_readySession, session)) {
        sync.disconnect();
        return;
      }
      _channelSync = sync;
    } on Object catch (error) {
      if (_closed || _disposed || !identical(_readySession, session)) return;
      _channelFailure = reportingFailure(error);
    }
    _reopeningChannel = false;
    _syncDerivedState(forceNotify: true);
  }

  // A channel opened again as the controller closed is let go without changing what it shows.
  void _onSyncFailure(AgentsException? failure) {
    if (_disposed || _closed) return;
    _channelFailure = failure;
    _syncDerivedState();
  }

  /// Tries again on [error]: sends again a question that failed to send, loads again older
  /// messages that failed to load, opens a session that failed to open, dropped or is offline,
  /// and opens again the channel that stopped following its conversation. An error trying again
  /// cannot help with ([canRetry] false) is dismissed instead.
  Future<void> retry() async {
    if (_closed || _disposed) return;
    if (!canRetry) {
      clearError();
    } else if (_sendError != null) {
      if (_lastRequest case final request?) {
        await _send(request);
      } else {
        clearError();
      }
    } else if (_loadOlderError != null) {
      _loadOlderError = null;
      _syncDerivedState();
      await loadOlderMessages();
    } else {
      await retryOpen();
    }
  }

  /// Whether [retry] can help with [error]. False only for the agent failing to answer with no
  /// failed send, and for photos that could not be read, which fail the same way each time:
  /// [retry] then dismisses the error instead, as [clearError] does.
  bool get canRetry =>
      _sendError is! UnreadablePhotosException && (_sendError != null || _agentFailure == null);

  /// Whether [clearError] clears [error], so a banner can offer to dismiss it: a failed send, the
  /// agent failing to answer, a failed load of older messages, or a failure to open, which the next
  /// question opens again. A conversation attached by `sessionId` that failed to open keeps its
  /// failure until it opens, which [retryOpen] or the next question tries again.
  bool get canClearError =>
      _sendError != null || _agentFailure != null || _loadOlderError != null || _clearsOpenError;

  bool get _clearsOpenError =>
      _state is SessionConnectionFailed && !_isPreview && _sessionId == null;

  /// Clears a failed send, taking back the question that could not be sent, the agent failing to
  /// answer, a failed load of older messages, and a new conversation's failure to open. A
  /// question whose photos could not be read goes back to the composer without them.
  void clearError() {
    if (_disposed) return;
    if (_sendError != null) {
      _batchUpdate(() => _set(_pendingMessage, null));
      if ((_sendError, _lastRequest) case (UnreadablePhotosException(), final request?)) {
        _restoreDraft(request, without: _unreadablePhotos);
      }
    }
    _sendError = null;
    _unreadablePhotos = const [];
    _agentFailure = null;
    _loadOlderError = null;
    if (_clearsOpenError) _state = const SessionConnectionIdle();
    _syncDerivedState();
  }

  /// Sends [text] with optional [attachments] and [chatOption] to the agent. [uiAction] is what
  /// the person did in the UI an earlier reply showed, such as an [AIUIAction]'s `json`, which
  /// [text] says in their words, such as its `label`.
  ///
  /// The text is sent trimmed, and a question with no text and nothing attached is not sent. The
  /// question shows at once; a session not open yet, such as an attached one while its history
  /// loads or one that failed to open, is opened first, and [interrupt] takes the question back
  /// until it is asked.
  Future<void> createResponse(
    String text, {
    List<ComposerAttachment> attachments = const [],
    ChatOption? chatOption,
    Map<String, Object?>? uiAction,
    bool isRegenerate = false,
  }) async {
    if (_closed || _disposed) return;
    final trimmed = text.trim();
    if (trimmed.isEmpty && attachments.isEmpty) {
      if (uiAction != null) {
        reportPartIssue(() => "A UI action wasn't sent: it has no label to send as the question.");
      }
      return;
    }

    await _send(
      AIRequestContext(
        text: trimmed,
        attachments: List<ComposerAttachment>.unmodifiable(attachments),
        chatOption: chatOption,
        uiAction: uiAction,
        isRegenerate: isRegenerate,
      ),
    );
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

  Future<void> _send(AIRequestContext request) async {
    if (_closed || _disposed) return;
    if (_isPreview) {
      if (canSend) await _performPreviewSend(request);
      return;
    }
    await _performSend(request);
  }

  /// Stops the reply in flight and cancels any pending send still awaiting [open]. A question it
  /// cancels goes back into the composer if that is empty, also when the session then fails to
  /// open, and [retry] then opens the session again without sending it.
  Future<void> interrupt() async {
    if (_disposed) return;
    _stops += 1;
    _awaitingReply = false;
    _batchUpdate(() {
      var changed = false;
      if (_set(_pendingMessage, null)) changed = true;
      if (_isPreview && _set(_activity, null)) changed = true;
      return changed;
    });
    _syncDerivedState();
    if (_isPreview) return;

    final session = _readySession;
    if (session == null || !session.isWatched) return;
    try {
      session.interrupt();
    } on SocketClosedException {
      // Reply in flight stopped with the socket.
      // ignore: avoid_catching_errors, interrupt reports a session that isn't running this way.
    } on StateError {
      // Session not started or already closed.
    }
  }

  /// Use [interrupt].
  @Deprecated('Use interrupt instead.')
  Future<void> stop() => interrupt();

  /// Loads older channel messages if available.
  Future<void> loadOlderMessages() async {
    if (_closed || _disposed || _isPreview) return;
    if (!_hasOlderMessages.value || _isLoadingOlderMessages.value) return;
    final sync = _channelSync;
    if (sync == null) return;
    _batchUpdate(() => _set(_isLoadingOlderMessages, true));
    try {
      await sync.loadOlderMessages();
      if (!_disposed && _loadOlderError != null) {
        _loadOlderError = null;
        _syncDerivedState();
      }
    } on Object catch (error) {
      if (!_disposed) {
        _loadOlderError = reportingFailure(error);
        _syncDerivedState();
      }
    } finally {
      if (!_disposed) {
        _batchUpdate(() => _set(_isLoadingOlderMessages, false));
      }
    }
  }

  /// Records a thumbs-up or thumbs-down [rating] for [reply] (or clears it when `null`).
  Future<void> rate(AIMessage reply, AIMessageRating? rating) async {
    if (_disposed) return;
    final next = Map<String, AIMessageRating>.of(_ratings.value);
    if (rating == null) {
      next.remove(reply.id);
    } else {
      next[reply.id] = rating;
    }
    _batchUpdate(() => _setMap(_ratings, Map<String, AIMessageRating>.unmodifiable(next)));
    await _onRate?.call(reply, rating);
  }

  /// Re-asks the user prompt immediately preceding [reply], if one exists.
  Future<void> regenerate(AIMessage reply) async {
    if (_closed || _disposed || !canSend) return;
    final current = _messages.value;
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
    final decision = allowed ? AIToolApprovalDecision.allowed : AIToolApprovalDecision.declined;

    if (_isPreview) {
      _setToolApprovalState(toolCallId, AIToolApprovalSent(decision));
      final updated = [
        for (final req in _pendingApprovals.value)
          if (req.id != toolCallId) req,
      ];
      _batchUpdate(
        () => _setList(_pendingApprovals, List<ToolApprovalRequest>.unmodifiable(updated)),
      );
      return;
    }

    _setToolApprovalState(toolCallId, AIToolApprovalSending(decision));
    try {
      await open();
      if (_closed || _disposed) return;
      // Null while the channel is opened again, or after that failed.
      final sync = _channelSync;
      if (sync == null) {
        throw _channelFailure ??
            const ConfigurationException('the conversation is opening again: try once it has');
      }
      sync.decideTool(toolCallId, allowed: allowed, summary: summary);
      _setToolApprovalState(toolCallId, AIToolApprovalSent(decision));
    } on Object catch (error) {
      if (_disposed) return;
      _setToolApprovalState(toolCallId, AIToolApprovalFailed(decision, error));
    }
  }

  /// Opens [url], the sign-in page for [toolCallId], with `onSignIn`.
  ///
  /// Fails [toolCallId]'s sign-in instead unless the newest message that may ask this user
  /// ([AIMessage.canAsk]) shows it waiting for a sign-in at [url].
  Future<void> connectTool(String toolCallId, String url) =>
      _authorizeTool(toolCallId, Uri.tryParse(url), retry: false);

  /// Use [connectTool], or [retryToolAuthorization] for a sign-in that expired or failed.
  @Deprecated('Use connectTool or retryToolAuthorization instead.')
  Future<void> authorizeTool(AIToolCallPart call) async {
    if (call.authorization case final authorization?) {
      await _authorizeTool(call.id, authorization.launchUrl, retry: true);
    }
  }

  Future<void> _authorizeTool(String toolCallId, Uri? url, {required bool retry}) async {
    if (_closed || _disposed) return;
    final onSignIn = _onSignIn;
    if (onSignIn == null) return;
    final page = _shownAuthorizationCall(toolCallId, retry: retry)?.authorization?.launchUrl;
    if (page == null || page != url) {
      _setToolAuthorizationState(
        toolCallId,
        AIToolAuthorizationFailed(_authorizationNotShown(toolCallId)),
      );
      return;
    }

    _setToolAuthorizationState(toolCallId, const AIToolAuthorizationConnecting());
    try {
      final connected = await onSignIn('$page');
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
      if (_askingAgainToSignIn || _status.value.isBusy) return;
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
    if (_isPreview) {
      _setToolAuthorizationState(call.id, const AIToolAuthorizationDeclined());
      return;
    }

    _setToolAuthorizationState(call.id, const AIToolAuthorizationDeclining());
    try {
      final session = await open();
      if (_closed || _disposed) return;
      session.declineLogin(call.id);
      _setToolAuthorizationState(call.id, const AIToolAuthorizationDeclined());
    } on Object catch (error) {
      if (_disposed) return;
      _setToolAuthorizationState(call.id, AIToolAuthorizationFailed(error));
    }
  }

  /// Disconnects channel sync and ends or detaches the underlying session according to
  /// `closeOnDispose`, deleting an unused pre-warmed lazy session if one was opened.
  Future<void> close() => _closing ??= _doClose();

  Future<void> _performSend(AIRequestContext request) async {
    _checkNotClosed();
    _sendError = null;
    _unreadablePhotos = const [];
    _agentFailure = null;
    _loadOlderError = null;
    _lastRequest = request;

    final pendingId = 'pending-${++_nextLocalId}';
    final pending = AIPendingMessage(
      id: pendingId,
      text: request.text,
      attachments: [for (final item in request.attachments) item.toMessageAttachment()],
      createdAt: DateTime.now(),
    );
    _messageCountAtSubmit = _messages.value.length;
    _idsAtSubmit = {for (final message in _messages.value) message.id};
    _awaitingReply = true;
    _batchUpdate(() => _set(_pendingMessage, pending));
    _syncDerivedState();

    final stops = _stops;
    try {
      final session = await open();
      _checkNotStopped(stops, request);

      final encoded = await Photos.trySources(request.attachments);
      _checkNotStopped(stops, request);

      if (encoded.failed.isNotEmpty) {
        _awaitingReply = false;
        _unreadablePhotos = encoded.failed;
        _sendError = UnreadablePhotosException([
          for (final file in encoded.failed)
            if (file.name.isNotEmpty) file.name else file.path,
        ]);
        _syncDerivedState();
        return;
      }

      _markUsed(session.id);
      final reqOptions = _requestBuilder?.call(request);
      await session.responses.create(
        request.text,
        images: encoded.images,
        audio: reqOptions?.audio,
        maxOutputTokens: reqOptions?.maxOutputTokens,
        reasoningEffort: reqOptions?.reasoningEffort,
        uiAction: request.uiAction,
      );
      if (stops != _stops) {
        await interrupt();
      }
    } on AIConversationCancelledException {
      _awaitingReply = false;
      _batchUpdate(() => _set(_pendingMessage, null));
      _syncDerivedState();
    } on Object catch (error) {
      _awaitingReply = false;
      if (!_closed && !_disposed) {
        // A stopped question isn't a failed send, so [retry] only opens the session again.
        if (stops == _stops) {
          _sendError = reportingFailure(error);
        } else {
          _restoreDraft(request);
        }
        _syncDerivedState();
      }
    }
  }

  Future<void> _performPreviewSend(AIRequestContext request) async {
    _sendError = null;
    _agentFailure = null;
    _loadOlderError = null;
    _lastRequest = request;
    _batchUpdate(() => _set(_pendingMessage, null));

    final stops = _stops;
    final userMsg = AIMessage(
      id: _allocatePreviewId('preview-user'),
      role: MessageRole.user,
      text: request.text,
      attachments: [for (final item in request.attachments) item.toMessageAttachment()],
    );
    _previewMessages.add(userMsg);
    _batchUpdate(() => _setList(_messages, List<AIMessage>.unmodifiable(_previewMessages)));

    final respond = _previewOnSend;
    if (respond == null) {
      _awaitingReply = false;
      _batchUpdate(() => _set(_activity, null));
      _syncDerivedState();
      return;
    }

    _awaitingReply = true;
    _batchUpdate(
      () => _set(_activity, const AIAgentActivity(state: AIAgentActivityState.thinking)),
    );
    _syncDerivedState();

    try {
      final replyText = await respond(request.text);
      if (_closed || _disposed || stops != _stops) {
        _awaitingReply = false;
        _batchUpdate(() => _set(_activity, null));
        _syncDerivedState();
        return;
      }
      _previewMessages.add(
        AIMessage(
          id: _allocatePreviewId('preview-assistant'),
          role: MessageRole.assistant,
          text: replyText,
        ),
      );
      _awaitingReply = false;
      _batchUpdate(() {
        var changed = false;
        if (_set(_activity, null)) changed = true;
        if (_setList(_messages, List<AIMessage>.unmodifiable(_previewMessages))) changed = true;
        return changed;
      });
      _syncDerivedState();
    } on Object catch (error) {
      _awaitingReply = false;
      if (!_closed && !_disposed) {
        _sendError = reportingFailure(error);
        // Shown as waiting to go, as a question that could not be sent is, so that Dismiss takes
        // it back and Retry sends it once.
        _previewMessages.remove(userMsg);
        _batchUpdate(() {
          _setList(_messages, List<AIMessage>.unmodifiable(_previewMessages));
          _set(
            _pendingMessage,
            AIPendingMessage(
              id: userMsg.id,
              text: userMsg.text,
              attachments: userMsg.attachments,
              createdAt: DateTime.now(),
            ),
          );
          _set(_activity, null);
          return true;
        });
        _syncDerivedState();
      }
    }
  }

  String _allocatePreviewId(String prefix) {
    late String candidate;
    do {
      candidate = '$prefix-${++_nextLocalId}';
    } while (_previewMessages.any((message) => message.id == candidate));
    return candidate;
  }

  void _start(bool opensNow, {String? activeSessionId}) {
    _state = opensNow ? const SessionConnectionConnecting() : const SessionConnectionIdle();
    _activeSessionId = ValueNotifier<String?>(activeSessionId);
    _isOpening = ValueNotifier<bool>(opensNow);
    _connection = ValueNotifier<SessionConnectionState>(_state);
    if (_opensWhileWriting) {
      _composer.addListener(_onComposerChanged);
    }
    if (opensNow) {
      unawaited(open().then<void>((_) {}, onError: (Object _) {}));
    }
  }

  static Future<AgentSession> _sessionOf(
    StreamAgents agents,
    String? agent,
    String? sessionId,
    SessionOptions options,
  ) {
    if (sessionId != null) {
      return agents.sessions.attach(sessionId, tools: options.tools, start: false);
    }
    if (agent != null) return agents.agent(agent).chat(options: options);
    return agents.chat(options: options);
  }

  static Future<AgentSession> _noSession() =>
      Future<AgentSession>.error(const AIConversationCancelledException());

  // Whether the controller makes the session itself, and so knows a new conversation's session is
  // its own to delete.
  bool get _makesSession => _agents != null;

  Future<AgentSession> _newSession() async {
    if (_makesSession) return _createSession();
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

  Future<AgentSession> _doOpen() async {
    // An earlier attempt's history, kept while it failed, gives way to this attempt's.
    _channelSync?.disconnect();
    _channelSync = null;
    _channelFailure = null;
    _state = const SessionConnectionConnecting();
    _syncOpening();

    try {
      final AgentSession session;
      final previous = _current;
      if (previous != null && previous.failure.value == null && !previous.hasStopped) {
        // Made by an attempt that could not finish opening it.
        session = previous;
      } else {
        session = await _newSession();
        _current = session;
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

      if (_closed) throw const AIConversationCancelledException();

      // Started alongside its channel, so a session returned before its socket opened shows its
      // history meanwhile. One already starting is not started twice.
      final watching = session.isWatched && !session.isConnected.value
          ? (session.start()..ignore())
          : null;

      final sync = await AIChannelSync.open(
        session,
        onMessages: _onSyncMessages,
        onActivity: _onSyncActivity,
        onFailure: _onSyncFailure,
      );

      if (_closed) {
        sync.disconnect();
        throw const AIConversationCancelledException();
      }

      _channelSync = sync;
      _syncOpening();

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
      _state = const SessionConnectionReady();
      // One update, so what listens reads the open session, its socket and its id together.
      _batchUpdate(() {
        if (_announcesOnOpen) _set(_activeSessionId, session.id);
        _applyDerivedState();
        return true;
      });
      if (_announcesOnOpen) {
        _announceSession(session.id);
      }
      return session;
    } on Object catch (error) {
      final unopened = _current;
      if (_closed) {
        if (unopened != null) {
          _current = null;
          await _discardSession(unopened);
        }
        throw const AIConversationCancelledException();
      }
      // A session the controller made itself is let go of, and made again by the next attempt.
      // One from `createSession` stays in hand, and the next attempt opens it again.
      if (_makesSession && unopened != null) {
        _current = null;
        unawaited(_discardSession(unopened));
      }
      final failure = reportingFailure(error);
      _state = SessionConnectionFailed(
        message: failure.message,
        cause: failure,
        isOffline: isOfflineError(failure),
      );
      _syncDerivedState();
      rethrow;
    }
  }

  void _onSyncMessages(List<AIMessage> nextMessages, bool hasOlder) {
    if (_disposed || _closed) return;

    // Clear optimistic pending message once the server/channel has echoed a new message.
    // By the newest message as well as by how many there are: a channel opened again holds only its
    // newest page, which may be no longer than what was loaded.
    final newer =
        nextMessages.length > _messageCountAtSubmit ||
        (nextMessages.isNotEmpty && !_idsAtSubmit.contains(nextMessages.last.id));
    var nextPending = _pendingMessage.value;
    if (nextPending != null && _sendError == null && newer) {
      nextPending = null;
    }

    // Clear awaitingReply once a reply has appeared or settled.
    final last = nextMessages.lastOrNull;
    if (_awaitingReply && last != null && last.role == MessageRole.assistant) {
      if (last.isGenerating || newer) {
        _awaitingReply = false;
      }
    }

    _batchUpdate(() {
      var changed = false;
      if (_setList(_messages, nextMessages)) changed = true;
      if (_set(_hasOlderMessages, hasOlder)) changed = true;
      if (_set(_pendingMessage, nextPending)) changed = true;
      if (_applyDerivedState()) changed = true;
      return changed;
    });
  }

  void _onSyncActivity(AIAgentActivity? nextActivity) {
    if (_disposed || _closed) return;
    if (nextActivity?.state == AIAgentActivityState.error) {
      _awaitingReply = false;
    }
    _batchUpdate(() {
      var changed = false;
      if (_set(_activity, nextActivity)) changed = true;
      if (_applyDerivedState()) changed = true;
      return changed;
    });
  }

  // Lets go of a session that did not finish opening.
  Future<void> _discardSession(AgentSession session) async {
    final agents = _agents;
    if (agents == null) {
      await _release(session);
      return;
    }
    if (_sessionId != null) {
      await session.detach().then<void>((_) {}, onError: (Object _) {});
      return;
    }
    await session.close().then<void>((_) {}, onError: (Object _) {});
    await agents.sessions.delete(session.id).then<void>((_) {}, onError: (Object _) {});
  }

  // The model failing to write an answer means nothing more of it comes; the agent answering
  // again takes that back.
  void _onAgentEvent(AgentEvent event) {
    if (_disposed) return;
    if (event.kind == AgentEventKind.responding) {
      if (_agentFailure == null) return;
      _agentFailure = null;
    } else if (const {'llm', 'sts'}.contains(event['context'])) {
      _awaitingReply = false;
      final error = event.error;
      _agentFailure = ReportedException(
        code: error?.code ?? '',
        type: error?.type ?? '',
        docUrl: error?.docUrl ?? '',
        context: '${event['context']}',
        message: error?.message ?? '',
      );
    } else {
      return;
    }
    _syncDerivedState();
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
          _batchUpdate(
            () => _setList(_pendingApprovals, List<ToolApprovalRequest>.unmodifiable(approvals)),
          );
          _syncToolCalls(session.conversation.value, approvals: approvals);
        }),
      );
    _sessionFailure = session.failure.value;
    _batchUpdate(
      () => _setList(
        _pendingApprovals,
        List<ToolApprovalRequest>.unmodifiable(session.approvals.value),
      ),
    );
    _syncToolCalls(session.conversation.value, approvals: session.approvals.value);
  }

  void _syncToolCalls(Conversation conversation, {List<ToolApprovalRequest>? approvals}) {
    if (_disposed || _isPreview) return;
    final known = _startTimesByCallId.length;
    final answer = AIToolCallPart.latestAnswer(conversation, startedAt: _startTimesByCallId);
    final startTimesAdded = _startTimesByCallId.length != known;

    final activeApprovals = approvals ?? _readySession?.approvals.value ?? _pendingApprovals.value;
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

    _batchUpdate(() {
      var changed = false;
      if (_setList(_activeToolCalls, nextCalls)) changed = true;
      if (startTimesAdded &&
          _setMap(_toolCallStartTimes, Map<String, DateTime>.unmodifiable(_startTimesByCallId))) {
        changed = true;
      }
      return changed;
    });
  }

  void _cancelSessionSubscriptions() {
    for (final subscription in _sessionSubscriptions) {
      unawaited(subscription.cancel());
    }
    _sessionSubscriptions.clear();
  }

  void _onComposerChanged() {
    if (_closed || _disposed || _restoringDraft) return;
    if (_readySession != null || _opening != null || _state is SessionConnectionFailed) return;
    if (!_composer.hasContent) return;
    unawaited(open().then<void>((_) {}, onError: (Object _) {}));
  }

  void _markUsed(String id) {
    _used = true;
    _announceSession(id);
  }

  void _announceSession(String id) {
    final shouldNotifyCallback = !_announcedSession;
    _announcedSession = true;
    _batchUpdate(() => _set(_activeSessionId, id));
    if (!shouldNotifyCallback) return;
    try {
      _onSessionStarted?.call(id);
    } on Object catch (error, stack) {
      // The app's own failure: it fails neither the open nor the question being sent.
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'stream_agents_ui',
          context: ErrorDescription('while calling onSessionStarted'),
        ),
      );
    }
  }

  void _checkNotClosed() {
    if (_closed) throw const AIConversationCancelledException();
  }

  void _checkNotStopped(int stops, AIRequestContext request) {
    _checkNotClosed();
    if (stops == _stops) return;
    _restoreDraft(request);
    throw const AIConversationCancelledException();
  }

  void _restoreDraft(AIRequestContext request, {List<ComposerAttachment> without = const []}) {
    if (_disposed || _composer.hasContent) return;
    // The composer can't carry a UI action, so its label alone would send without it.
    if (request.isRegenerate || request.uiAction != null) return;
    _restoringDraft = true;
    try {
      _composer.textEditingController.text = request.text;
      _composer.addAttachments([
        for (final attachment in request.attachments)
          if (!without.any((failed) => identical(failed, attachment))) attachment,
      ]);
      if (request.chatOption case final option?) {
        _composer.selectChatOption(option);
      }
    } finally {
      _restoringDraft = false;
    }
  }

  void _setToolApprovalState(String toolCallId, AIToolApprovalState state) {
    if (_disposed) return;
    final next = Map<String, AIToolApprovalState>.of(_toolApprovalStates.value)
      ..[toolCallId] = state;
    _batchUpdate(
      () => _setMap(_toolApprovalStates, Map<String, AIToolApprovalState>.unmodifiable(next)),
    );
  }

  void _setToolAuthorizationState(String toolCallId, AIToolAuthorizationState state) {
    if (_disposed) return;
    final next = Map<String, AIToolAuthorizationState>.of(_toolAuthorizationStates.value)
      ..[toolCallId] = state;
    _batchUpdate(
      () => _setMap(
        _toolAuthorizationStates,
        Map<String, AIToolAuthorizationState>.unmodifiable(next),
      ),
    );
  }

  /// Tool call [id] as the newest message that may ask this user shows it: waiting for them to
  /// sign in, or, with [retry], offering to sign in again. `null` when none does.
  AIToolCallPart? _shownAuthorizationCall(String id, {required bool retry}) {
    final userId = currentUserId;
    for (final message in _messages.value.reversed) {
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

  AgentsException? _computeError() =>
      _sendError ??
      _agentFailure ??
      _loadOlderError ??
      _openFailure ??
      _sessionFailure ??
      _channelFailure;

  AgentsException? get _openFailure => _isPreview
      ? _previewError
      : switch (_state) {
          SessionConnectionFailed(:final cause) => cause,
          _ => null,
        };

  static ThinkingStatusThinking? _thinkingFrom(AIAgentActivity? activity) => switch (activity) {
    AIAgentActivity(:final state, :final text, :final skills)
        when state != AIAgentActivityState.error =>
      ThinkingStatusThinking(
        label: text,
        skills: skills,
        isWorking: state == AIAgentActivityState.checkingExternalSources,
      ),
    _ => null,
  };

  ThinkingStatus _computeStatus() {
    final current = _messages.value;
    for (var i = current.length - 1; i >= 0; i--) {
      final m = current[i];
      if (m.role == MessageRole.assistant && m.isGenerating) {
        return const ThinkingStatusStreaming();
      }
    }
    if (_thinkingFrom(_activity.value) case final thinking?) return thinking;
    if ((_pendingMessage.value != null && _sendError == null) || _awaitingReply) {
      return const ThinkingStatusThinking();
    }
    if (_sendError case final error?) {
      return ThinkingStatusError(
        message: error.message,
        cause: error,
        canRetry: error is! UnreadablePhotosException,
      );
    }
    if (_agentFailure case final failure?) {
      return ThinkingStatusError(message: failure.message, cause: failure, canRetry: false);
    }
    if (_loadOlderError case final error?) {
      return ThinkingStatusError(message: error.message, cause: error);
    }
    return const ThinkingStatusIdle();
  }

  bool _applyDerivedState() {
    final mergedError = _computeError();
    final nextStatus = _computeStatus();
    final bool connected;
    final bool reconnecting;
    final bool offline;
    if (_isPreview) {
      connected = !_closed && _previewConnected;
      reconnecting = !_closed && _previewReconnecting;
      offline = _previewOffline || isOfflineError(mergedError);
    } else {
      final session = _readySession;
      connected = !_closed && (session?.isConnected.value ?? false);
      final ended = session != null && (session.hasStopped || session.state is Ended);
      reconnecting =
          !_closed &&
          session != null &&
          session.isWatched &&
          !connected &&
          _sessionFailure == null &&
          !ended;
      offline = isOfflineError(mergedError);
    }
    _composer.setGenerating(nextStatus.isBusy);
    var changed = false;
    if (_setStatus(nextStatus)) changed = true;
    if (_set(_isOpening, _computeOpening())) changed = true;
    if (_set(_isConnected, connected)) changed = true;
    if (_set(_isReconnecting, reconnecting)) changed = true;
    if (_set(_error, mergedError)) changed = true;
    if (_set(_isOffline, offline)) changed = true;
    // Last, so what listens to it reads the rest already up to date.
    if (_set(_connection, _state)) changed = true;
    return changed;
  }

  // An open the controller was closed during stays opening until it settles. An open session's
  // channel opened again counts too, though the connection stays ready.
  bool _computeOpening() =>
      (_reopeningChannel && !_closed) ||
      (_state is SessionConnectionConnecting &&
          _channelSync == null &&
          !(_closed && _opening == null));

  void _syncOpening() => _batchUpdate(() {
    var changed = false;
    final error = _computeError();
    if (_set(_isOpening, _computeOpening())) changed = true;
    if (_set(_error, error)) changed = true;
    if (_set(_isOffline, isOfflineError(error))) changed = true;
    if (_set(_connection, _state)) changed = true;
    return changed;
  });

  void _syncDerivedState({bool forceNotify = false}) {
    if (_disposed) return;
    _batchUpdate(() => _applyDerivedState() || forceNotify);
  }

  Future<void> _doClose({List<_LifecycleHook> extraHooks = const []}) async {
    _closed = true;
    _awaitingReply = false;
    if (_isPreview) {
      _previewConnected = false;
      _previewReconnecting = false;
    } else {
      _syncDerivedState(forceNotify: true);
    }

    final hooks = <_LifecycleHook>[...extraHooks, ..._lifecycleHooks];
    for (final hook in hooks) {
      final beforeClose = hook.onBeforeClose;
      if (beforeClose != null) {
        await beforeClose().then<void>((_) {}, onError: (Object _) {});
      }
    }

    AgentSession? session;
    if (!_isPreview) {
      if (_opening case final opening?) {
        await opening.then<void>((_) {}, onError: (Object _) {});
      }
      _cancelSessionSubscriptions();
      _channelSync?.disconnect();
      _channelSync = null;
      session = _current;
      _current = null;
    }

    if (!_disposed) {
      _composer.setGenerating(false);
      _batchUpdate(() {
        var changed = false;
        if (_set(_isOpening, false)) changed = true;
        if (_set(_isConnected, false)) changed = true;
        if (_set(_isReconnecting, false)) changed = true;
        if (_set(_pendingMessage, null)) changed = true;
        if (_setStatus(const ThinkingStatusIdle())) changed = true;
        if (_setList(_pendingApprovals, const <ToolApprovalRequest>[])) changed = true;
        if (_setList(_activeToolCalls, const <AIToolCallPart>[])) changed = true;
        return changed;
      });
    }

    if (session != null) await _release(session);
  }

  Future<void> _release(AgentSession session) async {
    final agents = _agents;
    if (agents != null && _opensWhileWriting && !_used) {
      await session.close().then<void>((_) {}, onError: (Object _) {});
      await agents.sessions.delete(session.id).then<void>((_) {}, onError: (Object _) {});
    } else if (_closeOnDispose) {
      await session.close().then<void>((_) {}, onError: (Object _) {});
    } else {
      await session.detach().then<void>((_) {}, onError: (Object _) {});
    }
  }

  bool _setStatus(ThinkingStatus next) {
    if (_disposed) return false;
    return _status.update(next);
  }

  bool _set<T>(ValueNotifier<T> notifier, T next) {
    if (_disposed || notifier.value == next) return false;
    notifier.value = next;
    return true;
  }

  bool _setList<T>(ValueNotifier<List<T>> notifier, List<T> next) {
    if (_disposed || listEquals(notifier.value, next)) return false;
    notifier.value = next;
    return true;
  }

  bool _setMap<K, V>(ValueNotifier<Map<K, V>> notifier, Map<K, V> next) {
    if (_disposed || mapEquals(notifier.value, next)) return false;
    notifier.value = next;
    return true;
  }

  void _batchUpdate(bool Function() mutate) {
    if (_disposed) return;
    if (mutate() && !_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    if (_opensWhileWriting) {
      _composer.removeListener(_onComposerChanged);
    }
    if (_ownsComposer) {
      _composer.dispose();
    }
    final hooks = List<_LifecycleHook>.of(_lifecycleHooks);
    _lifecycleHooks.clear();
    for (final hook in hooks) {
      hook.onDispose?.call();
    }
    _activeSessionId.dispose();
    _isOpening.dispose();
    _connection.dispose();
    _messages.dispose();
    _pendingMessage.dispose();
    _status.dispose();
    _activity.dispose();
    _hasOlderMessages.dispose();
    _isLoadingOlderMessages.dispose();
    _ratings.dispose();
    _toolApprovalStates.dispose();
    _toolAuthorizationStates.dispose();
    _isConnected.dispose();
    _isReconnecting.dispose();
    _isOffline.dispose();
    _error.dispose();
    _pendingApprovals.dispose();
    _activeToolCalls.dispose();
    _toolCallStartTimes.dispose();
    if (!_closed) {
      unawaited(_closing ??= _doClose(extraHooks: hooks));
    }
    super.dispose();
  }
}

/// Internal lifecycle and preview hooks for sibling packages such as `stream_agents_voice`.
@internal
extension AgentSessionControllerInternal on AgentSessionController {
  /// Whether this session controller was created via [AgentSessionController.preview].
  bool get isPreview => _isPreview;

  /// Whether [AgentSessionController.dispose] has already been called.
  bool get isDisposed => _disposed;

  /// Opens the session, verifies it has not been closed, and marks a lazy session as used.
  Future<AgentSession> openAndMarkUsed() async {
    final session = await open();
    _checkNotClosed();
    _markUsed(session.id);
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
