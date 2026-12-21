// Sibling Flutter package bridging internal hooks in stream_agents_core.
// ignore_for_file: invalid_use_of_internal_member

import 'dart:async';

import 'package:meta/meta.dart';
import 'package:stream_agents_core/stream_agents_core.dart';

import 'ai_message.dart';
import 'ai_request_options.dart';
import 'channel_message.dart';
import 'chat_channel.dart';
import 'chat_failures.dart';
import 'session_chat.dart';

/// Direct synchronizer between an [AgentSession] (plus its optional Stream Chat [ChatChannel])
/// and reactive [AIMessage] snapshots owned by `AgentSessionController`.
///
/// Folds [LiveUI], upward pagination, live agent activity, and direct tool approval decisions
/// (`shownToolCall` -> `decideShown` / `decide`).
@internal
final class AIChannelSync {
  /// Creates an [AIChannelSync] bound to [session] and optional already-watched [_channel],
  /// which it disposes on [disconnect].
  AIChannelSync(
    this.session,
    this._channel, {
    required this.onMessages,
    required this.onActivity,
    this.onFailure,
  }) {
    _follow();
    _publish();
    _tell();
    _tellFailure(_channel?.failure);
  }

  /// Opens [session]'s Stream Chat channel (unless incognito) and begins syncing immediately.
  static Future<AIChannelSync> open(
    AgentSession session, {
    required void Function(List<AIMessage> messages, bool hasOlderMessages) onMessages,
    required void Function(AIAgentActivity? activity) onActivity,
    void Function(AgentsException? failure)? onFailure,
  }) async {
    if (session.session.conversationId.isEmpty) {
      return AIChannelSync(session, null, onMessages: onMessages, onActivity: onActivity);
    }
    final channel = await session.chat();
    return AIChannelSync(
      session,
      channel,
      onMessages: onMessages,
      onActivity: onActivity,
      onFailure: onFailure,
    );
  }

  /// The session being synchronized.
  final AgentSession session;

  /// Callback invoked with updated messages (oldest first) and pagination availability.
  final void Function(List<AIMessage> messages, bool hasOlderMessages) onMessages;

  /// Callback invoked when the agent's live activity state changes.
  final void Function(AIAgentActivity? activity) onActivity;

  /// Callback invoked with why the channel stopped following the conversation, as when Stream
  /// refused the user's token for good, and with `null` once it follows it again.
  final void Function(AgentsException? failure)? onFailure;

  final ChatChannel? _channel;

  final _liveUI = LiveUI();
  final _kept = Expando<({AIMessage message, Map<String, Object?>? live, int reasoningRevision})>();
  var _keptTurns = <TurnMessage, AIMessage>{};

  final _subscriptions = <StreamSubscription<Object?>>[];
  var _publishScheduled = false;
  var _disconnected = false;
  Completer<void>? _idle;

  AIAgentActivity? _activity;
  var _unanswered = false;

  /// Whether any reply in the channel or incognito turns is currently generating.
  bool get isGenerating {
    final channel = _channel;
    if (channel != null) {
      final messages = channel.state.messages;
      for (var i = messages.length - 1; i >= 0; i--) {
        final message = messages[i];
        if (message.isDeleted || message.isShadowed) continue;
        if (isAssistantStreamMessage(message.custom) && message.custom['generating'] == true) {
          return true;
        }
      }
      return false;
    }
    return session.turnMessages.any((turn) => turn.isGenerating);
  }

  /// Completes once no reply is currently generating, or immediately when disconnected.
  Future<void> whenIdle() {
    if (_disconnected || !isGenerating) return Future<void>.value();
    return (_idle ??= Completer<void>()).future;
  }

  /// Watches the channel again now, when watching it again failed and is still being tried.
  /// Returns whether it is ([ChatChannel.watchAgainNow]).
  bool watchAgainNow() => !_disconnected && (_channel?.watchAgainNow() ?? false);

  /// Loads the next older page of channel messages.
  Future<void> loadOlderMessages() async {
    await _channel?.loadOlderMessages();
  }

  /// Answers a tool call approval from either the agent's channel message
  /// ([SessionChat.shownToolCall]) or [AgentSession.approvals].
  void decideTool(String toolCallId, {required bool allowed, String summary = ''}) {
    final shown = session.shownToolCall(_channel?.state.messages ?? const [], toolCallId);
    if (shown != null) {
      session.decideShown(shown, allowed: allowed, summary: summary);
      return;
    }
    if (!session.approvals.value.any((request) => request.id == toolCallId)) {
      throw ConfigurationException(
        "no reply of the agent's shows tool call $toolCallId waiting for an answer",
      );
    }
    session.decide(toolCallId, allowed: allowed, summary: summary);
  }

  /// Stops watching the channel and session, and disposes the channel.
  void disconnect() {
    if (_disconnected) return;
    _disconnected = true;
    _publishScheduled = false;
    _keptTurns.clear();
    final idle = _idle;
    if (idle != null && !idle.isCompleted) {
      _idle = null;
      idle.complete();
    }
    _channel?.dispose();
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _subscriptions.clear();
  }

