import 'package:flutter/foundation.dart';
import 'package:stream_agents_core/stream_agents_core.dart';

import 'package:stream_agents_ui/src/chat/chat.dart';

/// Carries out the actions of an `AgentSessionController`, and writes the results into its
/// `AgentSessionState`.
///
/// Only [open] reports a failure through its future. Other failures show in the state.
///
/// Once closed, the controller calls only [open], [interrupt] and [clearError]. Once disposed, it
/// calls only [open] and [close], with the state already disposed.
@internal
abstract interface class AgentSessionEngine {
  /// Opens the session, or returns the one already open.
  ///
  /// Returns an open session at once even if its chat is lost, and opens the chat again in the
  /// background. Calls made while the session opens share that attempt.
  ///
  /// Throws an [AIConversationCancelledException] if closed meanwhile, or for a preview.
  Future<AgentSession> open();

  /// Sends [question] to the agent, opening the session first.
  Future<void> send(AIRequestContext question);

  /// Stops the reply, or takes back a question that was not sent yet.
  Future<void> interrupt();

  /// Tries again on what failed, or dismisses an error that trying again can't fix.
  Future<void> retry();

  /// Dismisses the error in the status, and removes a question that failed to send.
  void clearError();

  /// Loads the page of messages before the oldest one loaded.
  Future<void> loadOlderMessages();

  /// Approves or declines the call [toolCallId], with a [summary] for the agent.
  ///
  /// Fails if the session has stopped, rather than making another.
  Future<void> decideTool(String toolCallId, {required bool allowed, String summary = ''});

  /// Has the person sign in at [url] for the call [toolCallId].
  Future<void> connectTool(String toolCallId, String url);

  /// Declines the sign-in of the call [toolCallId].
  ///
  /// Fails if the session has stopped, as [decideTool] does.
  Future<void> declineToolAuthorization(String toolCallId);

  /// Closes the conversation, and ends or detaches the session.
  ///
  /// The conversation stops changing at once. The session goes last, after [beforeRelease] and any
  /// attempt to open it.
  Future<void> close(Future<void> Function()? beforeRelease);
}
