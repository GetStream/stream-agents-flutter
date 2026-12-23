import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/preview_agent_session_engine.dart';
import 'package:stream_agents_ui/src/state/thinking_status.dart';

import '../support/preview_engine.dart';
import '../support/turn_state.dart';

void main() {
  test('a preview has no session to open', () async {
    final engine = PreviewAgentSessionEngine(previewState());

    await expectLater(engine.open(), throwsA(isA<AIConversationCancelledException>()));
  });

  test('closing ends the wait for a reply', () async {
    final state = previewState(status: const ThinkingStatusThinking());

    await PreviewAgentSessionEngine(state).close(null);

    expect(state.status.value, const ThinkingStatusIdle());
  });

  test('closing clears the tool calls', () async {
    final state = previewState(
      activeToolCalls: [const AIToolCallPart(id: 'c1', name: 'get_weather')],
    );

    await PreviewAgentSessionEngine(state).close(null);

    expect(state.activeToolCalls.value, isEmpty);
  });

  test('closing tells listeners once', () async {
    final state = previewState(status: const ThinkingStatusThinking(), isReconnecting: true);
    final engine = PreviewAgentSessionEngine(state);
    var told = 0;
    state.addListener(() => told += 1);

    await engine.close(null);

    expect(told, 1);
  });

  test('closing clears the values only once what runs before it is done', () async {
    final leaving = Completer<void>();
    final state = previewState(status: const ThinkingStatusThinking());

    final closing = PreviewAgentSessionEngine(state).close(() => leaving.future);
    await pumpEventQueue();

    expect(state.status.value, const ThinkingStatusThinking());
    leaving.complete();
    await closing;
  });

  test('a reply that comes while closing is dropped', () async {
    final answer = Completer<String>();
    final leaving = Completer<void>();
    final state = previewState();
    final engine = PreviewAgentSessionEngine(state, onSend: (_) => answer.future);
    final sending = engine.send(question);
    final closing = engine.close(() => leaving.future);

    answer.complete('Hello!');
    await sending;

    expect(textsOf(state), [question.text]);
    leaving.complete();
    await closing;
  });
}
