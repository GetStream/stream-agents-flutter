// ignore_for_file: deprecated_member_use_from_same_package, tested until they go in 1.0.0.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/session_connection_state.dart';
import 'package:stream_agents_ui/src/state/thinking_status.dart';

import '../support/fake_router.dart';
import '../support/live_engine.dart';
import '../support/turn_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('a question shows as pending until the conversation shows it', () async {
    final (:router, :agents) = await startRouter();
    final chat = await keepConversation(router, agents);
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    await engine.send(question);
    final pending = state.pendingMessage.value;

    chat.receive('q1', question.text, userId: 'ada');
    await waitUntil(() => state.messages.value.isNotEmpty);

    expect(pending?.text, question.text);
    expect(state.pendingMessage.value, isNull);
  });

  test('a question opens the session and is sent once it is open', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);

    await engine.send(question);

    expect(state.connection.value, const SessionConnectionReady());
    expect(questionsOf(router), [question.text]);
  });

  test('a question goes with the options built for it', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, state: _, returned: _) = liveEngine(
      agents.chat,
      requestBuilder: (_) => const AgentRequestOptions(reasoningEffort: 'high'),
    );

    await engine.send(question);

    expect(router.asked.single['reasoning_effort'], 'high');
  });

  test("a question's own reasoning effort comes before the one built for it", () async {
    final (:router, :agents) = await startRouter();
    final (:engine, state: _, returned: _) = liveEngine(
      agents.chat,
      requestBuilder: (_) => const AgentRequestOptions(reasoningEffort: 'high'),
    );

    await engine.send(const AIRequestContext(text: 'Where is my order?', reasoningEffort: 'low'));

    expect(router.asked.single['reasoning_effort'], 'low');
  });

  test('a question shows Thinking, Streaming, then Idle once it is answered', () async {
    final (:router, :agents) = await startRouter();
    final live = liveEngine(agents.chat);
    await live.engine.open();
    final statuses = <ThinkingStatus>[];
    live.state.status.addListener(() => statuses.add(live.state.status.value));

    await streamReply(router, live);
    router.latestSocket.send({'type': 'responded', 'turn_id': 't1', 'text': 'It arrives.'});
    await waitUntil(() => live.state.status.value == const ThinkingStatusIdle());

    expect(statuses, const [
      ThinkingStatusThinking(),
      ThinkingStatusStreaming(),
      ThinkingStatusIdle(),
    ]);
  });

  test('a question names the skills the agent works with', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    await engine.send(question);

    router.latestSocket.send({
      'type': 'delegated',
      'turn_id': 't1',
      'task_id': 'k1',
      'skill': 'web_search',
    });
    await waitUntil(() => state.status.value != const ThinkingStatusThinking());

    expect(
      state.status.value,
      const ThinkingStatusThinking(skills: ['web_search'], isWorking: true),
    );
    expect(
      state.activity.value,
      const AIAgentActivity(
        state: AIAgentActivityState.checkingExternalSources,
        skills: ['web_search'],
      ),
    );
  });

  test('a question the router refuses stays pending with its error', () async {
    final (:router, :agents) = await startRouter();
    router.failResponses = 500;
    final (:engine, :state, returned: _) = liveEngine(agents.chat);

    await engine.send(question);

    expect(state.pendingMessage.value?.text, question.text);
    expect(state.status.value, isA<ThinkingStatusError>());
  });

  test('a question asked while the session fails to open stays pending with the failure', () async {
    final (:engine, :state, returned: _) = liveEngine(
      () async => throw const RouterException(503, 'unavailable'),
    );

    await engine.send(question);

    expect(state.pendingMessage.value?.text, question.text);
    expect(state.status.value, isA<ThinkingStatusError>());
    expect(state.connection.value, isA<SessionConnectionFailed>());
  });

  test('a question waiting for its photo stays pending as the one before is answered', () async {
    final (:router, :agents) = await startRouter();
    final chat = await keepConversation(router, agents);
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    final photoRead = Completer<Uint8List>();
    final first = engine.send(question);
    final second = engine.send(
      AIRequestContext(
        text: 'And this one?',
        attachments: [
          ComposerAttachment.fromLoader(name: 'cat.jpg', readBytes: () => photoRead.future),
        ],
      ),
    );
    await first;

    chat
      ..receive('q1', question.text, userId: 'ada')
      ..receive('r1', 'It arrives tomorrow.', userId: 'a1', fromAgent: true);
    await waitUntil(() => state.messages.value.length == 2);

    expect(state.pendingMessage.value?.text, 'And this one?');
    expect(state.status.value, const ThinkingStatusThinking());
    photoRead.completeError(const FormatException('unreadable'));
    await second;
  });

  test('a question whose photos cannot be read is not sent', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);

    await engine.send(AIRequestContext(text: 'What is this?', attachments: [unreadablePhoto]));

    expect(router.asked, isEmpty);
    expect(
      state.status.value,
      isA<ThinkingStatusError>().having((status) => status.canRetry, 'canRetry', isFalse),
    );
  });

  test('a question refused after the engine closed shows no error', () async {
    final (:router, :agents) = await startRouter();
    final gate = router.responseGate = Completer<void>();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    final sending = engine.send(question);
    await waitUntil(() => router.asked.isNotEmpty);
    await engine.close(null);

    gate.completeError('refused');
    await sending;

    expect(state.status.value, const ThinkingStatusIdle());
  });

  test('the agent failing to answer shows an error Retry cannot help with', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    await engine.send(question);

    router.latestSocket.send({'type': 'error', 'context': 'llm', 'error': 'provider 500'});
    await waitUntil(() => state.status.value is ThinkingStatusError);

    expect(
      state.status.value,
      isA<ThinkingStatusError>().having((status) => status.canRetry, 'canRetry', isFalse),
    );
  });

  test('activity is thinking while a reply is written', () async {
    final (:router, :agents) = await startRouter();
    final live = liveEngine(agents.chat);

    await streamReply(router, live);

    expect(live.state.activity.value?.state, AIAgentActivityState.thinking);
  });
}
