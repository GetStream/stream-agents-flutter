// Temporary: pins AgentSessionController's behaviour for its refactor, and is deleted at its end.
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

  test('the composer is generating while the agent thinks', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);

    await controller.createResponse('Where is my order?');

    expect(controller.composer.isGenerating, isTrue);
  });

  test('the composer is generating while the reply streams', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);
    await controller.createResponse('Where is my order?');

    router.latestSocket
      ..send({'type': 'responding', 'turn_id': 't1'})
      ..send({'type': 'response_delta', 'turn_id': 't1', 'text': 'It arrives'});
    await waitUntil(() => controller.status.value == const ThinkingStatusStreaming());

    expect(controller.composer.isGenerating, isTrue);
  });

  test('the composer stops generating once the reply is done', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);
    await controller.createResponse('Where is my order?');

    router.latestSocket
      ..send({'type': 'responding', 'turn_id': 't1'})
      ..send({'type': 'responded', 'turn_id': 't1', 'text': 'It arrives tomorrow.'});
    await waitUntil(() => controller.status.value == const ThinkingStatusIdle());

    expect(controller.composer.isGenerating, isFalse);
  });

  test('the composer stops generating on Stop', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);
    await controller.createResponse('Where is my order?');

    await controller.interrupt();

    expect(controller.composer.isGenerating, isFalse);
  });

  test('the composer stops generating once the question fails', () async {
    final (:router, :agents) = await _startRouter();
    await _refusingQuestions(router, agents);
    final controller = await _openController(agents);

    await controller.createResponse('Where is my order?');

    expect(controller.composer.isGenerating, isFalse);
  });

  test('the composer stops generating on close', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);
    await controller.createResponse('Where is my order?');

    await controller.close();

    expect(controller.composer.isGenerating, isFalse);
  });

  test('a preview made busy starts its composer generating', () {
    final controller = AgentSessionController.preview(status: const ThinkingStatusStreaming());
    addTearDown(controller.dispose);

    expect(controller.composer.isGenerating, isTrue);
  });

  test('a composer given to the controller is the one it uses', () async {
    final (:router, :agents) = await _startRouter();
    final composer = MessageComposerController();
    addTearDown(composer.dispose);

    final controller = AgentSessionController.create(
      createSession: agents.chat,
      composer: composer,
    );
    addTearDown(() async {
      await controller.close();
      controller.dispose();
    });

    expect(controller.composer, same(composer));
  });
}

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
}) async {
  final controller = AgentSessionController.create(
    createSession: agents.chat,
    requestBuilder: requestBuilder,
  );
  addTearDown(() async {
    await controller.close();
    controller.dispose();
  });
  await controller.open();
  return controller;
}

// A kept conversation, whose channel shows the conversation, with the router refusing questions.
Future<void> _refusingQuestions(FakeTestRouter router, StreamAgents agents) async {
  router
    ..conversationId = 'messaging:agent-s1'
    ..failResponses = 500;
  final chat = await FakeChat.use(agents, router, cid: 'messaging:agent-s1');
  addTearDown(chat.dispose);
}
