import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:stream_agents_core/stream_agents_core.dart';

import 'package:stream_agents_ui/src/chat/chat.dart';
import 'agent_session_engine.dart';
import 'agent_session_state.dart';
import 'live_agent_session_engine.dart';
import 'message_composer_controller.dart';
import 'preview_agent_session_engine.dart';
import 'session_connection_state.dart';
import 'thinking_status.dart';
import 'voice_call_record.dart';

typedef _LifecycleHook = ({Future<void> Function()? onBeforeClose, VoidCallback? onDispose});

/// A conversation with an agent, as the UI shows it and acts on it.
///
/// Listen to one value, such as [messages], [status] or [connection], or to this controller for a
/// change to any of them.
///
/// Create one with [AgentSessionController.create] for a session the app makes,
/// [AgentSessionController.fromSession] for one it already has, or [AgentSessionController.preview]
/// for previews, demos and tests. Whoever creates it disposes it.
final class AgentSessionController extends ChangeNotifier {
  /// Opens the session [createSession] makes and follows its conversation.
  ///
  /// [createSession] runs again when that session can't be used: after it threw, or on [retry] once
  /// the session has stopped. To keep the conversation, return a session with the same id, such as
  /// from `agents.sessions.attach(id, start: false)`: `agents.chat` starts an empty one.
  ///
  /// If [startsImmediately] is `false`, the session opens with the first question, a call or
  /// [open]. [close] and [dispose] end the session, or only detach it if [closeOnDispose] is
  /// `false`. Neither deletes it.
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

  /// Follows [session], which the app already has.
  ///
  /// Opening fails if [session] has stopped. [close] and [dispose] detach it, or end it if
  /// [closeOnDispose] is `true`.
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

  /// Shows a conversation without a session or a network, for previews, demos and tests.
  ///
  /// Starts with the values given, and answers questions with [onSend].
  ///
  /// [connection] defaults to ready, unless [isOpening] or [error] says otherwise. The label and
  /// skills of an `activity` go to a [status] that is thinking without its own.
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

  /// The session this controller follows, or `null` before it is created and after [close].
  ///
  /// It may still be opening: see [connection].
  AgentSession? get session => _state.session.value;

  /// The id of the [session]'s user, or `null` without a session.
  String? get currentUserId => session?.backend.user?.id;

  /// Whether a connector sign-in handler was supplied to this controller.
  bool get hasSignInHandler => _onSignIn != null;

  /// Current conversation messages, oldest first.
  ValueListenable<List<AIMessage>> get messages => _state.messages;

  /// Optimistic user message currently being submitted, or `null`.
  ValueListenable<AIPendingMessage?> get pendingMessage => _state.pendingMessage;

  /// Whether the conversation shows a message or a [pendingMessage].
  ValueListenable<bool> get hasMessages => _state.hasMessages;

  /// What the agent is doing about the latest question.
  ///
  /// Also has the error of a question, the answer or older messages that failed.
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

  /// The state of opening the session.
  ///
  /// Fails if the session can't open or its chat is lost. A dropped socket doesn't change it: see
  /// [isReconnecting] and [AgentSession.failure].
  ValueListenable<SessionConnectionState> get connection => _state.connection;

  /// Whether the session's socket dropped and is reconnecting.
  ///
  /// A socket that stopped for good is in [AgentSession.failure] instead.
  ValueListenable<bool> get isReconnecting => _state.isReconnecting;

  /// Whether the device lost its network, or what failed is due to having none.
  ///
  /// Losing the network is noticed once `StreamAgentsFlutter.ensureInitialized()` was called. A
  /// device that starts without one is not offline until something fails.
  ValueListenable<bool> get isOffline => _state.isOffline;

  /// Pending client tool approval requests waiting on the session.
  ValueListenable<List<ToolApprovalRequest>> get pendingApprovals => _state.pendingApprovals;

