import 'package:flutter/foundation.dart';
import 'package:stream_agents_core/stream_agents_core.dart';

import 'package:stream_agents_ui/src/chat/chat.dart';
import 'thinking_status.dart';

/// The state of the latest question to the agent, from when it is asked until it is answered.
///
/// It holds the question while it waits to show in the conversation, whether a reply is still to
/// come, and what failed. Each transition returns the next state and leaves this one as it is.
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

  /// The question asked last, also once it was answered, stopped or taken back.
  final AIRequestContext? lastRequest;

  /// The question as shown until the conversation shows it, or while it could not be sent.
  final AIPendingMessage? pending;

  /// The error the last question ran into on its way to the agent.
  final AgentsException? sendError;

  /// The photos of the last question that could not be read, which [sendError] names.
  final List<ComposerAttachment> unreadablePhotos;

  /// The error the agent reported failing to answer.
  final AgentsException? agentFailure;

  /// The error loading older messages ran into.
  final AgentsException? loadOlderError;

  /// The state of the agent as last reported, or `null` when it is not known.
  final ConversationState? agentState;

  // The ids of the messages there when the question was posted: a newest one not among them is the
  // question showing, and not one left as the newest once another was deleted.
  final Set<String> _known;

  // Whether the question is on its way to the agent, no longer waiting for the session or its
  // photos.
  final bool _isPosted;

  // Whether the agent was answering since then, so its going quiet ends the wait for its reply.
  final bool _sawActive;

  // Whether a question was asked and its reply has not begun showing.
  final bool _awaitingReply;

  // Whether the answer was stopped, so the agent counts as idle until it answers again.
  final bool _isStopped;

  // The stopped reply, which no longer counts as being written.
  final String? _stoppedReplyId;

  /// The question that could not be sent, which trying again sends.
  ///
  /// `null` for one whose photos could not be read, which fails the same way each time.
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
  /// Clears what failed or was stopped before. The [messages] are the conversation's so far.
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
  /// From here on a newer message is the question showing. The messages that arrive before are
  /// the conversation's history.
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

  /// Takes in what the agent is doing, or `null` when it is not known.
  ///
  /// Once the agent was answering and goes quiet, the question no longer waits for a reply.
  AgentSessionTurnState changed(ConversationState? agentState) {
    final isActive = agentState is Responding || agentState is Working;
    // An unknown state is not the agent going quiet: its socket may only be down.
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

  /// Counts the reply being written in [messages], and the agent, as stopped.
  ///
  /// Only for once the router was told to stop: a reply it keeps writing keeps its stop button.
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

  /// Returns what trying again does: the state it leaves, the `question` to ask again if any, and
  /// whether to load older messages again.
  ///
  /// An error trying again cannot help with is dismissed instead.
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

  /// Carries the question into a session that replaces the stopped one.
  ///
  /// With [sameConversation] the question waits for its reply as it did. In another conversation
  /// it does only while it has not shown yet.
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
  /// What failed stays, and [status] still reports a reply being written.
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
