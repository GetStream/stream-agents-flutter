import 'package:flutter/foundation.dart';
import 'package:stream_agents_core/stream_agents_core.dart';

import 'package:stream_agents_ui/src/chat/chat.dart';

/// What carries out the actions of an `AgentSessionController`, and writes what comes of them into
/// its `AgentSessionState`.
///
/// Only [open] reports a failure through the future it returns. What else fails shows in the state.
///
/// The controller owns it. Once closed it calls only [open], [interrupt] and [clearError], and once
/// disposed only [open] and [close], with the state already disposed. It reads [canRetry] and
/// [canClearError] at any time.
@internal
abstract interface class AgentSessionEngine {
  /// Opens the session, or returns the one already open.
  ///
  /// Calls made while it opens share that attempt.
  ///
  /// Throws an [AIConversationCancelledException] if it is closed meanwhile, or has no session to
  /// open.
  Future<AgentSession> open();

  /// Opens the session for what goes over its socket, such as a question or a call.
  ///
  /// Opens the chat of an open session again when it was lost, and returns the session also when
  /// that fails, as long as its socket is open. Otherwise the same as [open].
  Future<AgentSession> openSocket();

  /// Sends [question] to the agent, opening the session first.
  Future<void> send(AIRequestContext question);

  /// Stops the reply in flight, or the question that waits to be sent.
  Future<void> interrupt();

  /// Tries again on what failed, or dismisses an error trying again cannot help with.
  Future<void> retry();

  /// Dismisses the error of a question, the agent's answer or older messages, and takes back the
  /// question that could not be sent.
  void clearError();

  /// Loads the page of messages before the oldest one loaded.
  Future<void> loadOlderMessages();

  /// Answers the approval the call [toolCallId] waits for.
  ///
  /// The [summary] tells the agent what the person decided. It fails with no session to answer, as
  /// one that stopped, rather than making another.
  Future<void> decideTool(String toolCallId, {required bool allowed, String summary = ''});

  /// Has the person sign in at [url] for the call [toolCallId].
  Future<void> connectTool(String toolCallId, String url);

  /// Declines the sign-in the call [toolCallId] waits for, which fails as [decideTool] does.
  Future<void> declineToolAuthorization(String toolCallId);

  /// Closes the conversation, and lets go of the session.
  ///
  /// Nothing more of the conversation shows from the call on. With a session, the pending question
  /// and the status clear at once. The rest clears once [beforeRelease] and an open in progress are
  /// done, and the session goes last.
  Future<void> close(Future<void> Function()? beforeRelease);

  // The members below back only deprecated members of the controller and go with them in 1.0.0.

  /// Opens the session again without sending a question that failed.
  Future<void> retryOpen();

  /// Whether [retry] can help with the error shown.
  bool get canRetry;

  /// Whether [clearError] clears the error shown.
  bool get canClearError;
}