  /// The tool calls of the answer the agent is working on.
  ///
  /// Has only the unfinished ones once the agent starts to write, and none once the answer is done.
  /// A call in [pendingApprovals] is awaiting approval here.
  ValueListenable<List<AIToolCallPart>> get activeToolCalls => _state.activeToolCalls;

  /// When each tool call of the agent's answers began, by tool call id and this device's clock.
  ValueListenable<Map<String, DateTime>> get toolCallStartTimes => _state.toolCallStartTimes;

  /// The voice calls made from this device with the conversation's `session.voice`, once they are
  /// over, oldest first: a line for each in its messages, such as "Voice chat · 04:32".
  ///
  /// Kept in memory only. A conversation opened again has none, though what was said on its calls
  /// is among its messages. A preview's calls leave none, nor do those of a voice controller the app
  /// made itself.
  ValueListenable<List<VoiceCallRecord>> get voiceCalls => _state.voiceCalls;

  /// Live activity reported by the agent while answering a turn, or `null`.
  @Deprecated('Use status instead: ThinkingStatusThinking carries the label and skills.')
  ValueListenable<AIAgentActivity?> get activity => _state.activity;

  /// The id of the session once it has opened, also after [close].
  @Deprecated('Use session?.id instead.')
  ValueListenable<String?> get activeSessionId => _state.activeSessionId;

  /// Whether [connection] is connecting, until [close].
  @Deprecated('Use connection instead.')
  ValueListenable<bool> get isOpening => _state.isOpening;

  /// Whether the underlying session socket is currently connected.
  @Deprecated('Use session?.isConnected instead.')
  ValueListenable<bool> get isConnected => _state.isConnected;

  /// The failure to show, whatever failed.
  ///
  /// [status], [connection] and [AgentSession.failure] each have their own.
  @Deprecated('Use status, connection or session?.failure instead.')
  ValueListenable<AgentsException?> get error => _state.error;

  /// Whether [close] was called.
  @internal
  bool get isClosed => _closed;

  /// Whether a question can be sent, which it can until [close].
  @Deprecated('No longer needed: a question waits for the session to open.')
  bool get canSend => !_closed;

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
  /// Returns an open session at once even if its chat is lost, and opens the chat again in the
  /// background. Calls made while the session opens share that attempt.
  ///
  /// Throws an [AIConversationCancelledException] after [close], and always for a preview.
  Future<AgentSession> open() => _engine.open();

  /// Tries again on what failed.
  ///
  /// Opens the session or its chat again, sends the question again or loads the older messages
  /// again. An error that trying again can't fix is dismissed: see [ThinkingStatusError.canRetry].
  Future<void> retry() {
    if (_closed || _disposed) return Future<void>.value();
    _placeVoiceCalls();
    return _engine.retry();
  }

  /// Dismisses the error in [status].
  ///
  /// Removes a question that failed to send. If its photos could not be read, the question returns
  /// to the composer without them. A failed [connection] stays until the session opens again.
  void clearError() {
    if (_disposed) return;
    _engine.clearError();
  }

