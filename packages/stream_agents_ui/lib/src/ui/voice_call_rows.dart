import 'package:flutter/foundation.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';

/// The [calls] that show after each of [messages], by the message's id, and under `null` those that
/// show before all of them.
///
/// A call shows after the latest message until its place is set, and at the end of the turn it was
/// made in once something is asked. One followed by what wasn't asked here, such as another call,
/// shows right after the last message before that. A call made after a question that isn't among
/// [messages], such as one not loaded yet, is left out. One whose message isn't [isShown] shows
/// after the message before that one.
@internal
Map<String?, List<VoiceCallRecord>> voiceCallsByMessage(
  List<AIMessage> messages,
  List<VoiceCallRecord> calls, {
  required bool Function(AIMessage message) isShown,
}) {
  final placed = <String?, List<VoiceCallRecord>>{};
  for (final call in calls) {
    var last = messages.length - 1;
    if (call.after case VoiceCallAnchor(:final questionId, :final messageId)) {
      final question = questionId == null
          ? -1
          : messages.indexWhere((message) => message.id == questionId);
      if (question < 0 && questionId != null) continue;
      final next = messages.indexWhere((message) => message.role == MessageRole.user, question + 1);
      if (next >= 0) last = next - 1;
      final message = messageId == null
          ? -1
          : messages.indexWhere((message) => message.id == messageId);
      if (message >= 0 && message >= question) last = message;
      // Nothing had been said before the call.
      if (questionId == null && messageId == null) last = -1;
    }
    while (last >= 0 && !isShown(messages[last])) {
      last--;
    }
    placed.putIfAbsent(last < 0 ? null : messages[last].id, () => []).add(call);
  }
  return placed;
}
