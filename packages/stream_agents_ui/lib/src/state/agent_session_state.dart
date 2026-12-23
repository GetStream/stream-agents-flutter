// ignore_for_file: deprecated_member_use_from_same_package, the values of the deprecated getters.
import 'package:flutter/foundation.dart';
import 'package:stream_agents_core/stream_agents_core.dart';

import 'package:stream_agents_ui/src/chat/chat.dart';
import 'session_connection_state.dart';
import 'thinking_status.dart';
import 'thinking_status_notifier.dart';

/// The values an `AgentSessionController` publishes, each to listen to on its own.
///
/// They change only through [update] and the setters for one tool call or reply. Listeners of this
/// are told once for each of those that changed something, after the listeners of the values, or
/// once for all those made in a [batch].
///
/// The controller that makes it disposes it.
@internal
final class AgentSessionState extends ChangeNotifier {
  /// Creates an [AgentSessionState] of an empty conversation with nothing open.
  AgentSessionState();

  /// Creates an [AgentSessionState] that starts with the values of a preview.
  AgentSessionState.seeded({
    required List<AIMessage> messages,
    required SessionConnectionState connection,
    required ThinkingStatus status,
    required List<AIToolCallPart> activeToolCalls,
    required List<ToolApprovalRequest> pendingApprovals,
    required bool isReconnecting,
    required bool isOffline,
  }) {
    update(
      messages: List<AIMessage>.unmodifiable(messages),
      connection: connection,
      status: status,
      activeToolCalls: List<AIToolCallPart>.unmodifiable(activeToolCalls),
      toolCallStartTimes: Map<String, DateTime>.unmodifiable({
        for (final call in activeToolCalls) call.id: ?call.startedAt,
      }),
      pendingApprovals: List<ToolApprovalRequest>.unmodifiable(pendingApprovals),
      isReconnecting: isReconnecting,
      isOffline: isOffline,
    );
  }

  /// The conversation's messages, oldest first.
  ValueListenable<List<AIMessage>> get messages => _messages;
  final _messages = ValueNotifier<List<AIMessage>>(const []);

  /// The question waiting to show in the conversation, or `null`.
  ValueListenable<AIPendingMessage?> get pendingMessage => _pendingMessage;
  final _pendingMessage = ValueNotifier<AIPendingMessage?>(null);

  /// Whether there is a message or a pending question.
  ValueListenable<bool> get hasMessages => _hasMessages;
  final _hasMessages = ValueNotifier<bool>(false);

  /// What the agent is doing about the latest question.
  ValueListenable<ThinkingStatus> get status => _status;
  final _status = ThinkingStatusNotifier();

  /// How far opening the session has got.
  ValueListenable<SessionConnectionState> get connection => _connection;
  final _connection = ValueNotifier<SessionConnectionState>(const SessionConnectionIdle());

  /// The session followed, from when it is made or given until closed, or `null`.
  ValueListenable<AgentSession?> get session => _session;
  final _session = ValueNotifier<AgentSession?>(null);

  /// Whether there are messages before the oldest one loaded.
  ValueListenable<bool> get hasOlderMessages => _hasOlderMessages;
  final _hasOlderMessages = ValueNotifier<bool>(false);

  /// Whether older messages are being loaded.
  ValueListenable<bool> get isLoadingOlderMessages => _isLoadingOlderMessages;
  final _isLoadingOlderMessages = ValueNotifier<bool>(false);

  /// Whether the open session's socket dropped and is being opened again.
  ValueListenable<bool> get isReconnecting => _isReconnecting;
  final _isReconnecting = ValueNotifier<bool>(false);

  /// Whether what failed did so for want of a network.
  ValueListenable<bool> get isOffline => _isOffline;
  final _isOffline = ValueNotifier<bool>(false);

  /// Why the conversation's channel stopped following it, or `null`.
  ValueListenable<AgentsException?> get channelFailure => _channelFailure;
  final _channelFailure = ValueNotifier<AgentsException?>(null);

  /// The tool calls the session holds for the person's approval.
  ValueListenable<List<ToolApprovalRequest>> get pendingApprovals => _pendingApprovals;
  final _pendingApprovals = ValueNotifier<List<ToolApprovalRequest>>(const []);

  /// The tool calls of the answer the agent is working on.
  ValueListenable<List<AIToolCallPart>> get activeToolCalls => _activeToolCalls;
  final _activeToolCalls = ValueNotifier<List<AIToolCallPart>>(const []);

