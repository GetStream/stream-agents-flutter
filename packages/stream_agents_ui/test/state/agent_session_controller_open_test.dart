import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';

import '../support/fake_router.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('a controller opens its session at once by default', () async {
    final (:router, :agents) = await _startRouter();
    final controller = _controller(createSession: agents.chat);

    await waitUntil(() => controller.connection.value is SessionConnectionReady);

    expect(router.createdBodies, hasLength(1));
    expect(controller.currentUserId, 'ada');
  });

  test('a session that opens on demand stays Idle while the person writes', () async {
    final (:router, :agents) = await _startRouter();
    final controller = _controller(createSession: agents.chat, startsImmediately: false);

    controller.composer.textEditingController.text = 'Where is my order?';
    await pumpEventQueue();

    expect(controller.connection.value, const SessionConnectionIdle());
  });

  test('a session that opens on demand is not made while the person writes', () async {
    final (:router, :agents) = await _startRouter();
    var made = 0;
    final controller = _controller(
      createSession: () {
        made += 1;
        return agents.chat();
      },
      startsImmediately: false,
    );

    controller.composer.textEditingController.text = 'Where is my order?';
    await pumpEventQueue();

    expect(made, 0);
  });

  test('Retry of a failure to open does not ask a question that was dismissed', () async {
    final (:router, :agents) = await _startRouter();
    router.failGet = true;
    final controller = _controller(
      createSession: () => agents.sessions.attach('existing-42', start: false),
      startsImmediately: false,
    );
    await controller.createResponse('Where is my order?');
    controller.clearError();
    router.failGet = false;

    await controller.retry();

    expect(controller.connection.value, const SessionConnectionReady());
    expect(router.asked, isEmpty);
  });

  test('a question asked after a failure to open opens the session again', () async {
    final (:router, :agents) = await _startRouter();
    router.failGet = true;
    final controller = _controller(
      createSession: () => agents.sessions.attach('existing-42', start: false),
      startsImmediately: false,
    );
    await expectLater(controller.open(), throwsA(isA<RouterException>()));
    controller.clearError();
    router.failGet = false;

    await controller.createResponse('Where is my order?');

    expect(controller.connection.value, const SessionConnectionReady());
    expect(router.asked.single['text'], 'Where is my order?');
  });

  test('open after close fails the future it returns, rather than throwing', () async {
    final (:router, :agents) = await _startRouter();
    final controller = _controller(createSession: agents.chat, startsImmediately: false);
    await controller.close();

    final opening = controller.open();

    await expectLater(opening, throwsA(isA<AIConversationCancelledException>()));
  });

  test('Retry from what listens to a socket stopping for good goes to Connecting once', () async {
    final (:router, :agents) = await _startRouter();
    final controller = _controller(createSession: agents.chat);
    await controller.open();
    router.socketGate = Completer<void>();
    // ignore: deprecated_member_use_from_same_package, what an app may still listen to.
    controller.error.addListener(() => unawaited(controller.retry()));
    final states = <SessionConnectionState>[];
    controller.connection.addListener(() => states.add(controller.connection.value));

    // A frame over the socket's limit stops it for good.
    router.latestSocket.sendRaw('a' * (17 << 20));
    await waitUntil(() => router.arrived.any((request) => request.contains('/s2/events')));

    expect(states, [const SessionConnectionConnecting()]);
    router.socketGate!.complete();
  });
}

Future<({FakeTestRouter router, StreamAgents agents})> _startRouter() async {
  final router = await FakeTestRouter.start();
  addTearDown(router.close);
  final agents = StreamAgents(url: router.url, customerId: 'acme')
    ..setUser(const StreamUser(id: 'ada'), token: () async => 'token');
  addTearDown(agents.close);
  return (router: router, agents: agents);
}

AgentSessionController _controller({
  required Future<AgentSession> Function() createSession,
  bool startsImmediately = true,
}) {
  final controller = AgentSessionController.create(
    createSession: createSession,
    startsImmediately: startsImmediately,
  );
  addTearDown(() async {
    await controller.close();
    controller.dispose();
  });
  return controller;
}
