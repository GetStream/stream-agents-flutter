// ignore_for_file: deprecated_member_use_from_same_package, the values of the deprecated getters.
import 'package:flutter/foundation.dart';
import 'package:stream_agents_core/stream_agents_core.dart';

import 'package:stream_agents_ui/src/chat/chat.dart';
import 'agent_session_engine.dart';
import 'agent_session_state.dart';
import 'session_connection_state.dart';
import 'thinking_status.dart';

/// An [AgentSessionEngine] that answers on its own, with no session and no network.
@internal
final class PreviewAgentSessionEngine implements AgentSessionEngine {
  /// Creates a [PreviewAgentSessionEngine] that writes into a seeded state.
  ///
  /// Each question is answered with what `onSend` returns, or not at all when it is `null`, and
  /// each connector sign-in with `onSignIn`.
  ///
  /// The other parameters set the deprecated values of the controller, and go with them in 1.0.0.
  PreviewAgentSessionEngine(
    this._state, {
    this._onSend,
    this._onSignIn,
    bool isConnected = true,
    AgentsException? error,
    AIAgentActivity? activity,
  }) : _isOffline = _state.isOffline.value {
    _seedDeprecated(isConnected: isConnected, error: error, activity: activity);
  }

  final AgentSessionState _state;
  final Future<String> Function(String text)? _onSend;
  final Future<bool> Function(String url)? _onSignIn;

  // Whether the preview was made offline, until a retry.
  bool _isOffline;
  ThinkingStatusThinking? _working;
  ({AIRequestContext question, AgentsException error})? _failed;
  // A reply that comes after another stop or the close is dropped.
  var _stops = 0;
  var _nextId = 0;

  @override
  Future<AgentSession> open() =>
      Future<AgentSession>.error(const AIConversationCancelledException());

  @override
  Future<AgentSession> openSocket() => open();

  @override
  Future<void> send(AIRequestContext question) async {
    _failed = null;
    _state.update(pendingMessage: null);

    final asked = AIMessage(
      id: _newId('preview-user'),
      role: MessageRole.user,
      text: question.text,
      attachments: [for (final item in question.attachments) item.toMessageAttachment()],
    );
    _state.update(hasSent: true, messages: _with(asked));

    final onSend = _onSend;
    _working = onSend == null ? null : const ThinkingStatusThinking();
    _show();
    if (onSend == null) return;

    final stops = _stops;
    try {
      final reply = await onSend(question.text);
      if (stops != _stops) return;
      _state.update(
        messages: _with(
          AIMessage(id: _newId('preview-assistant'), role: MessageRole.assistant, text: reply),
        ),
      );
    } on Object catch (error) {
      if (stops != _stops) return;
      _failed = (question: question, error: reportingFailure(error));
      // Shown as waiting to go, so that Dismiss takes it back and Retry sends it once.
      _state.update(
        messages: List<AIMessage>.unmodifiable([
          for (final message in _state.messages.value)
            if (message.id != asked.id) message,
        ]),
        pendingMessage: AIPendingMessage(
          id: asked.id,
          text: asked.text,
          attachments: asked.attachments,
          createdAt: DateTime.now(),
        ),
      );
    }
    _working = null;
    _show();
  }

  List<AIMessage> _with(AIMessage message) =>
      List<AIMessage>.unmodifiable([..._state.messages.value, message]);

  String _newId(String prefix) {
    late String id;
    do {
      id = '$prefix-${++_nextId}';
    } while (_state.messages.value.any((message) => message.id == id));
    return id;
  }

  @override
  Future<void> interrupt() async {
    _stops += 1;
    _working = null;
    _state.update(pendingMessage: null);
    _show();
  }

  @override
  Future<void> retry() async {
    final failed = _failed;
    if (failed == null) return _showReady();
    if (!canRetry) return clearError();
    await send(failed.question);
  }

