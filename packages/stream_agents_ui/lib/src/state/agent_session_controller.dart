// Sibling Flutter package bridging internal hooks in stream_agents_core.
// ignore_for_file: invalid_use_of_internal_member

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:stream_agents_core/stream_agents_core.dart';

import 'package:stream_agents_ui/src/chat/chat.dart';
import 'message_composer_controller.dart';
import 'offline_error.dart';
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
/// Made with [AgentSessionController.create] for a session the app makes,
/// [AgentSessionController.fromSession] for one it already has, or [AgentSessionController.preview]
/// for previews, demos and tests that touch no network.
final class AgentSessionController extends ChangeNotifier {
  /// Creates a session controller backed by [agents].
  ///
  /// When [closeOnDispose] is `true` (the default), [close] and [dispose] end the underlying
  /// session on the router. Pass `closeOnDispose: false` for a persistent conversation the user
  /// can come back to so [close] and [dispose] call [AgentSession.detach] instead (leaving the
  /// session running on the router while still closing and deleting an unused pre-warmed lazy
  /// session).
  ///
  /// [lazy] waits until the person starts writing, asks something or starts voice; [sessionId]
  /// attaches to that session, showing its history while its socket opens.
  ///
  /// Use [AgentSessionController.create]: `createSession: () => agents.chat(options: options)`,
  /// `agents.agent(agent).chat(...)` or `agents.sessions.attach(sessionId, start: false)`, with
  /// `startsImmediately: false` for [lazy]. A lazy conversation's session that was never used is
  /// not deleted by [create]: the app deletes it after [close] if it wants it gone.
  @Deprecated('Use AgentSessionController.create.')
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
    _tools = options.withTools(tools).tools;
    _start(autoOpen ?? (!lazy || _sessionId != null), activeSessionId: _sessionId);
  }

  /// Opens the session [createSession] makes and follows its conversation.
  ///
  /// [createSession] is called again when opening is retried after it threw, and when [retry]
  /// replaces a session whose socket stopped for good: to keep the conversation then, return one
  /// that carries on the same session, as `agents.sessions.attach(id, start: false)` makes. If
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

  /// Follows [session], which is already open.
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
       _agents = null,
       _sessionId = null,
       _opensWhileWriting = false,
       _announcesOnOpen = true,
       _onSessionStarted = null,
       _ownsComposer = composer == null,
       _isPreview = false,
       _previewOnSend = null,
       _composer = composer ?? MessageComposerController() {
    _current = session;
    _replacesStopped = false;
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
    @Deprecated('A preview has no session, whose socket this was.') bool isConnected = true,
    @Deprecated('A preview has no session, whose socket this was.') bool isReconnecting = false,
    bool isOffline = false,
    @Deprecated(
      'Use status: ThinkingStatusError for a question or the answer, or connection: '
      'SessionConnectionFailed for opening.',
    )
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
    // A preview made connecting with messages shows them opening again.
    _reopening = true;
    _previewConnected = isConnected;
    _previewReconnecting = isReconnecting;
    _previewOffline = isOffline || (connection is SessionConnectionFailed && connection.isOffline);
    _previewError = error ?? (state is SessionConnectionFailed ? state.cause : null);
    _previewMessages.addAll(messages);

    _activeSessionId = ValueNotifier<String?>(null);
    _isOpening = ValueNotifier<bool>(state is SessionConnectionConnecting);
    _connection = ValueNotifier<SessionConnectionState>(state);
    _messages.value = List<AIMessage>.unmodifiable(_previewMessages);
    _hasMessages.value = messages.isNotEmpty;
    if (activity != null) _previewWorkingOn(activity);
    _status.value = status == const ThinkingStatusThinking() ? _working ?? status : status;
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
  final _hasMessages = ValueNotifier<bool>(false);
  final _status = ThinkingStatusNotifier();
  // ignore: deprecated_member_use_from_same_package, the activity kept for [activity].
  final _activity = ValueNotifier<AIAgentActivity?>(null);
  // What the agent is doing about the latest question, as its session says or a preview was
  // made with; and whether it failed to answer, until it answers again.
  ThinkingStatusThinking? _working;
  var _unanswered = false;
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
  Future<AgentSession>? _opening;
  Future<void>? _closing;
  AIRequestContext? _lastRequest;
  var _messageCountAtSubmit = 0;

  AgentsException? _sendError;
  List<ComposerAttachment> _unreadablePhotos = const [];
  AgentsException? _sessionFailure;
  AgentsException? _agentFailure;
  AgentsException? _loadOlderError;

  var _used = false;
  var _announcedSession = false;
  var _restoringDraft = false;
  var _awaitingReply = false;
  // A reply the person stopped, and whether the agent's activity is ignored until it answers
  // again: the channel says both are done a moment later.
  String? _stoppedReplyId;
  var _stoppedActivity = false;
  var _stops = 0;
  var _replacesStopped = true;
  List<AgentTool> _tools = const [];
  Future<void>? _retrying;
  // Whether [_doOpen] runs again after the session was open or failed, rather than for the
  // first time.
  var _reopening = false;
  var _closed = false;
  var _disposed = false;

  /// The composer controller associated with this session.
  MessageComposerController get composer => _composer;

  /// The [AgentSession] this controller follows: the one given to [fromSession], or the one
  /// `createSession` made, as soon as it is made, before it is open. It stays while it fails to
  /// open, and once its socket stopped for good until [retry] makes another; [fromSession]'s
  /// session is never replaced. `null` before one is made, after a session the controller made
  /// itself failed to open, and once closed.
  AgentSession? get session => _closed ? null : _current;

  AgentSession? get _readySession => _state is SessionConnectionReady ? _current : null;

  /// Current user id, if any.
  String? get currentUserId => (_agents?.backend ?? _current?.backend)?.user?.id;

  /// Whether a connector sign-in handler was supplied to this controller.
  bool get hasSignInHandler => _onSignIn != null;

  /// Current conversation messages, oldest first.
  ValueListenable<List<AIMessage>> get messages => _messages;

  /// Optimistic user message currently being submitted, or `null`.
  ValueListenable<AIPendingMessage?> get pendingMessage => _pendingMessage;

  /// Whether the conversation shows anything: a message, or a question waiting to be sent.
  ValueListenable<bool> get hasMessages => _hasMessages;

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
  @Deprecated('Use session?.id, with hasMessages to tell whether it is in use.')
  ValueListenable<String?> get activeSessionId => _activeSessionId;

  /// How far opening the session has got.
  ///
  /// Idle until a session that opens on demand is needed, then connecting, and ready once its
  /// conversation shows and its socket is open, or failed. A socket that drops or stops after that
  /// leaves it ready; the session's `isConnected` and `failure` report that.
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

  /// Whether a question can be asked: until closed, and for a preview not while it connects.
  @internal
  bool get acceptsQuestions => _acceptsQuestions;

  /// Whether the session's socket dropped and is being opened again, or a preview was made so.
  @internal
  bool get showsReconnecting => _isReconnecting.value;

  /// Whether the session opens again after it was open or failed, as on [retry], rather than for
  /// the first time.
  @internal
  bool get isReopening => _reopening && _state is SessionConnectionConnecting;

  /// Whether [retry] can replace a session whose socket stopped for good: not the one given to
  /// [fromSession].
  @internal
  bool get replacesStopped => _replacesStopped;

  /// Whether [clearError] dismisses a failure to open: for every controller but a preview.
  @internal
  bool get dismissesOpenFailure => _clearsOpenError;

  /// Whether the underlying session socket is currently connected.
  @Deprecated("Use session?.isConnected: the session's socket.")
  ValueListenable<bool> get isConnected => _isConnected;

  /// Whether the session socket dropped and is reconnecting.
  @Deprecated("Use session?.isConnected and session?.failure: the session's socket.")
  ValueListenable<bool> get isReconnecting => _isReconnecting;

  /// Whether what failed did so for want of a network: opening the session, a question, or the
  /// session's socket.
  ValueListenable<bool> get isOffline => _isOffline;

  /// Unified error covering open, send (photos that could not be read and generated UI actions
  /// included), loading older messages, the agent failing to answer, and session failures.
  /// [canRetry] says whether [retry] can help with it.
  @Deprecated(
    'Use status for a question, the answer or older messages (ThinkingStatusError), connection '
    "for opening (SessionConnectionFailed) and session?.failure for the session's socket.",
  )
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

  /// Whether the user can send a message right now: until [close], a question asked before the
  /// session is open waits for it.
  @Deprecated('A question can be asked until close, and waits for the session to open.')
  bool get canSend => _acceptsQuestions;

  bool get _acceptsQuestions => !_closed && (!_isPreview || _state is! SessionConnectionConnecting);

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
    return _opening ?? _startOpening();
  }

  Future<AgentSession> _startOpening() {
    late final Future<AgentSession> tracked;
    tracked = _doOpen().whenComplete(() {
      if (identical(_opening, tracked)) {
        _opening = null;
      }
    });
    _opening = tracked;
    return tracked;
  }

  /// Retries opening the session after a failure, publishing any new failure to [error].
  @Deprecated('Use retry, which opens again a session that failed to open or stopped.')
  Future<void> retryOpen() => _retryOpen();

  Future<void> _retryOpen() async {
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
    await _openAgain();
  }

  // Opens the session again, making another in place of one whose socket stopped for good.
  Future<void> _openAgain() async {
    final Future<AgentSession> opening;
    if (_readySession case final session? when session.failure.value != null) {
      opening = _opening ?? _startOpening();
    } else {
      opening = open();
    }
    try {
      await opening;
    } on Object {
      // Published to [connection].
    }
  }

  /// Tries again on what failed: opens again a session that failed to open, sending the question
  /// that waited for it, or whose socket stopped for good ([AgentSession.failure]), which another
  /// session from `createSession` replaces; sends again a question that failed to send; and loads
  /// again older messages that failed to load. An error trying again cannot help with (`canRetry`
  /// false on [ThinkingStatusError]) is dismissed instead. Does nothing when nothing failed,
  /// except in a preview, which then shows as open and connected.
  Future<void> retry() {
    if (_closed || _disposed) return Future<void>.value();
    return _retrying ??= _retryOnce().whenComplete(() => _retrying = null);
  }

  Future<void> _retryOnce() async {
    final unsent = switch ((_sendError, _lastRequest)) {
      (final error?, final request?) when error is! UnreadablePhotosException => request,
      _ => null,
    };
    if (_state is SessionConnectionFailed) {
      if (unsent != null) {
        await _send(unsent);
      } else {
        await _retryOpen();
      }
    } else if (_sessionFailure != null && _replacesStopped) {
      await _openAgain();
      if (unsent != null && _readySession != null) await _send(unsent);
    } else if (_sendError != null || _agentFailure != null || _loadOlderError != null) {
      if (!_canRetry) {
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
      }
    } else if (_isPreview) {
      await _retryOpen();
    }
  }

  /// Whether [retry] can help with [error]. False only for the agent failing to answer with no
  /// failed send, and for photos that could not be read, which fail the same way each time:
  /// [retry] then dismisses the error instead, as [clearError] does.
  @Deprecated('Use status: ThinkingStatusError.canRetry.')
  bool get canRetry => _canRetry;

  bool get _canRetry =>
      _sendError is! UnreadablePhotosException && (_sendError != null || _agentFailure == null);

  /// Whether [clearError] clears [error], so a banner can offer to dismiss it: a failed send, the
  /// agent failing to answer, a failed load of older messages, or a failure to open.
  @Deprecated(
    'clearError dismisses a ThinkingStatusError in status, and a SessionConnectionFailed in '
    'connection but in a preview.',
  )
  bool get canClearError =>
      _sendError != null || _agentFailure != null || _loadOlderError != null || _clearsOpenError;

  bool get _clearsOpenError => _state is SessionConnectionFailed && !_isPreview;

  /// Clears a failed send, taking back the question that could not be sent, the agent failing to
  /// answer, a failed load of older messages, and a failure to open, after which the next question
  /// opens the session again. A question whose photos could not be read goes back to the composer
  /// without them.
  void clearError() {
    if (_disposed) return;
    if (_sendError != null) {
      _batchUpdate(() => _setPending(null));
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
  /// the person did in the UI an earlier reply showed, which [text] says in words.
  Future<void> createResponse(
    String text, {
    List<ComposerAttachment> attachments = const [],
    ChatOption? chatOption,
    Map<String, Object?>? uiAction,
    bool isRegenerate = false,
  }) async {
    if (_closed || _disposed || !_acceptsQuestions) return;
    final trimmed = text.trim();
    if (trimmed.isEmpty && attachments.isEmpty && uiAction == null) return;

    await _send(
      AIRequestContext(
        text: text,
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
    if (_closed || _disposed || !_acceptsQuestions) return;
    if (_isPreview) {
      await _performPreviewSend(request);
      return;
    }
    await _performSend(request);
  }

  /// Sends a generated UI [action] as the person's next question: its label, with what they did.
  /// Waits for a session that is still opening, as an attached one is while its history shows.
  Future<void> sendUIAction(AIUIAction action) =>
      createResponse(action.label, uiAction: action.toJson());

  /// Stops the reply in flight and cancels any pending send still awaiting [open].
  Future<void> interrupt() async {
    if (_disposed) return;
    _stops += 1;
    _awaitingReply = false;
    _batchUpdate(() {
      var changed = false;
      if (_setPending(null)) changed = true;
      if (_isPreview) _working = null;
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
      return;
    }
    // Only once the router was told: a reply it keeps writing keeps its stop button.
    _stoppedReplyId = _messages.value
        .where((m) => m.role == MessageRole.assistant && m.isGenerating)
        .lastOrNull
        ?.id;
    _stoppedActivity = true;
    _syncDerivedState();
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
    if (_closed || _disposed || !_acceptsQuestions) return;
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
      _channelSync!.decideTool(toolCallId, allowed: allowed, summary: summary);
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
  /// start a new sign-in.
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
      await createResponse('Please try connecting ${_connectorName(authorization)} again.');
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
    _awaitingReply = true;
    _stoppedReplyId = null;
    _stoppedActivity = false;
    _batchUpdate(() => _setPending(pending));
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
        uiAction: request.uiAction ?? reqOptions?.uiAction,
      );
      if (stops != _stops) {
        await interrupt();
      }
    } on AIConversationCancelledException {
      _awaitingReply = false;
      _batchUpdate(() => _setPending(null));
      _syncDerivedState();
    } on Object catch (error) {
      _awaitingReply = false;
      if (!_closed && !_disposed) {
        _sendError = reportingFailure(error);
        _syncDerivedState();
      }
    }
  }

  Future<void> _performPreviewSend(AIRequestContext request) async {
    _sendError = null;
    _agentFailure = null;
    _loadOlderError = null;
    _lastRequest = request;
    _batchUpdate(() => _setPending(null));

    final stops = _stops;
    final userMsg = AIMessage(
      id: _allocatePreviewId('preview-user'),
      role: MessageRole.user,
      text: request.text,
      attachments: [for (final item in request.attachments) item.toMessageAttachment()],
    );
    _previewMessages.add(userMsg);
    _batchUpdate(() => _setMessages(List<AIMessage>.unmodifiable(_previewMessages)));

    final respond = _previewOnSend;
    if (respond == null) {
      _awaitingReply = false;
      _working = null;
      _syncDerivedState();
      return;
    }

    _awaitingReply = true;
    _working = const ThinkingStatusThinking();
    _syncDerivedState();

    try {
      final replyText = await respond(request.text);
      if (_closed || _disposed || stops != _stops) {
        _awaitingReply = false;
        _working = null;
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
      _working = null;
      _batchUpdate(() => _setMessages(List<AIMessage>.unmodifiable(_previewMessages)));
      _syncDerivedState();
    } on Object catch (error) {
      _awaitingReply = false;
      if (!_closed && !_disposed) {
        _sendError = reportingFailure(error);
        // Shown as waiting to go, as a question that could not be sent is, so that Dismiss takes
        // it back and Retry sends it once.
        _previewMessages.remove(userMsg);
        _batchUpdate(() {
          _setMessages(List<AIMessage>.unmodifiable(_previewMessages));
          _setPending(
            AIPendingMessage(
              id: userMsg.id,
              text: userMsg.text,
              attachments: userMsg.attachments,
              createdAt: DateTime.now(),
            ),
          );
          _working = null;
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
    if (_makesSession) {
      // A session whose socket stopped is carried on, so its conversation stays.
      if ((_current, _agents) case (
        final stopped?,
        final agents?,
      ) when stopped.failure.value != null) {
        return agents.sessions.attach(stopped.id, tools: _tools, start: false);
      }
      return _createSession();
    }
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
    _reopening = _state is SessionConnectionReady || _state is SessionConnectionFailed;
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
        if (previous != null && !identical(previous, session)) {
          _cancelSessionSubscriptions();
          _sessionFailure = null;
        }
        _hold(session);
        if (previous != null && !identical(previous, session)) {
          // Could not finish opening and has stopped since, so another takes its place. One the
          // new session carries on is only detached: ending it would end the new one's too.
          unawaited(
            previous.id == session.id
                ? previous.detach().then<void>((_) {}, onError: (Object _) {})
                : _release(previous),
          );
        }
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
        onAgentState: _onAgentState,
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
          _hold(null);
          await _discardSession(unopened);
        }
        throw const AIConversationCancelledException();
      }
      // A session the controller made itself is let go of, and made again by the next attempt.
      // One from `createSession` stays in hand, and the next attempt opens it again.
      if (_makesSession && unopened != null) {
        _hold(null);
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
    if (_disposed) return;

    // Clear optimistic pending message once the server/channel has echoed a new message.
    var nextPending = _pendingMessage.value;
    if (nextPending != null && _sendError == null && nextMessages.length > _messageCountAtSubmit) {
      nextPending = null;
    }

    if (_stoppedReplyId case final stopped?) {
      final stillWriting = nextMessages.any((m) => m.id == stopped && m.isGenerating);
      final newer = nextMessages.any((m) => m.id != stopped && m.isGenerating);
      if (!stillWriting || newer) _stoppedReplyId = null;
    }

    // Clear awaitingReply once a reply has appeared or settled.
    final last = nextMessages.lastOrNull;
    if (_awaitingReply && last != null && last.role == MessageRole.assistant) {
      if (last.isGenerating || nextMessages.length > _messageCountAtSubmit) {
        _awaitingReply = false;
      }
    }

    _batchUpdate(() {
      var changed = false;
      if (_setMessages(nextMessages)) changed = true;
      if (_set(_hasOlderMessages, hasOlder)) changed = true;
      if (_setPending(nextPending)) changed = true;
      if (_applyDerivedState()) changed = true;
      return changed;
    });
  }

  void _onAgentState(ConversationState? state) {
    if (_disposed) return;
    _working = switch (state) {
      Responding() => const ThinkingStatusThinking(),
      Working(:final skills) => ThinkingStatusThinking(skills: skills, isWorking: true),
      _ => null,
    };
    _syncDerivedState();
  }

  // ignore: deprecated_member_use_from_same_package, kept for [activity].
  void _previewWorkingOn(AIAgentActivity activity) {
    // ignore: deprecated_member_use_from_same_package, kept for [activity].
    if (activity.state == AIAgentActivityState.error) {
      _unanswered = true;
      return;
    }
    _working = ThinkingStatusThinking(
      label: activity.text,
      skills: activity.skills,
      // ignore: deprecated_member_use_from_same_package, kept for [activity].
      isWorking: activity.state == AIAgentActivityState.checkingExternalSources,
    );
  }

  // What [activity] says, from what the agent is doing.
  // ignore: deprecated_member_use_from_same_package, kept for [activity].
  AIAgentActivity? get _deprecatedActivity => _unanswered
      // ignore: deprecated_member_use_from_same_package, kept for [activity].
      ? const AIAgentActivity(state: AIAgentActivityState.error)
      : switch (_working) {
          null => null,
          // ignore: deprecated_member_use_from_same_package, kept for [activity].
          final working => AIAgentActivity(
            state: working.isWorking
                // ignore: deprecated_member_use_from_same_package, kept for [activity].
                ? AIAgentActivityState.checkingExternalSources
                // ignore: deprecated_member_use_from_same_package, kept for [activity].
                : AIAgentActivityState.thinking,
            text: working.label,
            skills: working.skills,
          ),
        };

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
      if (_agentFailure == null && !_stoppedActivity && !_unanswered) return;
      _agentFailure = null;
      _stoppedActivity = false;
      _unanswered = false;
    } else if (const {'llm', 'sts'}.contains(event['context'])) {
      _awaitingReply = false;
      _stoppedActivity = false;
      _unanswered = true;
      final error = event.error;
      _agentFailure = ReportedException(
        code: error?.code ?? '',
        type: error?.type ?? '',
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
    if (request.isRegenerate) return;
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
      _sendError ?? _agentFailure ?? _loadOlderError ?? _openFailure ?? _sessionFailure;

  AgentsException? get _openFailure => _isPreview
      ? _previewError
      : switch (_state) {
          SessionConnectionFailed(:final cause) => cause,
          _ => null,
        };

  ThinkingStatus _computeStatus() {
    final current = _messages.value;
    for (var i = current.length - 1; i >= 0; i--) {
      final m = current[i];
      if (m.role == MessageRole.assistant && m.isGenerating && m.id != _stoppedReplyId) {
        return const ThinkingStatusStreaming();
      }
    }
    if (_working case final working? when !_unanswered && !_stoppedActivity) return working;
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
    if (_set(_activity, _deprecatedActivity)) changed = true;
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

  // An open the controller was closed during stays opening until it settles.
  bool _computeOpening() =>
      _state is SessionConnectionConnecting &&
      _channelSync == null &&
      !(_closed && _opening == null);

  void _syncOpening() => _batchUpdate(() {
    var changed = false;
    final error = _computeError();
    if (_set(_isOpening, _computeOpening())) changed = true;
    if (_set(_error, error)) changed = true;
    if (_set(_isOffline, isOfflineError(error))) changed = true;
    if (_set(_connection, _state)) changed = true;
    return changed;
  });

  void _hold(AgentSession? session) {
    if (identical(_current, session)) return;
    _current = session;
    _batchUpdate(() => true);
  }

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
        if (_setPending(null)) changed = true;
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

  bool _setPending(AIPendingMessage? next) {
    final changed = _set(_pendingMessage, next);
    _set(_hasMessages, _messages.value.isNotEmpty || next != null);
    return changed;
  }

  bool _setMessages(List<AIMessage> next) {
    final changed = _setList(_messages, next);
    _set(_hasMessages, next.isNotEmpty || _pendingMessage.value != null);
    return changed;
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
    _hasMessages.dispose();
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
