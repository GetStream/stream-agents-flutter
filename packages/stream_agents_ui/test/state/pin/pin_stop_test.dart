// Temporary: pins AgentSessionController's behaviour for its refactor, and is deleted at its end.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/state/state.dart';

import '../../support/fake_chat.dart';
import '../../support/fake_router.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('Stop while the session opens shows Idle', () async {
    final (:router, :agents) = await _startRouter();
    router.socketGate = Completer<void>();
    final controller = _controller(agents);
    unawaited(controller.createResponse('Where is my order?'));

    await controller.interrupt();

    expect(controller.status.value, const ThinkingStatusIdle());
    router.socketGate!.complete();
  });

  test('Stop while the session opens takes back the pending question', () async {
    final (:router, :agents) = await _startRouter();
    router.socketGate = Completer<void>();
    final controller = _controller(agents);
    unawaited(controller.createResponse('Where is my order?'));

    await controller.interrupt();

    expect(controller.pendingMessage.value, isNull);
    router.socketGate!.complete();
  });

  test('a question stopped while the session opens goes back into the composer', () async {
    final (:router, :agents) = await _startRouter();
    router.socketGate = Completer<void>();
    final controller = _controller(agents);
    unawaited(controller.createResponse('Where is my order?'));
    await controller.interrupt();

    router.socketGate!.complete();
    await waitUntil(() => controller.connection.value == const SessionConnectionReady());

    expect(controller.composer.text, 'Where is my order?');
  });

  test('a question stopped while the session opens is not sent', () async {
    final (:router, :agents) = await _startRouter();
    router.socketGate = Completer<void>();
    final controller = _controller(agents);
    final asking = controller.createResponse('Where is my order?');
    await controller.interrupt();

    router.socketGate!.complete();
    await asking;

    expect(router.asked, isEmpty);
  });

  test('a stopped question does not go back into a composer that has text', () async {
    final (:router, :agents) = await _startRouter();
    router.socketGate = Completer<void>();
    final controller = _controller(agents);
    final asking = controller.createResponse('Where is my order?');
    await controller.interrupt();
    controller.composer.textEditingController.text = 'Something else';

    router.socketGate!.complete();
    await asking;

    expect(controller.composer.text, 'Something else');
  });

  test('Stop after the question was sent and before the reply shows Idle', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);
    await controller.createResponse('Where is my order?');

    await controller.interrupt();

    expect(controller.status.value, const ThinkingStatusIdle());
  });

  test('Stop after the question was sent leaves the composer empty', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);
    await controller.createResponse('Where is my order?');

    await controller.interrupt();

    expect(controller.composer.text, isEmpty);
  });

  test('Stop tells the router to interrupt the reply', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);
    await controller.createResponse('Where is my order?');

    await controller.interrupt();
    await waitUntil(() => router.commands.any((c) => c['type'] == 'interrupt'));

    expect(router.commands.where((c) => c['type'] == 'interrupt'), hasLength(1));
  });

  test('Stop while the reply streams shows Idle at once', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _streamingController(router, agents);

    await controller.interrupt();

    expect(controller.status.value, const ThinkingStatusIdle());
  });

  test('a reply still written after Stop stays Idle', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _streamingController(router, agents);
    await controller.interrupt();

    router.latestSocket.send({'type': 'response_delta', 'turn_id': 't1', 'text': ' tomorrow'});
    await waitUntil(() => controller.messages.value.last.text == 'It arrives tomorrow');

    expect(controller.status.value, const ThinkingStatusIdle());
  });

  test('the agent answering again after Stop shows Thinking', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _streamingController(router, agents);
    await controller.interrupt();

    router.latestSocket.send({'type': 'responding', 'turn_id': 't2'});
    await waitUntil(() => controller.status.value != const ThinkingStatusIdle());

    expect(controller.status.value, const ThinkingStatusThinking());
  });

  test('the next reply after Stop shows Streaming', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _streamingController(router, agents);
    await controller.interrupt();
    router.latestSocket.send({'type': 'responded', 'turn_id': 't1', 'text': 'It arrives'});
    await controller.createResponse('And my refund?');

    router.latestSocket
      ..send({'type': 'responding', 'turn_id': 't2'})
      ..send({'type': 'response_delta', 'turn_id': 't2', 'text': 'Refunded'});
    await waitUntil(() => controller.status.value == const ThinkingStatusStreaming());

    expect(controller.status.value, const ThinkingStatusStreaming());
  });

  test('Stop while the socket is down keeps the agent busy', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _streamingController(router, agents);
    router.socketGate = Completer<void>();
    await router.latestSocket.drop();
    await waitUntil(() => !(controller.session?.isConnected.value ?? true));

    await controller.interrupt();

    expect(controller.status.value.isBusy, isTrue);
    router.socketGate!.complete();
  });

  test('Stop while the question is being posted interrupts again once it is taken', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);
    router.responseGate = Completer<void>();
    final asking = controller.createResponse('Where is my order?');
    await waitUntil(() => router.asked.isNotEmpty);
    await controller.interrupt();

    router.responseGate!.complete();
    await asking;
    await waitUntil(() => _interrupts(router).length == 2);

    expect(_interrupts(router), hasLength(2));
  });

  test(
    'a regenerated question stopped while the session opens does not go back into the composer',
    () async {
      final (:router, :agents) = await _startRouter();
      router
        ..conversationId = 'messaging:agent-s1'
        ..page = ['m0', 'm1']
        ..socketGate = Completer<void>();
      final chat = await FakeChat.use(agents, router, cid: 'messaging:agent-s1');
      addTearDown(chat.dispose);
      final controller = AgentSessionController.create(
        createSession: () => agents.sessions.attach('s9', start: false),
      );
      addTearDown(() async {
        await controller.close();
        controller.dispose();
      });
      await waitUntil(() => controller.messages.value.length == 2);
      final regenerating = controller.regenerate(controller.messages.value.last);
      await controller.interrupt();

      router.socketGate!.complete();
      await regenerating;

      expect(controller.composer.text, isEmpty);
    },
  );
}

Future<({FakeTestRouter router, StreamAgents agents})> _startRouter() async {
  final router = await FakeTestRouter.start();
  addTearDown(router.close);
  final agents = StreamAgents(url: router.url, customerId: 'acme', apiKey: 'key')
    ..setUser(const StreamUser(id: 'ada'), token: () async => 'token');
  addTearDown(agents.close);
  return (router: router, agents: agents);
}

AgentSessionController _controller(StreamAgents agents) {
  final controller = AgentSessionController.create(createSession: agents.chat);
  addTearDown(() async {
    await controller.close();
    controller.dispose();
  });
  return controller;
}

Future<AgentSessionController> _openController(StreamAgents agents) async {
  final controller = _controller(agents);
  await controller.open();
  return controller;
}

Future<AgentSessionController> _streamingController(
  FakeTestRouter router,
  StreamAgents agents,
) async {
  final controller = await _openController(agents);
  await controller.createResponse('Where is my order?');
  router.latestSocket
    ..send({'type': 'responding', 'turn_id': 't1'})
    ..send({'type': 'response_delta', 'turn_id': 't1', 'text': 'It arrives'});
  await waitUntil(() => controller.status.value == const ThinkingStatusStreaming());
  return controller;
}

Iterable<Object?> _interrupts(FakeTestRouter router) =>
    router.commands.where((c) => c['type'] == 'interrupt');
