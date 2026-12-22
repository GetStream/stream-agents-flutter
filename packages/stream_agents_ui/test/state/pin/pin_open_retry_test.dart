// Temporary: pins AgentSessionController's behaviour for its refactor, and is deleted at its end.
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/state/state.dart';

import '../../support/fake_chat.dart';
import '../../support/fake_router.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('create opens its session at once', () async {
    final (:router, :agents) = await _startRouter();
    final controller = _controller(createSession: agents.chat);

    await waitUntil(() => controller.connection.value == const SessionConnectionReady());

    expect(controller.session?.id, 's1');
  });

  test('create shows Connecting until the session is open', () async {
    final (:router, :agents) = await _startRouter();

    final controller = _controller(createSession: agents.chat);

    expect(controller.connection.value, const SessionConnectionConnecting());
  });

  test('create with startsImmediately false stays Idle', () async {
    final (:router, :agents) = await _startRouter();

    final controller = _controller(startsImmediately: false, createSession: agents.chat);
    await pumpEventQueue();

    expect(controller.connection.value, const SessionConnectionIdle());
  });

  test('create with startsImmediately false makes no session', () async {
    final (:router, :agents) = await _startRouter();
    var made = 0;

    _controller(
      startsImmediately: false,
      createSession: () {
        made += 1;
        return agents.chat();
      },
    );
    await pumpEventQueue();

    expect(made, 0);
  });

  // Changes in S2: the session no longer opens while the person writes.
  test('create with startsImmediately false opens once the person writes', () async {
    final (:router, :agents) = await _startRouter();
    final controller = _controller(startsImmediately: false, createSession: agents.chat);

    controller.composer.textEditingController.text = 'Draft message';
    await waitUntil(() => controller.connection.value == const SessionConnectionReady());

    expect(controller.session?.id, 's1');
  });

  test('create with startsImmediately false opens when a question is asked', () async {
    final (:router, :agents) = await _startRouter();
    final controller = _controller(startsImmediately: false, createSession: agents.chat);

    await controller.createResponse('Where is my order?');

    expect(controller.connection.value, const SessionConnectionReady());
  });

  test('create with startsImmediately false sends the question it opened for', () async {
    final (:router, :agents) = await _startRouter();
    final controller = _controller(startsImmediately: false, createSession: agents.chat);

    await controller.createResponse('Where is my order?');

    expect(router.asked, hasLength(1));
  });

  test('create with startsImmediately false opens on open', () async {
    final (:router, :agents) = await _startRouter();
    final controller = _controller(startsImmediately: false, createSession: agents.chat);

    await controller.open();

    expect(controller.connection.value, const SessionConnectionReady());
  });

  test('open while the session opens returns the same session', () async {
    final (:router, :agents) = await _startRouter();
    final controller = _controller(createSession: agents.chat);

    final sessions = await Future.wait([controller.open(), controller.open()]);

    expect(sessions.first, same(sessions.last));
  });

  test('a failure to open shows as Failed', () async {
    final (:router, :agents) = await _startRouter();
    router.failGet = true;
    final controller = _controller(
      createSession: () => agents.sessions.attach('existing-42', start: false),
    );

    await waitUntil(() => controller.connection.value is SessionConnectionFailed);

    expect(
      controller.connection.value,
      isA<SessionConnectionFailed>().having((f) => f.cause, 'cause', isA<RouterException>()),
    );
  });

  test('Retry after a failure to open opens', () async {
    final (:router, :agents) = await _startRouter();
    router.failGet = true;
    final controller = _controller(
      createSession: () => agents.sessions.attach('existing-42', start: false),
    );
    await waitUntil(() => controller.connection.value is SessionConnectionFailed);
    router.failGet = false;

    await controller.retry();

    expect(controller.connection.value, const SessionConnectionReady());
  });

  test('Retry after a failure to open calls createSession again', () async {
    final (:router, :agents) = await _startRouter();
    router.failGet = true;
    var made = 0;
    final controller = _controller(
      createSession: () {
        made += 1;
        return agents.sessions.attach('existing-42', start: false);
      },
    );
    await waitUntil(() => controller.connection.value is SessionConnectionFailed);
    router.failGet = false;

    await controller.retry();

    expect(made, 2);
  });

  test('a bug in createSession shows as a failure to open and is reported', () async {
    final reported = <Object>[];
    final onError = FlutterError.onError;
    FlutterError.onError = (details) => reported.add(details.exception);
    addTearDown(() => FlutterError.onError = onError);

    final controller = _controller(createSession: () async => throw StateError('no agent chosen'));
    await waitUntil(() => controller.connection.value is SessionConnectionFailed);

    expect(reported.single, isA<StateError>());
  });

  test('Retry opens a session whose socket could not open again', () async {
    final (:router, :agents) = await _startRouter();
    router.refuseSockets = true;
    final controller = _controller(
      createSession: () => agents.sessions.attach('existing-42', start: false),
    );
    await waitUntil(() => controller.connection.value is SessionConnectionFailed);
    router.refuseSockets = false;

    await controller.retry();
    await waitUntil(() => controller.session?.isConnected.value ?? false);

    expect(controller.connection.value, const SessionConnectionReady());
  });

  test(
    'Retry of a session whose socket could not open does not call createSession again',
    () async {
      final (:router, :agents) = await _startRouter();
      router.refuseSockets = true;
      var made = 0;
      final controller = _controller(
        createSession: () {
          made += 1;
          return agents.sessions.attach('existing-42', start: false);
        },
      );
      await waitUntil(() => controller.connection.value is SessionConnectionFailed);
      router.refuseSockets = false;

      await controller.retry();
      await waitUntil(() => controller.session?.isConnected.value ?? false);

      expect(made, 1);
    },
  );

  test('a session from createSession whose conversation could not open stays in hand', () async {
    final (:router, :agents) = await _startRouter();
    router.conversationId = 'messaging:agent-s1';
    final controller = _controller(createSession: agents.chat);

    await waitUntil(() => controller.connection.value is SessionConnectionFailed);

    expect(controller.session?.id, 's1');
  });

  test('a session from createSession whose conversation could not open is not deleted', () async {
    final (:router, :agents) = await _startRouter();
    router.conversationId = 'messaging:agent-s1';
    final controller = _controller(createSession: agents.chat);

    await waitUntil(() => controller.connection.value is SessionConnectionFailed);

    expect(router.deletedIds, isEmpty);
  });

  test('a question asked while the session cannot open stays pending', () async {
    final (:router, :agents) = await _startRouter();
    router.failGet = true;
    final controller = _controller(
      startsImmediately: false,
      createSession: () => agents.sessions.attach('existing-42', start: false),
    );

    await controller.createResponse('Where is my order?');

    expect(controller.pendingMessage.value?.text, 'Where is my order?');
  });

  test('a question asked while the session cannot open shows the failure to open', () async {
    final (:router, :agents) = await _startRouter();
    router.failGet = true;
    final controller = _controller(
      startsImmediately: false,
      createSession: () => agents.sessions.attach('existing-42', start: false),
    );

    await controller.createResponse('Where is my order?');

    expect(controller.connection.value, isA<SessionConnectionFailed>());
  });

  test('Retry sends a question that waited through a failure to open once', () async {
    final (:router, :agents) = await _startRouter();
    router.failGet = true;
    final controller = _controller(
      startsImmediately: false,
      createSession: () => agents.sessions.attach('existing-42', start: false),
    );
    await controller.createResponse('Where is my order?');
    router.failGet = false;

    await controller.retry();

    expect([for (final asked in router.asked) asked['text']], ['Where is my order?']);
  });

  // Changes in S3: Dismiss leaves a failure to open alone.
  test('Dismiss of a failure to open shows Idle', () async {
    final (:router, :agents) = await _startRouter();
    router.failGet = true;
    final controller = _controller(
      createSession: () => agents.sessions.attach('existing-42', start: false),
    );
    await waitUntil(() => controller.connection.value is SessionConnectionFailed);

    controller.clearError();

    expect(controller.connection.value, const SessionConnectionIdle());
  });

  // Changes in S3: Dismiss leaves a failure to open alone.
  test('the question after a dismissed failure to open opens the session again', () async {
    final (:router, :agents) = await _startRouter();
    router.failGet = true;
    final controller = _controller(
      createSession: () => agents.sessions.attach('existing-42', start: false),
    );
    await waitUntil(() => controller.connection.value is SessionConnectionFailed);
    controller.clearError();
    router.failGet = false;

    await controller.createResponse('Hello Juno');

    expect(controller.connection.value, const SessionConnectionReady());
  });

  // Changes in S3: Dismiss leaves a failure to open alone.
  test('the question after a dismissed failure to open calls createSession again', () async {
    final (:router, :agents) = await _startRouter();
    router.failGet = true;
    var made = 0;
    final controller = _controller(
      createSession: () {
        made += 1;
        return agents.sessions.attach('existing-42', start: false);
      },
    );
    await waitUntil(() => controller.connection.value is SessionConnectionFailed);
    controller.clearError();
    router.failGet = false;

    await controller.createResponse('Hello Juno');

    expect(made, 2);
  });

  test('a socket that stopped for good leaves the connection Ready', () async {
    final (:router, :agents) = await _startRouter();
    final controller = _controller(createSession: agents.chat);
    await _stopSocket(router, controller);

    expect(controller.connection.value, const SessionConnectionReady());
  });

  test('a session whose socket stopped for good stays in hand', () async {
    final (:router, :agents) = await _startRouter();
    final controller = _controller(createSession: agents.chat);
    final stopped = await _stopSocket(router, controller);

    expect(controller.session, same(stopped));
  });

  test('Retry calls createSession again for a session whose socket stopped for good', () async {
    final (:router, :agents) = await _startRouter();
    var made = 0;
    final controller = _controller(
      createSession: () {
        made += 1;
        return agents.chat();
      },
    );
    await _stopSocket(router, controller);

    await controller.retry();

    expect(made, 2);
  });

  test(
    'Retry of a session whose socket stopped for good follows a session that has not stopped',
    () async {
      final (:router, :agents) = await _startRouter();
      final controller = _controller(createSession: agents.chat);
      await _stopSocket(router, controller);

      await controller.retry();

      expect(controller.session?.failure.value, isNull);
    },
  );

  test('Retry of a session whose socket stopped for good leaves the connection Ready', () async {
    final (:router, :agents) = await _startRouter();
    final controller = _controller(createSession: agents.chat);
    await _stopSocket(router, controller);

    await controller.retry();

    expect(controller.connection.value, const SessionConnectionReady());
  });

  test('Retry of a stopped session that starts a new conversation drops the wait', () async {
    final (:router, :agents) = await _startRouter();
    final controller = _controller(createSession: agents.chat);
    await controller.open();
    await controller.createResponse('Where is my order?');
    await _stopSocket(router, controller);

    await controller.retry();

    expect(controller.status.value, const ThinkingStatusIdle());
  });

  test('Retry of a stopped session that carries on its conversation follows the same id', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _questionWaitingInStoppedSession(router, agents);

    await controller.retry();

    expect(controller.session?.id, 's1');
  });

  test(
    'Retry of a stopped session that carries on its conversation keeps the question waiting',
    () async {
      final (:router, :agents) = await _startRouter();
      final controller = await _questionWaitingInStoppedSession(router, agents);

      await controller.retry();

      expect(controller.status.value, const ThinkingStatusThinking());
    },
  );

  // Changes in S3: Retry no longer reads a stopped session from an Idle connection.
  test('Retry opens a stopped session again after a failed Retry was dismissed', () async {
    final (:router, :agents) = await _startRouter();
    final controller = _controller(createSession: agents.chat);
    await _stopSocket(router, controller);
    router.refuseSockets = true;
    await controller.retry();
    controller.clearError();
    router.refuseSockets = false;

    await controller.retry();

    expect(
      (controller.connection.value, controller.session?.failure.value),
      (const SessionConnectionReady(), null),
    );
  });

  test('Retry called while one runs finishes only once the first has', () async {
    final (:router, :agents) = await _startRouter();
    final controller = _controller(createSession: agents.chat);
    await _stopSocket(router, controller);
    final gate = router.socketGate = Completer<void>();
    final first = controller.retry();
    var secondDone = false;
    final second = controller.retry().then((_) => secondDone = true);
    await pumpEventQueue();
    expect(secondDone, isFalse);

    gate.complete();
    await Future.wait([first, second]);

    expect(secondDone, isTrue);
  });

  test('Retry called while one runs does not open the session again', () async {
    final (:router, :agents) = await _startRouter();
    var made = 0;
    final controller = _controller(
      createSession: () {
        made += 1;
        return agents.chat();
      },
    );
    await _stopSocket(router, controller);
    final gate = router.socketGate = Completer<void>();
    final first = controller.retry();
    final second = controller.retry();

    gate.complete();
    await Future.wait([first, second]);

    expect(made, 2);
  });

  test('fromSession fails to open a session that has stopped', () async {
    final (:router, :agents) = await _startRouter();
    final session = await agents.chat();
    await session.close();
    final controller = AgentSessionController.fromSession(session);
    addTearDown(controller.dispose);

    await expectLater(controller.open(), throwsA(isA<ConfigurationException>()));
  });

  test(
    "Retry opens a fromSession controller's stopped session again, which stays stopped",
    () async {
      final (:router, :agents) = await _startRouter();
      final session = await agents.chat();
      final controller = AgentSessionController.fromSession(session);
      addTearDown(() async {
        await controller.close();
        controller.dispose();
      });
      await _stopSocket(router, controller);

      await controller.retry();

      expect(controller.session, same(session));
      expect(router.createdBodies, hasLength(1));
    },
  );

  // Changes in S2: the unnamed constructor is removed.
  test(
    'the unnamed constructor closes and deletes a session whose conversation could not open',
    () async {
      final (:router, :agents) = await _startRouter();
      router.conversationId = 'messaging:agent-s1';
      // ignore: deprecated_member_use_from_same_package, the deprecated constructor is what this pins.
      final controller = AgentSessionController(agents: agents);
      addTearDown(controller.dispose);

      await waitUntil(() => router.deletedIds.isNotEmpty);

      expect(router.deletedIds, ['s1']);
    },
  );

  // Changes in S2: the unnamed constructor is removed.
  test('the unnamed constructor makes a new session on Retry after one could not open', () async {
    final (:router, :agents) = await _startRouter();
    router.conversationId = 'messaging:agent-s1';
    // ignore: deprecated_member_use_from_same_package, the deprecated constructor is what this pins.
    final controller = AgentSessionController(agents: agents);
    addTearDown(() async {
      await controller.close();
      controller.dispose();
    });
    await waitUntil(() => controller.connection.value is SessionConnectionFailed);
    router.conversationId = '';

    await controller.retry();

    expect(controller.session?.id, 's2');
  });

  // Changes in S2: the unnamed constructor is removed.
  test('the unnamed constructor calls onSessionStarted once its session opens', () async {
    final (:router, :agents) = await _startRouter();
    final started = <String>[];
    // ignore: deprecated_member_use_from_same_package, the deprecated constructor is what this pins.
    final controller = AgentSessionController(agents: agents, onSessionStarted: started.add);
    addTearDown(() async {
      await controller.close();
      controller.dispose();
    });

    await controller.open();

    expect(started, ['s1']);
  });

  // Changes in S2: the unnamed constructor is removed.
  test(
    'the unnamed constructor calls onSessionStarted for a lazy session once it is asked in',
    () async {
      final (:router, :agents) = await _startRouter();
      final started = <String>[];
      // ignore: deprecated_member_use_from_same_package, the deprecated constructor is what this pins.
      final controller = AgentSessionController(
        agents: agents,
        lazy: true,
        onSessionStarted: started.add,
      );
      addTearDown(() async {
        await controller.close();
        controller.dispose();
      });
      await controller.open();
      expect(started, isEmpty);

      await controller.createResponse('Hello Juno');

      expect(started, ['s1']);
    },
  );

  // Changes in S2: the unnamed constructor is removed.
  test('the unnamed constructor carries on a stopped session with the same id on Retry', () async {
    final (:router, :agents) = await _startRouter();
    // ignore: deprecated_member_use_from_same_package, the deprecated constructor is what this pins.
    final controller = AgentSessionController(agents: agents);
    addTearDown(() async {
      await controller.close();
      controller.dispose();
    });
    final stopped = await _stopSocket(router, controller);

    await controller.retry();

    expect(controller.session?.id, stopped.id);
  });

  // Changes in S2: the unnamed constructor is removed.
  test('the unnamed constructor makes no new session on Retry of a stopped one', () async {
    final (:router, :agents) = await _startRouter();
    // ignore: deprecated_member_use_from_same_package, the deprecated constructor is what this pins.
    final controller = AgentSessionController(agents: agents);
    addTearDown(() async {
      await controller.close();
      controller.dispose();
    });
    await _stopSocket(router, controller);

    await controller.retry();

    expect(router.createdBodies, hasLength(1));
  });

  test('Retry into a new conversation stops the session it replaces', () async {
    final (:router, :agents) = await _startRouter();
    final controller = _controller(createSession: agents.chat);
    await _stopSocket(router, controller);

    await controller.retry();
    await waitUntil(() => router.arrived.contains('POST /v1/agents/sessions/s1/stop'));

    expect(router.arrived.where((r) => r == 'POST /v1/agents/sessions/s1/stop'), hasLength(1));
  });

  test('Retry into a new conversation does not delete the session it replaces', () async {
    final (:router, :agents) = await _startRouter();
    final controller = _controller(createSession: agents.chat);
    await _stopSocket(router, controller);

    await controller.retry();

    expect(router.deletedIds, isEmpty);
  });

  test('Retry into a new conversation drops the agent failing to answer in the old one', () async {
    final (:router, :agents) = await _startRouter();
    final controller = _controller(createSession: agents.chat);
    await controller.open();
    router.latestSocket.sendRaw('{"type":"error","context":"llm","error":"too many requests"}');
    await waitUntil(() => controller.status.value is ThinkingStatusError);
    await _stopSocket(router, controller);

    await controller.retry();

    expect(controller.status.value, const ThinkingStatusIdle());
  });

  test('Retry of a stopped socket sends a question that failed to send once', () async {
    final (:router, :agents) = await _startRouter();
    final (:controller, chat: _) = await _questionFailedThenSocketStopped(router, agents);

    await controller.retry();

    expect([for (final asked in router.asked) asked['text']], ['Where is my order?']);
  });

  test(
    'Retry of a stopped socket clears a question that failed to send once it is echoed',
    () async {
      final (:router, :agents) = await _startRouter();
      final (:controller, :chat) = await _questionFailedThenSocketStopped(router, agents);
      await controller.retry();

      chat.receive('q1', 'Where is my order?', userId: 'ada');
      await waitUntil(() => controller.messages.value.isNotEmpty);

      expect(controller.pendingMessage.value, isNull);
    },
  );

  test('a failure to open for want of a network shows as offline', () async {
    final (:router, :agents) = await _startRouter();
    await router.close();
    final controller = _controller(createSession: agents.chat);

    await waitUntil(() => controller.connection.value is SessionConnectionFailed);

    expect(
      controller.connection.value,
      isA<SessionConnectionFailed>().having((f) => f.isOffline, 'isOffline', isTrue),
    );
  });

  test('a failure to open for want of a network sets isOffline', () async {
    final (:router, :agents) = await _startRouter();
    await router.close();
    final controller = _controller(createSession: agents.chat);

    await waitUntil(() => controller.connection.value is SessionConnectionFailed);

    expect(controller.isOffline.value, isTrue);
  });

  test('a socket that stopped for good is not reconnecting', () async {
    final (:router, :agents) = await _startRouter();
    final controller = _controller(createSession: agents.chat);

    await _stopSocket(router, controller);

    expect(controller.isReconnecting.value, isFalse);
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

// A frame over the socket's limit stops following the session for good.
Future<AgentSession> _stopSocket(FakeTestRouter router, AgentSessionController controller) async {
  await controller.open();
  await waitUntil(() => controller.session?.isConnected.value ?? false);
  final session = controller.session!;
  router.latestSocket.send({'type': 'response_delta', 'turn_id': 't1', 'text': 'a' * (17 << 20)});
  await waitUntil(() => session.failure.value != null);
  return session;
}

// A question waits for its reply in a session whose socket then stopped for good; the next session
// carries on the same conversation.
Future<AgentSessionController> _questionWaitingInStoppedSession(
  FakeTestRouter router,
  StreamAgents agents,
) async {
  var made = 0;
  final controller = _controller(
    createSession: () => ++made == 1 ? agents.chat() : agents.sessions.attach('s1', start: false),
  );
  await controller.open();
  await controller.createResponse('Where is my order?');
  await _stopSocket(router, controller);
  return controller;
}

// A question the router refused in a kept conversation, whose socket then stopped for good.
Future<({AgentSessionController controller, FakeChat chat})> _questionFailedThenSocketStopped(
  FakeTestRouter router,
  StreamAgents agents,
) async {
  router
    ..conversationId = 'messaging:agent-s1'
    ..failResponses = 500;
  final chat = await FakeChat.use(agents, router.url, cid: 'messaging:agent-s1');
  addTearDown(chat.dispose);
  final controller = _controller(createSession: agents.chat);
  await controller.open();
  await controller.createResponse('Where is my order?');
  await _stopSocket(router, controller);
  router.failResponses = null;
  return (controller: controller, chat: chat);
}
