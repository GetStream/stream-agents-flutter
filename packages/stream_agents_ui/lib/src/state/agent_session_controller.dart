import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:stream_agents_core/stream_agents_core.dart';

import 'package:stream_agents_ui/src/chat/chat.dart';
import 'agent_session_engine.dart';
import 'agent_session_state.dart';
import 'live_agent_session_engine.dart';
import 'message_composer_controller.dart';
import 'preview_agent_session_engine.dart';
import 'session_connection_state.dart';
import 'thinking_status.dart';

typedef _LifecycleHook = ({Future<void> Function()? onBeforeClose, VoidCallback? onDispose});

/// A conversation with an agent, as the UI shows it and acts on it.
///
/// Its values change as the conversation does: the [messages], what the agent is doing about the
/// latest question ([status]), how far opening the session has got ([connection]) and the tool
/// calls among them. Each can be listened to on its own, and listeners of the controller are told
/// of a change to any of them.
///
/// [createResponse] asks a question, [interrupt] stops the reply, and [retry] and [clearError] act
/// on what failed. The [composer] holds what the person is writing.
///
/// Made with [AgentSessionController.create] for a session the app makes,
/// [AgentSessionController.fromSession] for one it already has, or [AgentSessionController.preview]
/// for previews, demos and tests that touch no network. The app that makes it disposes it.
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
    required Future<AgentSession> Function() createSession,
    bool closeOnDispose = true,
    bool startsImmediately = true,
    MessageComposerController? composer,
    this._onSignIn,
    AgentRequestOptions Function(AIRequestContext request)? requestBuilder,
    this._onRate,
  }) : _ownsComposer = composer == null,
       _state = AgentSessionState(),
       _composer = composer ?? MessageComposerController() {
    _engine = LiveAgentSessionEngine(
      _state,
      createSession: createSession,
      closeOnDispose: closeOnDispose,
      onReturned: _restoreDraft,
      onSignIn: _onSignIn,
      requestBuilder: requestBuilder,
    );
    _start(opensNow: startsImmediately);
  }

  /// Follows [session], which is already open. Opening fails if it has stopped.
  ///
  /// [close] and [dispose] detach it unless [closeOnDispose] is `true`.
  AgentSessionController.fromSession(
    AgentSession session, {
    bool closeOnDispose = false,
    MessageComposerController? composer,
    this._onSignIn,
    AgentRequestOptions Function(AIRequestContext request)? requestBuilder,
    this._onRate,
  }) : _ownsComposer = composer == null,
       _state = AgentSessionState(),
       _composer = composer ?? MessageComposerController() {
    _engine = LiveAgentSessionEngine(
      _state,
      createSession: () async => session,
      closeOnDispose: closeOnDispose,
      onReturned: _restoreDraft,
      onSignIn: _onSignIn,
      requestBuilder: requestBuilder,
      session: session,
    );
    _start(opensNow: true);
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
  }) : _ownsComposer = composer == null,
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
    _start(opensNow: false);
  }

  /// The composer controller associated with this session.
  MessageComposerController get composer => _composer;

  /// The [AgentSession] this controller follows, from when it is made or given, before it is open.
  /// `null` before then and once closed.
  AgentSession? get session => _state.session.value;

  /// The id of the [session]'s user, or `null` while there is no session.
  String? get currentUserId => session?.backend.user?.id;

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
  /// leaves it ready; the session's `isConnected` and `failure` report that. The chat no longer
  /// following the conversation fails it, with the [session] still open, until it follows it again
  /// or [retry], [open] or the next question opens it again.
  ValueListenable<SessionConnectionState> get connection => _state.connection;

  /// Whether a question was sent, even one stopped or taken back since.
  @internal
  bool get hasSent => _state.hasSent;

  /// Whether the open session's socket dropped and is being opened again: not once it stopped for
  /// good ([AgentSession.failure]) or ended, nor for a session opened with no socket.
  ValueListenable<bool> get isReconnecting => _state.isReconnecting;

  /// Whether what failed did so for want of a network: opening the session, a question, older
  /// messages, or the session's socket.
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

  /// Opens the session, or returns the one already open.
  ///
  /// Calls made while it opens share that attempt.
  ///
  /// The returned future fails with [AIConversationCancelledException] once this is closed, and
  /// always for a preview.
  Future<AgentSession> open() => _engine.open();

  /// Tries again on what failed: opening the session or its chat, its socket, a question or older
  /// messages.
  ///
  /// An error trying again cannot help with ([ThinkingStatusError.canRetry] false) is dismissed
  /// instead. A call while a retry runs waits for that retry.
  Future<void> retry() {
    if (_closed || _disposed) return Future<void>.value();
    return _retrying ??= _engine.retry().whenComplete(() => _retrying = null);
  }

  Future<void>? _retrying;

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

    await _engine.send(
      AIRequestContext(
        text: trimmed,
        attachments: List<ComposerAttachment>.unmodifiable(attachments),
        chatOption: chatOption,
        uiAction: uiAction,
        isRegenerate: isRegenerate,
      ),
    );
  }

  /// Stops the reply in flight and cancels any pending send still awaiting [open]. A question it
  /// cancels goes back into the composer if that is empty, also when the session then fails to
  /// open, and [retry] then opens the session again without sending it. One that carried a
  /// `uiAction` or asked for a reply again does not.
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

  var _askingAgainToSignIn = false;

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

  /// Closes the conversation, and ends or detaches the session according to `closeOnDispose`.
  ///
  /// Nothing more of the conversation shows from the call on.
  Future<void> close() {
    // Called again from a listener the close tells, before [_closing] is set.
    if (_closed) return _closing ?? Future<void>.value();
    return _closing = _doClose();
  }

  Future<void>? _closing;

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

  final AgentSessionState _state;
  late final AgentSessionEngine _engine;
  final Future<bool> Function(String url)? _onSignIn;
  final Future<void> Function(AIMessage reply, AIMessageRating? rating)? _onRate;
  final bool _ownsComposer;
  final MessageComposerController _composer;
  final _lifecycleHooks = <_LifecycleHook>[];
  var _closed = false;
  var _disposed = false;

  void _start({required bool opensNow}) {
    _state
      ..addListener(_onStateChanged)
      ..status.addListener(_onStatusChanged);
    // A composer the app uses again may have been left generating by another conversation.
    _onStatusChanged();
    if (opensNow) {
      unawaited(open().then<void>((_) {}, onError: (Object _) {}));
    }
  }

  void _onStateChanged() {
    if (!_disposed) notifyListeners();
  }

  void _onStatusChanged() => _composer.setGenerating(_state.status.value.isBusy);

  void _restoreDraft(AIRequestContext request, {List<ComposerAttachment> without = const []}) {
    if (_disposed || _composer.hasContent) return;
    // The composer can't carry a UI action, so its label alone would send without it.
    if (request.isRegenerate || request.uiAction != null) return;
    _composer.textEditingController.text = request.text;
    _composer.addAttachments([
      for (final attachment in request.attachments)
        if (!without.any((failed) => identical(failed, attachment))) attachment,
    ]);
    if (request.chatOption case final option?) {
      _composer.selectChatOption(option);
    }
  }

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

  // Tool call [id] as the newest message that may ask this user shows it: waiting for them to
  // sign in, or, with [retry], offering to sign in again. `null` when none does.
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
}

/// Internal lifecycle and preview hooks for sibling packages such as `stream_agents_voice`.
@internal
extension AgentSessionControllerInternal on AgentSessionController {
  /// Whether this session controller was created via [AgentSessionController.preview].
  bool get isPreview => _engine is PreviewAgentSessionEngine;

  /// Whether [AgentSessionController.dispose] has already been called.
  bool get isDisposed => _disposed;

  /// Opens the session for a call, which needs its socket and not its chat.
  ///
  /// Returns a session whose chat could not be opened as long as its socket is open.
  Future<AgentSession> openAndMarkUsed() async {
    try {
      final session = await open();
      if (_closed) throw const AIConversationCancelledException();
      return session;
    } on Object {
      // A call needs the session, not the chat that may have failed it.
      if (session case final open? when open.isConnected.value) return open;
      rethrow;
    }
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
