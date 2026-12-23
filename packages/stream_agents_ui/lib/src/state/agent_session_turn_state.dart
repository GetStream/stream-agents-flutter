import 'package:flutter/foundation.dart';
import 'package:stream_agents_core/stream_agents_core.dart';

import 'package:stream_agents_ui/src/chat/chat.dart';
import 'thinking_status.dart';

/// The state of the latest question to the agent, its answer and what failed.
///
/// It is immutable: each transition returns the next state.
@internal
@immutable
final class AgentSessionTurnState {
  /// Creates an [AgentSessionTurnState] with nothing asked.
  const AgentSessionTurnState()
    : lastRequest = null,
      pending = null,
      _known = const {},
      _isPosted = false,
      _sawActive = false,
      _awaitingReply = false,
      sendError = null,
      unreadablePhotos = const [],
      agentFailure = null,
      loadOlderError = null,
      agentState = null,
      _isStopped = false,
      _stoppedReplyId = null;

  const AgentSessionTurnState._({
    required this.lastRequest,
    required this.pending,
    required this._known,
    required this._isPosted,
    required this._sawActive,
    required this._awaitingReply,
    required this.sendError,
    required this.unreadablePhotos,
    required this.agentFailure,
    required this.loadOlderError,
    required this.agentState,
    required this._isStopped,
    required this._stoppedReplyId,
  });

  /// The latest question, also once it was answered, stopped or taken back.
  final AIRequestContext? lastRequest;

  /// The question until the conversation shows it, or while it could not be sent.
  final AIPendingMessage? pending;

  /// The error that kept the question from being sent.
  final AgentsException? sendError;

  /// The photos of the question that could not be read.
  final List<ComposerAttachment> unreadablePhotos;

  /// The error the agent reported failing to answer.
  final AgentsException? agentFailure;

  /// The error loading older messages ran into.
  final AgentsException? loadOlderError;

  /// The state the agent last reported, or `null` if unknown.
  final ConversationState? agentState;

  // The ids of the messages there when the question was posted. The newest message is the question,
  // or its reply, only if it isn't among them.
  final Set<String> _known;

  // Whether the question no longer waits for the session or its photos.
  final bool _isPosted;

  // Whether the agent worked on it since. The wait for a reply ends once it stops.
  final bool _sawActive;

  // Whether a question was asked and its reply has not begun showing.
  final bool _awaitingReply;

  // Whether the answer was stopped. The agent counts as idle until it answers again.
  final bool _isStopped;

  // The stopped reply, which no longer counts as being written.
  final String? _stoppedReplyId;

  /// The question to send again on Retry, or `null`.
  ///
  /// Unreadable photos would fail the same way again, so their question is not one.
  AIRequestContext? get unsent =>
      sendError == null || sendError is UnreadablePhotosException ? null : lastRequest;

  /// Returns what the agent is doing about the latest question, in a conversation of [messages].
  ThinkingStatus status(List<AIMessage> messages) {
    if (messages.any((message) => _isWriting(message) && message.id != _stoppedReplyId)) {
      return const ThinkingStatusStreaming();
    }
    if (!_isStopped) {
      switch (agentState) {
        case Responding():
          return const ThinkingStatusThinking();
        case Working(:final skills):
          return ThinkingStatusThinking(skills: skills, isWorking: true);
        case Idle() || Listening() || Ended() || null:
          break;
      }
    }
    if (_awaitingReply) return const ThinkingStatusThinking();
    if (sendError case final error?) {
      return ThinkingStatusError(
        message: error.message,
        cause: error,
        canRetry: error is! UnreadablePhotosException,
      );
    }
    if (agentFailure case final failure?) {
      return ThinkingStatusError(message: failure.message, cause: failure, canRetry: false);
    }
    if (loadOlderError case final error?) {
      return ThinkingStatusError(message: error.message, cause: error);
    }
    return const ThinkingStatusIdle();
  }

  /// Asks [question], shown as [pending] until the conversation shows it.
  ///
  /// Clears what failed or was stopped before.
  AgentSessionTurnState asked(
    AIRequestContext question, {
    required AIPendingMessage pending,
    required List<AIMessage> messages,
  }) {
    return AgentSessionTurnState._(
      lastRequest: question,
      pending: pending,
      known: _idsOf(messages),
      isPosted: false,
      sawActive: false,
      awaitingReply: true,
      sendError: null,
      unreadablePhotos: const [],
      agentFailure: null,
      loadOlderError: null,
      agentState: agentState,
      isStopped: false,
      stoppedReplyId: null,
    );
  }

  /// Marks the question as on its way to the agent.
  ///
  /// Messages received before are history. A newer one from here on is the question or its reply.
  AgentSessionTurnState posted() {
    return AgentSessionTurnState._(
      lastRequest: lastRequest,
      pending: pending,
      known: _known,
      isPosted: true,
      sawActive: false,
      awaitingReply: _awaitingReply,
      sendError: sendError,
      unreadablePhotos: unreadablePhotos,
      agentFailure: agentFailure,
      loadOlderError: loadOlderError,
      agentState: agentState,
      isStopped: _isStopped,
      stoppedReplyId: _stoppedReplyId,
    );
  }