  /// The times the agent's tool calls began, by tool call id.
  ValueListenable<Map<String, DateTime>> get toolCallStartTimes => _toolCallStartTimes;
  final _toolCallStartTimes = ValueNotifier<Map<String, DateTime>>(const {});

  /// The ratings given to replies, by message id.
  ValueListenable<Map<String, AIMessageRating>> get ratings => _ratings;
  final _ratings = ValueNotifier<Map<String, AIMessageRating>>(const {});

  /// The progress of the answers to tool approvals, by tool call id.
  ValueListenable<Map<String, AIToolApprovalState>> get toolApprovalStates => _toolApprovalStates;
  final _toolApprovalStates = ValueNotifier<Map<String, AIToolApprovalState>>(const {});

  /// The progress of the connector sign-ins, by tool call id.
  ValueListenable<Map<String, AIToolAuthorizationState>> get toolAuthorizationStates =>
      _toolAuthorizationStates;
  final _toolAuthorizationStates = ValueNotifier<Map<String, AIToolAuthorizationState>>(const {});

  /// Whether a question was sent, even one stopped or taken back since.
  bool get hasSent => _hasSent;
  var _hasSent = false;

  /// Whether [dispose] was called, after which nothing changes.
  bool get isDisposed => _isDisposed;
  var _isDisposed = false;

  // The values below, and their parameters of [update], back only deprecated getters of the
  // controller and go with them in 1.0.0.

  /// The id of the session once it is open, kept after it is closed.
  ValueListenable<String?> get activeSessionId => _activeSessionId;
  final _activeSessionId = ValueNotifier<String?>(null);

  /// Whether the session is being opened.
  ValueListenable<bool> get isOpening => _isOpening;
  final _isOpening = ValueNotifier<bool>(false);

  /// The activity the agent reports while it answers, or `null`.
  ValueListenable<AIAgentActivity?> get activity => _activity;
  final _activity = ValueNotifier<AIAgentActivity?>(null);

  /// Whether the session's socket is connected.
  ValueListenable<bool> get isConnected => _isConnected;
  final _isConnected = ValueNotifier<bool>(false);

  /// The error shown for whatever failed, or `null`.
  ValueListenable<AgentsException?> get error => _error;
  final _error = ValueNotifier<AgentsException?>(null);

  // Stands for a nullable value [update] was not given.
  static const _keep = Object();

  var _isBatching = false;

  /// Tells listeners once for all that [mutate] updates, if it returns `true`.
  ///
  /// Does nothing once disposed.
  void batch(bool Function() mutate) {
    if (_isDisposed) return;
    final wasBatching = _isBatching;
    _isBatching = true;
    final bool changed;
    try {
      changed = mutate();
    } finally {
      _isBatching = wasBatching;
    }
    if (changed && !_isDisposed) notifyListeners();
  }