  void _showReady() {
    _failed = null;
    _openError = null;
    _isOffline = false;
    // Told also when nothing changed.
    _state.batch(() {
      _state.update(
        status: _status,
        activity: _activity,
        isOpening: false,
        isConnected: true,
        isReconnecting: false,
        error: null,
        isOffline: false,
        connection: const SessionConnectionReady(),
      );
      return true;
    });
  }

  @override
  void clearError() {
    if (_failed != null) _state.update(pendingMessage: null);
    _failed = null;
    _show();
  }

  @override
  Future<void> loadOlderMessages() async {
    // A preview has no older messages.
  }

  @override
  Future<void> decideTool(String toolCallId, {required bool allowed, String summary = ''}) async {
    _state
      ..setApprovalState(
        toolCallId,
        AIToolApprovalSent(
          allowed ? AIToolApprovalDecision.allowed : AIToolApprovalDecision.declined,
        ),
      )
      ..update(
        pendingApprovals: List<ToolApprovalRequest>.unmodifiable([
          for (final request in _state.pendingApprovals.value)
            if (request.id != toolCallId) request,
        ]),
      );
  }

  @override
  Future<void> connectTool(String toolCallId, String url) async {
    final onSignIn = _onSignIn;
    if (onSignIn == null) return;
    _state.setAuthorizationState(toolCallId, const AIToolAuthorizationConnecting());
    try {
      final connected = await onSignIn(url);
      _state.setAuthorizationState(
        toolCallId,
        connected ? const AIToolAuthorizationConnected() : const AIToolAuthorizationIdle(),
      );
    } on Object catch (error) {
      _state.setAuthorizationState(toolCallId, AIToolAuthorizationFailed(error));
    }
  }

  @override
  Future<void> declineToolAuthorization(String toolCallId) async {
    _state.setAuthorizationState(toolCallId, const AIToolAuthorizationDeclined());
  }

  @override
  Future<void> close(Future<void> Function()? beforeRelease) async {
    _stops += 1;
    _working = null;
    if (beforeRelease != null) await beforeRelease();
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

  void _show() {
    final error = _failed?.error ?? _openError;
    _state.update(
      status: _status,
      activity: _activity,
      error: error,
      isOffline: _isOffline || isOfflineError(error),
    );
  }

  ThinkingStatus get _status {
    final isWriting = _state.messages.value.any(
      (message) => message.role == MessageRole.assistant && message.isGenerating,
    );
    if (isWriting) return const ThinkingStatusStreaming();
    if (_working case final working?) return working;
    if (_failed?.error case final error?) {
      return ThinkingStatusError(message: error.message, cause: error, canRetry: canRetry);
    }
    return const ThinkingStatusIdle();
  }

  // The members below, and what is given to [AgentSessionState.update] for them, back only
  // deprecated members of the controller and go with them in 1.0.0.

  AgentsException? _openError;

  void _seedDeprecated({
    required bool isConnected,
    required AgentsException? error,
    required AIAgentActivity? activity,
  }) {
    final connection = _state.connection.value;
    _openError = error ?? (connection is SessionConnectionFailed ? connection.cause : null);
    if (activity != null && activity.state != AIAgentActivityState.error) {
      _working = ThinkingStatusThinking(
        label: activity.text,
        skills: activity.skills,
        isWorking: activity.state == AIAgentActivityState.checkingExternalSources,
      );
    }
    _state.update(
      status: _state.status.value == const ThinkingStatusThinking() ? _working : null,
      activity: activity,
      isOpening: connection is SessionConnectionConnecting,
      isConnected: isConnected,
      error: _openError,
      isOffline: _isOffline || isOfflineError(_openError),
    );
  }

  AIAgentActivity? get _activity => switch (_working) {
    null => null,
    final working => AIAgentActivity(
      state: working.isWorking
          ? AIAgentActivityState.checkingExternalSources
          : AIAgentActivityState.thinking,
      text: working.label,
      skills: working.skills,
    ),
  };

  @override
  Future<void> retryOpen() async => _showReady();

  @override
  bool get canRetry => _failed?.error is! UnreadablePhotosException;

  @override
  bool get canClearError => _failed != null;
}