  /// Takes in the conversation's [messages], oldest first.
  ///
  /// A question that failed to send stays in [pending] whatever arrives.
  AgentSessionTurnState received(List<AIMessage> messages) {
    final last = messages.lastOrNull;
    final known = _isPosted ? _known : _idsOf(messages);
    final hasNewer = last != null && !known.contains(last.id);
    final hasReply = hasNewer && last.role == MessageRole.assistant;
    return AgentSessionTurnState._(
      lastRequest: lastRequest,
      pending: hasNewer && sendError == null ? null : pending,
      known: known,
      isPosted: _isPosted,
      sawActive: _sawActive,
      awaitingReply: _awaitingReply && !hasReply,
      sendError: sendError,
      unreadablePhotos: unreadablePhotos,
      agentFailure: agentFailure,
      loadOlderError: loadOlderError,
      agentState: agentState,
      isStopped: _isStopped,
      stoppedReplyId: _isStoppedReplyWritten(messages) ? _stoppedReplyId : null,
    );
  }

  bool _isStoppedReplyWritten(List<AIMessage> messages) {
    final written = messages.where((message) => message.isGenerating);
    return written.isNotEmpty && written.every((message) => message.id == _stoppedReplyId);
  }

  /// Takes in what the agent is doing, or `null` if unknown.
  ///
  /// The wait for a reply ends when the agent stops working on it.
  AgentSessionTurnState changed(ConversationState? agentState) {
    final isActive = agentState is Responding || agentState is Working;
    // An unknown state may only mean that the socket is down.
    final wentQuiet = !isActive && agentState != null && _sawActive && _isPosted;
    return AgentSessionTurnState._(
      lastRequest: lastRequest,
      pending: pending,
      known: _known,
      isPosted: _isPosted,
      sawActive: isActive || (_sawActive && !wentQuiet),
      awaitingReply: _awaitingReply && !wentQuiet,
      sendError: sendError,
      unreadablePhotos: unreadablePhotos,
      agentFailure: agentFailure,
      loadOlderError: loadOlderError,
      agentState: agentState,
      isStopped: _isStopped,
      stoppedReplyId: _stoppedReplyId,
    );
  }

  /// Records [error], which kept the question shown as [pending] from being sent.
  AgentSessionTurnState sendFailed(AgentsException error, {required AIPendingMessage pending}) {
    return AgentSessionTurnState._(
      lastRequest: lastRequest,
      pending: pending,
      known: _known,
      isPosted: _isPosted,
      sawActive: _sawActive,
      awaitingReply: false,
      sendError: error,
      unreadablePhotos: unreadablePhotos,
      agentFailure: agentFailure,
      loadOlderError: loadOlderError,
      agentState: agentState,
      isStopped: _isStopped,
      stoppedReplyId: _stoppedReplyId,
    );
  }

  /// Records [error], naming the [photos] of the question that could not be read.
  AgentSessionTurnState photosUnreadable(List<ComposerAttachment> photos, AgentsException error) {
    return AgentSessionTurnState._(
      lastRequest: lastRequest,
      pending: pending,
      known: _known,
      isPosted: _isPosted,
      sawActive: _sawActive,
      awaitingReply: false,
      sendError: error,
      unreadablePhotos: photos,
      agentFailure: agentFailure,
      loadOlderError: loadOlderError,
      agentState: agentState,
      isStopped: _isStopped,
      stoppedReplyId: _stoppedReplyId,
    );
  }

  /// Stops waiting for a reply, and takes back a question still waiting to show.
  AgentSessionTurnState stopped() {
    return AgentSessionTurnState._(
      lastRequest: lastRequest,
      pending: null,
      known: _known,
      isPosted: _isPosted,
      sawActive: _sawActive,
      awaitingReply: false,
      sendError: sendError,
      unreadablePhotos: unreadablePhotos,
      agentFailure: agentFailure,
      loadOlderError: loadOlderError,
      agentState: agentState,
      isStopped: _isStopped,
      stoppedReplyId: _stoppedReplyId,
    );
  }

  /// Counts the agent, and the reply it writes in [messages], as stopped.
  ///
  /// Only once the router was told: otherwise it keeps writing, and the stop button stays.
  AgentSessionTurnState routerStopped(List<AIMessage> messages) {
    return AgentSessionTurnState._(
      lastRequest: lastRequest,
      pending: pending,
      known: _known,
      isPosted: _isPosted,
      sawActive: _sawActive,
      awaitingReply: _awaitingReply,
      sendError: sendError,
      unreadablePhotos: unreadablePhotos,
      agentFailure: agentFailure,
      loadOlderError: loadOlderError,
      agentState: agentState,
      isStopped: true,
      stoppedReplyId: messages.where(_isWriting).lastOrNull?.id,
    );
  }