  /// Sets the values given, and returns whether any of them changed.
  ///
  /// Each value that changed tells its listeners in turn, [connection] last, so what listens to it
  /// reads the others already up to date. [hasMessages] follows [messages] and [pendingMessage].
  ///
  /// Does nothing once disposed.
  bool update({
    Object? session = _keep,
    bool? hasSent,
    List<AIMessage>? messages,
    bool? hasOlderMessages,
    bool? isLoadingOlderMessages,
    Object? pendingMessage = _keep,
    ThinkingStatus? status,
    bool? isReconnecting,
    bool? isOffline,
    Object? channelFailure = _keep,
    List<ToolApprovalRequest>? pendingApprovals,
    List<AIToolCallPart>? activeToolCalls,
    Map<String, DateTime>? toolCallStartTimes,
    SessionConnectionState? connection,
    Object? activeSessionId = _keep,
    Object? activity = _keep,
    bool? isOpening,
    bool? isConnected,
    Object? error = _keep,
  }) {
    if (_isDisposed) return false;
    var changed = false;
    if (!identical(session, _keep)) changed |= _set(_session, session as AgentSession?);
    if (hasSent != null && hasSent != _hasSent) {
      _hasSent = hasSent;
      changed = true;
    }
    if (!identical(activeSessionId, _keep)) {
      changed |= _set(_activeSessionId, activeSessionId as String?);
    }
    if (messages != null) {
      changed |= _setList(_messages, messages);
      _syncHasMessages();
    }
    if (hasOlderMessages != null) changed |= _set(_hasOlderMessages, hasOlderMessages);
    if (isLoadingOlderMessages != null) {
      changed |= _set(_isLoadingOlderMessages, isLoadingOlderMessages);
    }
    if (!identical(pendingMessage, _keep)) {
      changed |= _set(_pendingMessage, pendingMessage as AIPendingMessage?);
      _syncHasMessages();
    }
    if (!identical(activity, _keep)) changed |= _set(_activity, activity as AIAgentActivity?);
    if (status != null && !_isDisposed) changed |= _status.update(status);
    if (isOpening != null) changed |= _set(_isOpening, isOpening);
    if (isConnected != null) changed |= _set(_isConnected, isConnected);
    if (isReconnecting != null) changed |= _set(_isReconnecting, isReconnecting);
    if (!identical(error, _keep)) changed |= _set(_error, error as AgentsException?);
    if (isOffline != null) changed |= _set(_isOffline, isOffline);
    if (!identical(channelFailure, _keep)) {
      changed |= _set(_channelFailure, channelFailure as AgentsException?);
    }
    if (pendingApprovals != null) changed |= _setList(_pendingApprovals, pendingApprovals);
    if (activeToolCalls != null) changed |= _setList(_activeToolCalls, activeToolCalls);
    if (toolCallStartTimes != null) changed |= _setMap(_toolCallStartTimes, toolCallStartTimes);
    if (connection != null) changed |= _set(_connection, connection);
    return _tell(changed);
  }

  void _syncHasMessages() =>
      _set(_hasMessages, _messages.value.isNotEmpty || _pendingMessage.value != null);

  /// Sets the progress of answering the approval of the call [toolCallId], and returns whether it
  /// changed.
  bool setApprovalState(String toolCallId, AIToolApprovalState state) =>
      _tell(_setEntry(_toolApprovalStates, toolCallId, state));

  /// Sets the progress of the sign-in of the call [toolCallId], and returns whether it changed.
  bool setAuthorizationState(String toolCallId, AIToolAuthorizationState state) =>
      _tell(_setEntry(_toolAuthorizationStates, toolCallId, state));

  /// Sets the [rating] of the reply [messageId], or removes it when `null`, and returns whether it
  /// changed.
  bool setRating(String messageId, AIMessageRating? rating) =>
      _tell(_setEntry(_ratings, messageId, rating));

  @override
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _messages.dispose();
    _pendingMessage.dispose();
    _hasMessages.dispose();
    _status.dispose();
    _connection.dispose();
    _session.dispose();
    _hasOlderMessages.dispose();
    _isLoadingOlderMessages.dispose();
    _isReconnecting.dispose();
    _isOffline.dispose();
    _channelFailure.dispose();
    _pendingApprovals.dispose();
    _activeToolCalls.dispose();
    _toolCallStartTimes.dispose();
    _ratings.dispose();
    _toolApprovalStates.dispose();
    _toolAuthorizationStates.dispose();
    _activeSessionId.dispose();
    _isOpening.dispose();
    _activity.dispose();
    _isConnected.dispose();
    _error.dispose();
    super.dispose();
  }

  bool _tell(bool changed) {
    if (changed && !_isBatching && !_isDisposed) notifyListeners();
    return changed;
  }

  // A listener told of one value may dispose this before the next is set.
  bool _set<T>(ValueNotifier<T> notifier, T next) {
    if (_isDisposed || notifier.value == next) return false;
    notifier.value = next;
    return true;
  }

  bool _setList<T>(ValueNotifier<List<T>> notifier, List<T> next) {
    if (_isDisposed || listEquals(notifier.value, next)) return false;
    notifier.value = next;
    return true;
  }

  bool _setMap<K, V>(ValueNotifier<Map<K, V>> notifier, Map<K, V> next) {
    if (_isDisposed || mapEquals(notifier.value, next)) return false;
    notifier.value = next;
    return true;
  }

  bool _setEntry<V extends Object>(ValueNotifier<Map<String, V>> notifier, String id, V? value) {
    final next = Map<String, V>.of(notifier.value);
    if (value == null) {
      next.remove(id);
    } else {
      next[id] = value;
    }
    return _setMap(notifier, Map<String, V>.unmodifiable(next));
  }
}
