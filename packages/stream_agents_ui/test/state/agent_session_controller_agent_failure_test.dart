import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/state/state.dart';

import '../support/fake_chat.dart';
import '../support/fake_router.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('skills still running show after the agent fails to answer', () async {
    final (:router, :controller) = await _openConversation();
    await controller.createResponse('What is new in Sofia?');
    router.latestSocket.send(_delegated);

    await _failAnswer(router, controller);

    expect(controller.status.value, _searching);
  });

  test('skills still running show after the agent fails partway through its reply', () async {
    final (:router, :controller) = await _openConversation();
    await controller.createResponse('What is new in Sofia?');
    router.latestSocket
      ..send({'type': 'responding', 'turn_id': 't1'})
      ..send({'type': 'response_delta', 'turn_id': 't1', 'text': 'Let me look'})
      ..send(_delegated);

    await _failAnswer(router, controller);

    expect(controller.status.value, _searching);
  });

  test('the failure to answer shows once the skills finish', () async {
    final (:router, :controller) = await _openConversation();
    await controller.createResponse('What is new in Sofia?');
    router.latestSocket.send(_delegated);
    await _failAnswer(router, controller);

    router.latestSocket.send({'type': 'task_settled', 'turn_id': 't1', 'task_id': 'k1'});
    await waitUntil(() => controller.session?.state is Idle);
    await pumpEventQueue();

    expect(
      controller.status.value,
      isA<ThinkingStatusError>().having((status) => status.canRetry, 'canRetry', isFalse),
    );
  });

  test('the failure to answer shows while the question still waits to show', () async {
    const cid = 'messaging:agent-s1';
    final (:router, :controller) = await _openConversation(cid: cid);
    await controller.createResponse('What is new in Sofia?');

    await _failAnswer(router, controller);

    expect(controller.pendingMessage.value, isNotNull);
    expect(controller.status.value, isA<ThinkingStatusError>());
  });
}

const _delegated = {'type': 'delegated', 'turn_id': 't1', 'task_id': 'k1', 'skill': 'web_search'};

const _searching = ThinkingStatusThinking(skills: ['web_search'], isWorking: true);

// An open conversation, kept in channel [cid] when there is one.
Future<({FakeTestRouter router, AgentSessionController controller})> _openConversation({
  String? cid,
}) async {
  final router = await FakeTestRouter.start();
  addTearDown(router.close);
  final agents = StreamAgents(url: router.url, customerId: 'acme', apiKey: 'key')
    ..setUser(const StreamUser(id: 'ada'), token: () async => 'token');
  addTearDown(agents.close);
  if (cid != null) {
    router.conversationId = cid;
    final chat = await FakeChat.use(agents, router, cid: cid);
    addTearDown(chat.dispose);
  }
  final controller = AgentSessionController.create(createSession: agents.chat);
  addTearDown(() async {
    await controller.close();
    controller.dispose();
  });
  await controller.open();
  return (router: router, controller: controller);
}

// Fails the model's answer, and waits until the session has heard it.
Future<void> _failAnswer(FakeTestRouter router, AgentSessionController controller) async {
  var heard = false;
  controller.session!.on(AgentEventKind.error, (_) => heard = true);
  router.latestSocket.send({
    'type': 'error',
    'turn_id': 't1',
    'context': 'llm',
    'code': 'rate_limit_exceeded',
    'error': 'too many requests',
  });
  await waitUntil(() => heard);
  await pumpEventQueue();
}
