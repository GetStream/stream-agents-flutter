import 'package:flutter/foundation.dart';
import 'package:stream_agents_core/stream_agents_core.dart';

/// What the agent is doing about the latest question.
///
/// `AgentSessionController.status` holds it. [isBusy] is true while the agent thinks or writes.
///
/// See also:
///
///  * [ThinkingStatusThinking], which carries the agent's label and skills.
///  * [ThinkingStatusError], which says whether `retry()` has something to do.
@immutable
sealed class ThinkingStatus {
  /// Creates a [ThinkingStatus].
  const ThinkingStatus();

  /// Whether the agent is thinking or writing.
  bool get isBusy => this is ThinkingStatusThinking || this is ThinkingStatusStreaming;
}

/// Nothing is being answered.
final class ThinkingStatusIdle extends ThinkingStatus {
  /// Creates a [ThinkingStatusIdle] status.
  const ThinkingStatusIdle();

  @override
  bool operator ==(Object other) => other is ThinkingStatusIdle;

  @override
  int get hashCode => 0x401;

  @override
  String toString() => 'ThinkingStatusIdle()';
}

/// The question is on its way, or the agent works on the answer before any of it shows.
final class ThinkingStatusThinking extends ThinkingStatus {
  /// Creates a [ThinkingStatusThinking] status.
  const ThinkingStatusThinking({this.label, this.skills = const [], this.isWorking = false});

  /// What the agent is doing, in words to show as they are, or `null`.
  final String? label;

  /// The skills the agent is using, as the agent names them, such as `web_search`.
  final List<String> skills;

  /// Whether the agent is running skills or checking sources rather than thinking.
  final bool isWorking;

  @override
  bool operator ==(Object other) =>
      other is ThinkingStatusThinking &&
      other.label == label &&
      other.isWorking == isWorking &&
      listEquals(other.skills, skills);

  @override
  int get hashCode => Object.hash(label, isWorking, Object.hashAll(skills));

  @override
  String toString() =>
      'ThinkingStatusThinking(label: $label, skills: $skills, isWorking: $isWorking)';
}

/// The reply is being written.
final class ThinkingStatusStreaming extends ThinkingStatus {
  /// Creates a [ThinkingStatusStreaming] status.
  const ThinkingStatusStreaming();

  @override
  bool operator ==(Object other) => other is ThinkingStatusStreaming;

  @override
  int get hashCode => 0x403;

  @override
  String toString() => 'ThinkingStatusStreaming()';
}

/// The question, the agent's answer or older messages failed.
///
/// Two errors are equal when [message] and [canRetry] are; [cause] is not compared.
final class ThinkingStatusError extends ThinkingStatus {
  /// Creates a [ThinkingStatusError] status.
  const ThinkingStatusError({required this.message, this.cause, this.canRetry = true});

  /// What went wrong, in the words of [cause]. Not translated.
  final String message;

  /// The failure, when there is one.
  final AgentsException? cause;

  /// Whether `retry()` has something to do.
  ///
  /// A question that failed to send is sent again and older messages are loaded again. The agent
  /// failing to answer, or photos that could not be read, are only dismissed.
  final bool canRetry;

  @override
  bool operator ==(Object other) =>
      other is ThinkingStatusError && other.message == message && other.canRetry == canRetry;

  @override
  int get hashCode => Object.hash(message, canRetry);

  @override
  String toString() => 'ThinkingStatusError(message: $message, canRetry: $canRetry)';
}
