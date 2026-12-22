// Temporary: pins AgentSessionController's behaviour for its refactor, and is deleted at its end.
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/state/state.dart';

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

  test('create with startsImmediately false stays Idle and makes no session', () async {
    final (:router, :agents) = await _startRouter();
    var made = 0;

    final controller = _controller(
      startsImmediately: false,
      createSession: () {
        made += 1;
        return agents.chat();
      },
    );
    await pumpEventQueue();

    expect((controller.connection.value, made), (const SessionConnectionIdle(), 0));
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

    expect((controller.connection.value, router.asked.length), (const SessionConnectionReady(), 1));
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

  test('Retry after a failure to open calls createSession again and opens', () async {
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

    expect((controller.connection.value, made), (const SessionConnectionReady(), 2));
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

  test('Retry opens a session whose socket could not open again, as it is', () async {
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

    expect((controller.connection.value, made), (const SessionConnectionReady(), 1));
  });

  test('a session from createSession whose conversation could not open stays in hand', () async {
    final (:router, :agents) = await _startRouter();
    router.conversationId = 'messaging:agent-s1';
    final controller = _controller(createSession: agents.chat);

    await waitUntil(() => controller.connection.value is SessionConnectionFailed);

    expect(controller.session?.id, 's1');
    expect(router.deletedIds, isEmpty);
  });

  test('a question asked while the session cannot open waits with the failure', () async {
    final (:router, :agents) = await _startRouter();
    router.failGet = true;
    final controller = _controller(
      startsImmediately: false,
      createSession: () => agents.sessions.attach('existing-42', start: false),
    );

    await controller.createResponse('Where is my order?');

    expect(controller.pendingMessage.value?.text, 'Where is my order?');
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

    expect((controller.connection.value, made), (const SessionConnectionReady(), 2));
  });

  test('a socket that stopped for good leaves the connection Ready', () async {
    final (:router, :agents) = await _startRouter();
    final controller = _controller(createSession: agents.chat);
    final stopped = await _stopSocket(router, controller);

    expect(controller.connection.value, const SessionConnectionReady());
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

    expect(
      (made, controller.session?.failure.value, controller.connection.value),
      (2, null, const SessionConnectionReady()),
    );
  });

  test(
    'Retry of a stopped session that carries on its conversation keeps the question waiting',
    () async {
      final (:router, :agents) = await _startRouter();
      var made = 0;
      final controller = _controller(
        createSession: () =>
            ++made == 1 ? agents.chat() : agents.sessions.attach('s1', start: false),
      );
      await controller.open();
      await controller.createResponse('Where is my order?');
      await _stopSocket(router, controller);

      await controller.retry();

      expect(
        (controller.session?.id, controller.status.value),
        ('s1', const ThinkingStatusThinking()),
      );
    },
  );

  test('Retry of a stopped session that starts a new conversation drops the wait', () async {
    final (:router, :agents) = await _startRouter();
    final controller = _controller(createSession: agents.chat);
    await controller.open();
    await controller.createResponse('Where is my order?');
    await _stopSocket(router, controller);

    await controller.retry();

    expect((controller.session?.id, controller.status.value), ('s2', const ThinkingStatusIdle()));
  });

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

  test('Retry called while one runs waits for it', () async {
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
    await waitUntil(() => made == 2);
    var secondDone = false;
    unawaited(controller.retry().then((_) => secondDone = true));
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(secondDone, isFalse);
    gate.complete();
    await first;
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

    expect((controller.session?.id, router.createdBodies.length), (stopped.id, 1));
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
