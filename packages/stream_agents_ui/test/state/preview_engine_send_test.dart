import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/preview_agent_session_engine.dart';
import 'package:stream_agents_ui/src/state/thinking_status.dart';

import '../support/preview_engine.dart';
import '../support/turn_state.dart';

void main() {
  test('a question shows with the reply after it', () async {
    final state = previewState();
    final engine = PreviewAgentSessionEngine(state, onSend: (text) async => 'Echo: $text');

    await engine.send(const AIRequestContext(text: 'Hi'));

    expect(textsOf(state), ['Hi', 'Echo: Hi']);
  });

  test('a question shows with its attachments', () async {
    final state = previewState();
    final engine = PreviewAgentSessionEngine(state);

    await engine.send(AIRequestContext(text: 'Hi', attachments: [photo]));

    expect(state.messages.value.single.attachments.single.name, 'cat.jpg');
  });

  test('a question counts as sent', () async {
    final state = previewState();

    await PreviewAgentSessionEngine(state).send(question);

    expect(state.hasSent, isTrue);
  });

  test('a question and its reply get ids no message given has', () async {
    final state = previewState(messages: [asking('preview-user-1'), reply('preview-assistant-3')]);
    final engine = PreviewAgentSessionEngine(state, onSend: (_) async => 'Hello!');

    await engine.send(question);

    expect({for (final message in state.messages.value) message.id}, hasLength(4));
  });

  test('the status is Thinking until the reply', () async {
    final answer = Completer<String>();
    final state = previewState();
    final engine = PreviewAgentSessionEngine(state, onSend: (_) => answer.future);

    final sending = engine.send(question);

    expect(state.status.value, const ThinkingStatusThinking());
    answer.complete('Hello!');
    await sending;
  });

  test('the status is Idle after the reply', () async {
    final state = previewState();
    final engine = PreviewAgentSessionEngine(state, onSend: (_) async => 'Hello!');

    await engine.send(question);

    expect(state.status.value, const ThinkingStatusIdle());
  });

  test('the status is Idle after a question nothing answers', () async {
    final state = previewState(status: const ThinkingStatusThinking());

    await PreviewAgentSessionEngine(state).send(question);

    expect(state.status.value, const ThinkingStatusIdle());
  });

  test('stopping ends the wait for the reply', () async {
    final answer = Completer<String>();
    final state = previewState();
    final engine = PreviewAgentSessionEngine(state, onSend: (_) => answer.future);
    final sending = engine.send(question);

    await engine.interrupt();

    expect(state.status.value, const ThinkingStatusIdle());
    answer.complete('Hello!');
    await sending;
  });

  test('a reply that comes after stopping is dropped', () async {
    final answer = Completer<String>();
    final state = previewState();
    final engine = PreviewAgentSessionEngine(state, onSend: (_) => answer.future);
    final sending = engine.send(question);
    await engine.interrupt();

    answer.complete('Hello!');
    await sending;

    expect(textsOf(state), [question.text]);
  });

  test('a failure that comes after stopping is not shown', () async {
    final answer = Completer<String>();
    final state = previewState();
    final engine = PreviewAgentSessionEngine(state, onSend: (_) => answer.future);
    final sending = engine.send(question);
    await engine.interrupt();

    answer.completeError(sendError);
    await sending;

    expect(state.status.value, const ThinkingStatusIdle());
  });

  test('a stopped question that ends leaves the next one waiting', () async {
    final answers = [Completer<String>(), Completer<String>()];
    var asked = 0;
    final state = previewState();
    final engine = PreviewAgentSessionEngine(state, onSend: (_) => answers[asked++].future);
    final first = engine.send(question);
    await engine.interrupt();
    final second = engine.send(question);

    answers.first.complete('Hello!');
    await first;

    expect(state.status.value, const ThinkingStatusThinking());
    answers.last.complete('Hello!');
    await second;
  });

  test('a message given that is still being written stays Streaming after stopping', () async {
    final state = previewState(
      messages: [reply('r1', isGenerating: true)],
      status: const ThinkingStatusStreaming(),
    );

    await PreviewAgentSessionEngine(state).interrupt();

    expect(state.status.value, const ThinkingStatusStreaming());
  });
}
