// Temporary: pins AgentSessionController's behaviour for its refactor, and is deleted at its end.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';

import '../../support/fake_chat.dart';
import '../../support/fake_router.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('a question shows as pending as soon as it is asked', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);

    unawaited(controller.createResponse('Where is my order?'));

    expect(controller.pendingMessage.value?.text, 'Where is my order?');
  });

  test('a question waiting to be sent counts as a message on screen', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);

    unawaited(controller.createResponse('Where is my order?'));

    expect(controller.hasMessages.value, isTrue);
  });

  test('the pending question clears once the conversation shows it', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);

    await controller.createResponse('Where is my order?');
    await waitUntil(() => controller.pendingMessage.value == null);

    expect([for (final m in controller.messages.value) m.text], ['Where is my order?']);
  });

  test('a question asked into a kept conversation clears once its channel shows it', () async {
    final (:router, :agents) = await _startRouter();
    router.conversationId = 'messaging:agent-s1';
    final chat = await FakeChat.use(agents, router, cid: 'messaging:agent-s1');
    addTearDown(chat.dispose);
    final controller = await _openController(agents);
    await controller.createResponse('Where is my order?');
    expect(controller.pendingMessage.value, isNotNull);

    chat.receive('q1', 'Where is my order?', userId: 'ada');
    await waitUntil(() => controller.messages.value.isNotEmpty);

    expect(controller.pendingMessage.value, isNull);
  });

  test('the question reaches the router with what the request builder adds', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(
      agents,
      requestBuilder: (_) => const AgentRequestOptions(reasoningEffort: 'high'),
    );

    await controller.createResponse('Where is my order?');

    expect(router.asked.single, containsPair('reasoning_effort', 'high'));
  });

  test('an empty question is not sent', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);

    await controller.createResponse('   ');

    expect(router.asked, isEmpty);
  });

  test('a generated UI action is sent as a question with its label and payload', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);
    const action = AIUIAction(
      messageId: 'm1',
      format: AIUIFormat.openUI,
      name: 'pick_seat',
      label: 'Pick seat A1',
      payload: {'seat': 'A1'},
    );

    await controller.createResponse(action.label, uiAction: action.json);

    expect(
      router.asked.single,
      allOf(containsPair('text', 'Pick seat A1'), containsPair('ui_action', action.json)),
    );
  });

  test('status is Thinking once a question is sent and before the reply starts', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);

    await controller.createResponse('Where is my order?');

    expect(controller.status.value, const ThinkingStatusThinking());
  });

  test('status is Streaming while the reply is written', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);
    await controller.createResponse('Where is my order?');

    router.latestSocket
      ..send({'type': 'responding', 'turn_id': 't1'})
      ..send({'type': 'response_delta', 'turn_id': 't1', 'text': 'It arrives'});
    await waitUntil(() => controller.messages.value.lastOrNull?.text == 'It arrives');

    expect(controller.status.value, const ThinkingStatusStreaming());
  });

  test('status is Idle once the reply is done', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);
    await controller.createResponse('Where is my order?');

    router.latestSocket
      ..send({'type': 'responding', 'turn_id': 't1'})
      ..send({'type': 'responded', 'turn_id': 't1', 'text': 'It arrives tomorrow.'});
    await waitUntil(() => controller.messages.value.lastOrNull?.text == 'It arrives tomorrow.');

    expect(controller.status.value, const ThinkingStatusIdle());
  });

  test('status names the skills the agent works with', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);
    await controller.createResponse('What is new in Sofia?');

    router.latestSocket.send({
      'type': 'delegated',
      'turn_id': 't1',
      'task_id': 'k1',
      'skill': 'web_search',
    });
    await waitUntil(
      () =>
          controller.status.value is ThinkingStatusThinking && controller.session?.state is Working,
    );

    expect(
      controller.status.value,
      const ThinkingStatusThinking(skills: ['web_search'], isWorking: true),
    );
  });

  test('regenerate asks the question before the reply again', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);
    await controller.createResponse('Where is my order?');
    router.latestSocket
      ..send({'type': 'responding', 'turn_id': 't1'})
      ..send({'type': 'responded', 'turn_id': 't1', 'text': 'It arrives tomorrow.'});
    await waitUntil(() => controller.status.value == const ThinkingStatusIdle());

    await controller.regenerate(controller.messages.value.last);

    expect(
      [for (final asked in router.asked) asked['text']],
      ['Where is my order?', 'Where is my order?'],
    );
  });

  test('a rating is kept for its reply', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);

    await controller.rate(_reply, AIMessageRating.positive);

    expect(controller.ratingOf('r1'), AIMessageRating.positive);
  });

  test('a rating is handed to onRate', () async {
    final (:router, :agents) = await _startRouter();
    final rated = <(String, AIMessageRating?)>[];
    final controller = await _openController(
      agents,
      onRate: (reply, rating) async => rated.add((reply.id, rating)),
    );

    await controller.rate(_reply, AIMessageRating.positive);

    expect(rated, <(String, AIMessageRating?)>[('r1', AIMessageRating.positive)]);
  });
}

final _reply = AIMessage(id: 'r1', role: MessageRole.assistant, text: 'It arrives tomorrow.');

Future<({FakeTestRouter router, StreamAgents agents})> _startRouter() async {
  final router = await FakeTestRouter.start();
  addTearDown(router.close);
  final agents = StreamAgents(url: router.url, customerId: 'acme', apiKey: 'key')
    ..setUser(const StreamUser(id: 'ada'), token: () async => 'token');
  addTearDown(agents.close);
  return (router: router, agents: agents);
}

Future<AgentSessionController> _openController(
  StreamAgents agents, {
  AgentRequestOptions Function(AIRequestContext request)? requestBuilder,
  Future<void> Function(AIMessage reply, AIMessageRating? rating)? onRate,
}) async {
  final controller = AgentSessionController.create(
    createSession: agents.chat,
    requestBuilder: requestBuilder,
    onRate: onRate,
  );
  addTearDown(() async {
    await controller.close();
    controller.dispose();
  });
  await controller.open();
  return controller;
}
