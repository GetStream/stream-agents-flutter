import 'package:flutter/foundation.dart';

/// How a voice call ended.
enum VoiceCallOutcome {
  /// It was joined, however it ended after that.
  ended,

  /// It was hung up before it was joined.
  cancelled,

  /// It could not be joined.
  failed,
}

/// A voice call made from this device in a conversation, once it is over.
@immutable
final class VoiceCallRecord {
  /// Creates a [VoiceCallRecord].
  const VoiceCallRecord({
    required this.id,
    required this.outcome,
    this.duration,
    required this.endedAt,
    this.after,
  });

  /// Tells this call from the others of the conversation.
  final String id;

  /// How the call ended.
  final VoiceCallOutcome outcome;

  /// How long the call lasted, or `null` for one that was never joined.
  final Duration? duration;

  /// When the call ended.
  final DateTime endedAt;

  /// Where the call shows in the conversation, set as something is asked or another call starts.
  ///
  /// Until then it is `null`, and the call shows after the latest message: the last words of a call
  /// can arrive after it is over, and stay above it.
  final VoiceCallAnchor? after;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VoiceCallRecord &&
          other.id == id &&
          other.outcome == outcome &&
          other.duration == duration &&
          other.endedAt == endedAt &&
          other.after == after;

  @override
  int get hashCode => Object.hash(id, outcome, duration, endedAt, after);

  @override
  String toString() =>
      'VoiceCallRecord(id: $id, outcome: ${outcome.name}, duration: $duration, '
      'endedAt: $endedAt, after: $after)';
}

/// The place in a conversation that a [VoiceCallRecord] shows after.
@immutable
final class VoiceCallAnchor {
  /// Creates a [VoiceCallAnchor].
  const VoiceCallAnchor({this.questionId, this.messageId});

  /// The person's latest question when the place was set, whose turn the call shows after, or
  /// `null` when nothing had been asked.
  final String? questionId;

  /// The message the call shows right after, when another call followed or nothing had been asked.
  /// `null` otherwise, and when nothing had been said at all.
  final String? messageId;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VoiceCallAnchor && other.questionId == questionId && other.messageId == messageId;

  @override
  int get hashCode => Object.hash(questionId, messageId);

  @override
  String toString() => 'VoiceCallAnchor(questionId: $questionId, messageId: $messageId)';
}