  void _follow() {
    if (session.isWatched) {
      _subscriptions
        ..add(session.on(AgentEventKind.error, _onEvent))
        ..add(session.on(AgentEventKind.responding, _onEvent));
    }
    final channel = _channel;
    if (channel != null) {
      channel.changed = () {
        _checkIdle();
        _schedulePublish();
        _tell();
        _tellFailure(channel.failure);
      };
      _subscriptions.add(session.isConnected.stream.listen((_) => _tell()));
    } else {
      _subscriptions
        ..add(session.approvals.stream.listen((_) => _schedulePublish()))
        ..add(
          session.isConnected.stream.listen((_) {
            _checkIdle();
            _schedulePublish();
          }),
        );
    }
    _subscriptions.add(session.conversation.stream.listen(_onConversationChanged));
  }

  // The failure last told, as the channel gave it, to tell another one in its place too.
  Object? _toldFailure;

  void _tellFailure(Object? failure) {
    if (_disconnected || identical(failure, _toldFailure)) return;
    _toldFailure = failure;
    onFailure?.call(failure == null ? null : reportingFailure(failure));
  }

  void _checkIdle() {
    final idle = _idle;
    if (idle != null && !idle.isCompleted && (_disconnected || !isGenerating)) {
      _idle = null;
      idle.complete();
    }
  }

  void _schedulePublish() {
    if (_publishScheduled || _disconnected) return;
    _publishScheduled = true;
    scheduleMicrotask(() {
      if (!_publishScheduled || _disconnected) return;
      _publishScheduled = false;
      _publish();
    });
  }

  void _publish() {
    _publishScheduled = false;
    if (_disconnected) return;
    final channel = _channel;
    if (channel == null) {
      final nextKept = <TurnMessage, AIMessage>{};
      final messages = List<AIMessage>.unmodifiable([
        for (final turn in session.turnMessages)
          nextKept[turn] = _keptTurns[turn] ?? AIMessage.fromTurn(turn),
      ]);
      _keptTurns = nextKept;
      onMessages(messages, false);
      return;
    }
    // A message Stream marks shadowed (its author is shadow banned) is left out as a deleted one
    // is.
    final shown = [
      for (final message in channel.state.messages)
        if (!message.isDeleted && !message.isShadowed) message,
    ];
    final live = _liveUI.overlay([
      for (final message in shown) (id: message.id, custom: message.custom),
    ]);
    final messages = List<AIMessage>.unmodifiable([
      for (final message in shown) _toMessage(message, channel.state.reasoning, live[message.id]),
    ]);
    onMessages(messages, !channel.state.hasLoadedAllPrevious);
  }

  AIMessage _toMessage(
    ChannelMessage message,
    LiveReasoning reasoning,
    Map<String, Object?>? live,
  ) {
    final revision = reasoning.revisionOf(message.id);
    final shown = _kept[message];
    if (shown != null && identical(shown.live, live) && shown.reasoningRevision == revision) {
      return shown.message;
    }
    final fresh = AIMessage.fromMessage(
      message,
      reasoning,
      live: live,
      reasoningRevision: revision,
      agentId: session.session.agentId,
    );
    _kept[message] = (message: fresh, live: live, reasoningRevision: revision);
    return fresh;
  }

  void _onConversationChanged(Conversation conversation) {
    if (_channel == null) _checkIdle();
    if (_channel == null || _liveUI.observe(conversation)) _schedulePublish();
    _tell();
  }

  void _onEvent(AgentEvent event) {
    if (event.kind == AgentEventKind.error && const {'llm', 'sts'}.contains(event['context'])) {
      _unanswered = true;
    } else if (event.kind == AgentEventKind.responding) {
      _unanswered = false;
    } else {
      return;
    }
    _tell();
  }

  void _tell() {
    if (_disconnected) return;
    final activity = _unanswered
        ? const AIAgentActivity(state: AIAgentActivityState.error)
        : _answeredWhileAway
        ? null
        : _activityOf(session.state);
    if (activity == _activity) return;
    _activity = activity;
    onActivity(activity);
  }

  /// Whether the channel's latest message is a finished reply while the session's socket is down.
  ///
  /// The socket is what says the agent is done, so while it is down the session still says it is
  /// answering, though the reply has come in through the channel.
  bool get _answeredWhileAway {
    final channel = _channel;
    if (channel == null || session.isConnected.value) return false;
    final messages = channel.state.messages;
    for (var i = messages.length - 1; i >= 0; i--) {
      final message = messages[i];
      if (message.isDeleted || message.isShadowed) continue;
      return isAssistantStreamMessage(message.custom) && message.custom['generating'] != true;
    }
    return false;
  }

  static AIAgentActivity? _activityOf(ConversationState state) => switch (state) {
    Responding() => const AIAgentActivity(state: AIAgentActivityState.thinking),
    Working(:final skills) => AIAgentActivity(
      state: AIAgentActivityState.checkingExternalSources,
      skills: List.unmodifiable(skills),
    ),
    _ => null,
  };
}