  /// Marks the agent as answering again, which clears its failure and the stop.
  AgentSessionTurnState responding() {
    return AgentSessionTurnState._(
      lastRequest: lastRequest,
      pending: pending,
      known: _known,
      isPosted: _isPosted,
      sawActive: _sawActive,
      awaitingReply: _awaitingReply,
      sendError: sendError,
      unreadablePhotos: unreadablePhotos,
      agentFailure: null,
      loadOlderError: loadOlderError,
      agentState: agentState,
      isStopped: false,
      stoppedReplyId: _stoppedReplyId,
    );
  }

  /// Records [failure], which the agent reported in place of an answer.
  AgentSessionTurnState couldNotAnswer(ReportedException failure) {
    return AgentSessionTurnState._(
      lastRequest: lastRequest,
      pending: pending,
      known: _known,
      isPosted: _isPosted,
      sawActive: _sawActive,
      awaitingReply: false,
      sendError: sendError,
      unreadablePhotos: unreadablePhotos,
      agentFailure: failure,
      loadOlderError: loadOlderError,
      agentState: agentState,
      isStopped: false,
      stoppedReplyId: _stoppedReplyId,
    );
  }

  /// Records [error], which kept older messages from loading.
  AgentSessionTurnState loadOlderFailed(AgentsException error) {
    return AgentSessionTurnState._(
      lastRequest: lastRequest,
      pending: pending,
      known: _known,
      isPosted: _isPosted,
      sawActive: _sawActive,
      awaitingReply: _awaitingReply,
      sendError: sendError,
      unreadablePhotos: unreadablePhotos,
      agentFailure: agentFailure,
      loadOlderError: error,
      agentState: agentState,
      isStopped: _isStopped,
      stoppedReplyId: _stoppedReplyId,
    );
  }

  /// Clears [loadOlderError].
  AgentSessionTurnState loadOlderSucceeded() {
    return AgentSessionTurnState._(
      lastRequest: lastRequest,
      pending: pending,
      known: _known,
      isPosted: _isPosted,
      sawActive: _sawActive,
      awaitingReply: _awaitingReply,
      sendError: sendError,
      unreadablePhotos: unreadablePhotos,
      agentFailure: agentFailure,
      loadOlderError: null,
      agentState: agentState,
      isStopped: _isStopped,
      stoppedReplyId: _stoppedReplyId,
    );
  }

  /// Dismisses what failed, taking back a question that could not be sent.
  AgentSessionTurnState cleared() {
    return AgentSessionTurnState._(
      lastRequest: lastRequest,
      pending: sendError == null ? pending : null,
      known: _known,
      isPosted: _isPosted,
      sawActive: _sawActive,
      awaitingReply: _awaitingReply,
      sendError: null,
      unreadablePhotos: const [],
      agentFailure: null,
      loadOlderError: null,
      agentState: agentState,
      isStopped: _isStopped,
      stoppedReplyId: _stoppedReplyId,
    );
  }

  /// Returns the state after Retry, and the `question` to ask or older messages to load again.
  ///
  /// An error that trying again can't fix is dismissed.
  ({AgentSessionTurnState next, AIRequestContext? question, bool loadOlder}) retried() {
    if (unsent case final question?) {
      return (next: this, question: question, loadOlder: false);
    }
    if (sendError != null || agentFailure != null) {
      return (next: cleared(), question: null, loadOlder: false);
    }
    if (loadOlderError != null) {
      return (next: loadOlderSucceeded(), question: null, loadOlder: true);
    }
    return (next: this, question: null, loadOlder: false);
  }

  /// Carries the question into the session that replaces a stopped one.
  ///
  /// Without [sameConversation], only a question that has not shown yet still waits for its reply.
  AgentSessionTurnState carriedInto({required bool sameConversation}) {
    return AgentSessionTurnState._(
      lastRequest: lastRequest,
      pending: pending,
      known: sameConversation ? _known : const {},
      isPosted: _isPosted,
      sawActive: _sawActive,
      awaitingReply: sameConversation ? _awaitingReply : pending != null && sendError == null,
      sendError: sendError,
      unreadablePhotos: unreadablePhotos,
      agentFailure: null,
      loadOlderError: null,
      agentState: null,
      isStopped: false,
      stoppedReplyId: null,
    );
  }

  /// Ends the wait, taking back a question still waiting to show.
  ///
  /// What failed stays, and so does a reply being written in [status].
  AgentSessionTurnState closed() {
    return AgentSessionTurnState._(
      lastRequest: lastRequest,
      pending: null,
      known: _known,
      isPosted: _isPosted,
      sawActive: _sawActive,
      awaitingReply: false,
      sendError: sendError,
      unreadablePhotos: unreadablePhotos,
      agentFailure: agentFailure,
      loadOlderError: loadOlderError,
      agentState: agentState,
      isStopped: _isStopped,
      stoppedReplyId: _stoppedReplyId,
    );
  }

  static Set<String> _idsOf(List<AIMessage> messages) => {
    for (final message in messages) message.id,
  };

  static bool _isWriting(AIMessage message) =>
      message.role == MessageRole.assistant && message.isGenerating;
}
