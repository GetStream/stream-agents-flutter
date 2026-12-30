import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_agents_ui/src/ui/voice_call_rows.dart';

void main() {
  AIMessage message(String id) => AIMessage(
    id: id,
    role: id.startsWith('q') ? MessageRole.user : MessageRole.assistant,
    text: id,
  );
  VoiceCallRecord call(String id, [VoiceCallAnchor? after]) {
    final call = VoiceCallRecord(
      id: id,
      outcome: VoiceCallOutcome.ended,
      duration: const Duration(seconds: 1),
      endedAt: DateTime(2026),
    );
    return after == null ? call : call.placedAfter(after);
  }

  /// The conversation with the calls in it, by id.
  List<String> placed(
    List<VoiceCallRecord> calls, {
    List<String>? messages,
    Set<String> hidden = const {},
  }) {
    final ids = messages ?? ['q1', 'a1', 'q2', 'a2'];
    final byMessage = voiceCallsByMessage(
      [for (final id in ids) message(id)],
      calls,
      isShown: (message) => !hidden.contains(message.id),
    );
    return [
      for (final call in byMessage[null] ?? const <VoiceCallRecord>[]) call.id,
      for (final id in ids) ...[
        id,
        for (final call in byMessage[id] ?? const <VoiceCallRecord>[]) call.id,
      ],
    ];
  }

  test('a call goes last until something is asked, and stays after its turn from then on', () {
    expect(placed([call('c')]), ['q1', 'a1', 'q2', 'a2', 'c']);
    expect(placed([call('c', const VoiceCallAnchor(questionId: 'q1'))]), [
      'q1',
      'a1',
      'c',
      'q2',
      'a2',
    ]);
    expect(placed([call('c', const VoiceCallAnchor(questionId: 'q2'))]), [
      'q1',
      'a1',
      'q2',
      'a2',
      'c',
    ]);
  });

  test(
    'a call goes first when nothing had been said, above what the next call is greeted with',
    () {
      expect(placed([call('c', const VoiceCallAnchor())], messages: ['a1', 'q1']), [
        'c',
        'a1',
        'q1',
      ]);
    },
  );

  test('a call whose last message is not shown goes after the one before it', () {
    const after = VoiceCallAnchor(questionId: 'q1', messageId: 'a1');
    expect(placed([call('c', after)], messages: ['q1', 'a1', 'a2'], hidden: {'a1'}), [
      'q1',
      'c',
      'a1',
      'a2',
    ]);
  });

  test('a call that another followed goes right after its own last message', () {
    const before = VoiceCallAnchor(messageId: 'a1');
    expect(placed([call('c1', before), call('c2', before), call('c3')], messages: ['a1', 'a2']), [
      'a1',
      'c1',
      'c2',
      'a2',
      'c3',
    ]);
    expect(placed([call('c', const VoiceCallAnchor(questionId: 'q1', messageId: 'gone'))]), [
      'q1',
      'a1',
      'c',
      'q2',
      'a2',
    ]);
  });

  test('calls in a row keep their order, and one after a question not loaded yet is left out', () {
    expect(
      placed([
        call('c1', const VoiceCallAnchor(questionId: 'q1')),
        call('c2', const VoiceCallAnchor(questionId: 'q1')),
        call('older', const VoiceCallAnchor(questionId: 'q0')),
        call('c3'),
      ]),
      ['q1', 'a1', 'c1', 'c2', 'q2', 'a2', 'c3'],
    );
  });
}