  /// Asks the agent [text], with any [attachments].
  ///
  /// The [reasoningEffort] is how long the model may think first, such as `'high'`. It defaults to
  /// the one of the [chatOption].
  ///
  /// The [uiAction] is what the person did in a reply's UI, such as an [AIUIAction]'s `json`.
  Future<void> createResponse(
    String text, {
    List<ComposerAttachment> attachments = const [],
    ChatOption? chatOption,
    String? reasoningEffort,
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

    _placeVoiceCalls();
    await _engine.send(
      AIRequestContext(
        text: trimmed,
        attachments: List<ComposerAttachment>.unmodifiable(attachments),
        chatOption: chatOption,
        reasoningEffort: reasoningEffort ?? chatOption?.reasoningEffort,
        uiAction: uiAction,
        isRegenerate: isRegenerate,
      ),
    );
  }

  /// Stops the reply, or takes back a question that was not sent yet.
  ///
  /// The question returns to the composer if that is empty, unless it has a `uiAction` or asks for
  /// a reply again.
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
  ///
  /// Does nothing while an answer is on its way, or once it was sent ([approvalStateOf]).
  Future<void> decideTool(String toolCallId, {required bool allowed, String summary = ''}) async {
    if (_closed || _disposed) return;
    if (approvalStateOf(toolCallId) case AIToolApprovalSending() || AIToolApprovalSent()) return;
    await _engine.decideTool(toolCallId, allowed: allowed, summary: summary);
  }

  /// Opens [url], the sign-in page for [toolCallId], with `onSignIn`.
  ///
  /// Does nothing while the sign-in is under way, or once the person signed in or declined
  /// ([authorizationStateOf]). Fails the sign-in without an `onSignIn`, or when the newest message
  /// that may ask this user ([AIMessage.canAsk]) doesn't show it waiting for a sign-in at [url].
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

  /// Declines the sign-in requested by the tool call with the given [toolCallId].
  ///
  /// Does nothing while the sign-in is under way, or once the person signed in or declined
  /// ([authorizationStateOf]).
  Future<void> declineToolAuthorization(String toolCallId) async {
    if (_closed || _disposed) return;
    if (_isSignInAnswered(toolCallId)) return;
    if (_shownAuthorizationCall(toolCallId, retry: false) == null) {
      _setToolAuthorizationState(
        toolCallId,
        AIToolAuthorizationFailed(_authorizationNotShown(toolCallId)),
      );
      return;
    }
    await _engine.declineToolAuthorization(toolCallId);
  }

  /// Closes the conversation, and ends or detaches the session as `closeOnDispose` says.
  ///
  /// The conversation stops changing at once, but for the line of a voice call this hangs up.
  Future<void> close() => _closing ?? _startClosing();

  // Sets [_closing] first, as a listener told of the close may call [close].
  Future<void> _startClosing({List<_LifecycleHook> extraHooks = const []}) {
    final closing = Completer<void>();
    _closing = closing.future;
    closing.complete(_doClose(extraHooks: extraHooks));
    return closing.future;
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
    // Disposing the state from a listener throws in debug builds, but the session must still go.
    try {
      _state
        ..update(session: null)
        ..dispose();
    } finally {
      if (!_closed) {
        unawaited(_startClosing(extraHooks: hooks));
      }
      super.dispose();
    }
  }

  /// Opens the session again after a failure, which shows in [error] if it fails again.
  @Deprecated('Use retry instead.')
  Future<void> retryOpen() async {
    if (_closed || _disposed) return;
    if (_engine case final PreviewAgentSessionEngine preview) return preview.showReady();
    try {
      await open();
    } on Object {
      // Shown in [connection].
    }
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
  var _knownMessages = const <AIMessage>[];
  var _closed = false;
  var _disposed = false;

  void _start({required bool opensNow}) {
    _state
      ..addListener(_onStateChanged)
      ..status.addListener(_onStatusChanged)
      ..messages.addListener(_onMessagesChanged);
    _knownMessages = _state.messages.value;
    // Another conversation may have left the app's composer generating.
    _onStatusChanged();
    if (opensNow) {
      unawaited(open().then<void>((_) {}, onError: (Object _) {}));
    }
  }

  // How long after a call its last words can arrive: the router writes them from a queue, each
  // within 10 s.
  static const _lastWordsLimit = Duration(seconds: 30);

  void _onMessagesChanged() {
    final messages = _state.messages.value;
    if (messages.isEmpty) return;
    final known = _knownMessages;
    _knownMessages = messages;
    final call = _state.voiceCalls.value.lastOrNull;
    if (call == null || call.after != null) return;
    if (clock.now().difference(call.endedAt) < _lastWordsLimit) return;
    // The latest one changes too when a message is deleted.
    if (known.any((message) => message.id == messages.last.id)) return;
    final ids = {for (final message in messages) message.id};
    final left = [...known.where((message) => ids.contains(message.id))];
    // With none left, they were deleted, unless they are among the older ones not loaded any more.
    final isUnloaded = left.isEmpty && _state.hasOlderMessages.value;
    _placeVoiceCalls(messages: isUnloaded ? known : left, isAskedHere: false);
  }

  /// Settles where the last call shows, after [messages] and before something new is said. Without
  /// [isAskedHere], such as on another call, the agent can speak first.
  void _placeVoiceCalls({List<AIMessage>? messages, bool isAskedHere = true}) {
    final calls = _state.voiceCalls.value;
    if (calls.every((call) => call.after != null)) return;
    messages ??= _state.messages.value;
    final question = messages.where((message) => message.role == MessageRole.user).lastOrNull;
    final after = VoiceCallAnchor(
      questionId: question?.id,
      messageId: !isAskedHere || question == null ? messages.lastOrNull?.id : null,
    );
    _state.update(
      voiceCalls: List<VoiceCallRecord>.unmodifiable([
        for (final call in calls)
          if (call.after == null) call.placedAfter(after) else call,
      ]),
    );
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
    if (_isSignInAnswered(toolCallId)) return;
    if (_onSignIn == null) {
      reportPartIssue(
        () => "Tool call $toolCallId can't sign in: give the AgentSessionController an onSignIn.",
      );
      _setToolAuthorizationState(toolCallId, const AIToolAuthorizationFailed(_noSignInHandler));
      return;
    }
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

  // Whether the person's answer to the sign-in of the call [id] is on its way or given.
  bool _isSignInAnswered(String id) => switch (authorizationStateOf(id)) {
    AIToolAuthorizationIdle() || AIToolAuthorizationFailed() => false,
    AIToolAuthorizationConnecting() ||
    AIToolAuthorizationConnected() ||
    AIToolAuthorizationDeclining() ||
    AIToolAuthorizationDeclined() => true,
  };

  void _setToolAuthorizationState(String toolCallId, AIToolAuthorizationState state) =>
      _state.batch(() => _state.setAuthorizationState(toolCallId, state));

  // The call [id] in the newest message that may ask this user to sign in, or with [retry] to sign
  // in again.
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

  static const _noSignInHandler = ConfigurationException(
    'no onSignIn was given to the AgentSessionController to sign in with',
  );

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

  /// Opens the session for a call, as [AgentSessionController.open] does.
  Future<AgentSession> openAndMarkUsed() async {
    _placeVoiceCalls(isAskedHere: false);
    final session = await _engine.open();
    if (_closed) throw const AIConversationCancelledException();
    return session;
  }

  /// Adds a voice call made from this device to [AgentSessionController.voiceCalls], once it is
  /// over.
  void voiceCallOver(VoiceCallOutcome outcome, Duration? duration) {
    // A screen that hangs up as it is disposed does so while the widget tree is locked.
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => voiceCallOver(outcome, duration));
      return;
    }
    _placeVoiceCalls(isAskedHere: false);
    final calls = _state.voiceCalls.value;
    final endedAt = clock.now();
    _state.update(
      voiceCalls: List<VoiceCallRecord>.unmodifiable([
        ...calls,
        VoiceCallRecord(
          id: 'voice-call-${calls.length}-${endedAt.millisecondsSinceEpoch}',
          outcome: outcome,
          duration: duration,
          endedAt: endedAt,
        ),
      ]),
    );
  }

  /// Registers optional [onBeforeClose] and [onDispose] hooks on this session controller.
  ///
  /// [onBeforeClose] must not wait for [AgentSessionController.close], which waits for it.
  VoidCallback attachLifecycleHooks({
    Future<void> Function()? onBeforeClose,
    VoidCallback? onDispose,
  }) {
    final hook = (onBeforeClose: onBeforeClose, onDispose: onDispose);
    _lifecycleHooks.add(hook);
    return () => _lifecycleHooks.remove(hook);
  }
}
