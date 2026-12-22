// Temporary: pins AgentSessionController's behaviour for its refactor, and is deleted at its end.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';

import '../../support/fake_router.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('close ends a session made by create', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(
      AgentSessionController.create(createSession: agents.chat),
    );

    await controller.close();

    expect(_closeCommands(router), hasLength(1));
  });

  test('close does not delete a session made by create', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(
      AgentSessionController.create(createSession: agents.chat),
    );

    await controller.close();

    expect(router.deletedIds, isEmpty);
  });

  test('close detaches a session made by create with closeOnDispose false', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(
      AgentSessionController.create(createSession: agents.chat, closeOnDispose: false),
    );

    await controller.close();

    expect(_closeCommands(router), isEmpty);
  });

  test('dispose without close detaches a session with closeOnDispose false', () async {
    final (:router, :agents) = await _startRouter();
    final controller = AgentSessionController.create(
      createSession: agents.chat,
      closeOnDispose: false,
    );
    await controller.open();

    controller.dispose();
    await pumpEventQueue();

    expect((_closeCommands(router).length, router.deletedIds.length), (0, 0));
  });

  test('dispose without close ends a session made by create', () async {
    final (:router, :agents) = await _startRouter();
    final controller = AgentSessionController.create(createSession: agents.chat);
    await controller.open();

    controller.dispose();
    await waitUntil(() => _closeCommands(router).isNotEmpty);

    expect(_closeCommands(router), hasLength(1));
  });

  test('close detaches a session given to fromSession', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(
      AgentSessionController.fromSession(await agents.chat()),
    );

    await controller.close();

    expect(_closeCommands(router), isEmpty);
  });

  test('close ends a session given to fromSession with closeOnDispose true', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(
      AgentSessionController.fromSession(await agents.chat(), closeOnDispose: true),
    );

    await controller.close();

    expect(_closeCommands(router), hasLength(1));
  });

  test('close lets go of the session', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(
      AgentSessionController.create(createSession: agents.chat),
    );

    await controller.close();

    expect(controller.session, isNull);
  });

  test('close leaves no question pending and the status Idle', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(
      AgentSessionController.create(createSession: agents.chat),
    );
    await controller.createResponse('Where is my order?');

    await controller.close();

    expect(
      (controller.pendingMessage.value, controller.status.value),
      (null, const ThinkingStatusIdle()),
    );
  });

  test('a question asked after close is not sent', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(
      AgentSessionController.create(createSession: agents.chat),
    );
    await controller.close();

    await controller.createResponse('Where is my order?');

    expect(router.asked, isEmpty);
  });

  test('open after close throws', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(
      AgentSessionController.create(createSession: agents.chat),
    );
    await controller.close();

    expect(controller.open, throwsA(isA<AIConversationCancelledException>()));
  });

  test('closing while createSession runs ends the session it makes', () async {
    final (:router, :agents) = await _startRouter();
    final gate = Completer<void>();
    final controller = AgentSessionController.create(
      createSession: () async {
        await gate.future;
        return agents.chat();
      },
    );
    addTearDown(controller.dispose);

    final closing = controller.close();
    gate.complete();
    await closing;

    expect((_closeCommands(router).length, router.deletedIds.length), (1, 0));
  });

  // Changes in S2: the unnamed constructor and its delete-unused are removed.
  test('the unnamed constructor deletes an unused lazy session on close', () async {
    final (:router, :agents) = await _startRouter();
    // ignore: deprecated_member_use_from_same_package, the deprecated constructor is what this pins.
    final controller = await _openController(AgentSessionController(agents: agents, lazy: true));

    await controller.close();

    expect(router.deletedIds, ['s1']);
  });

  // Changes in S2: the unnamed constructor and its delete-unused are removed.
  test(
    'the unnamed constructor deletes an unused lazy session also with closeOnDispose false',
    () async {
      final (:router, :agents) = await _startRouter();
      final controller = await _openController(
        // ignore: deprecated_member_use_from_same_package, the deprecated constructor is what this pins.
        AgentSessionController(agents: agents, lazy: true, closeOnDispose: false),
      );

      await controller.close();

      expect(router.deletedIds, ['s1']);
    },
  );

  // Changes in S2: the unnamed constructor and its delete-unused are removed.
  test('the unnamed constructor keeps a lazy session once a question was asked in it', () async {
    final (:router, :agents) = await _startRouter();
    // ignore: deprecated_member_use_from_same_package, the deprecated constructor is what this pins.
    final controller = await _openController(AgentSessionController(agents: agents, lazy: true));
    await controller.createResponse('Hello Juno');

    await controller.close();

    expect(router.deletedIds, isEmpty);
  });

  // Changes in S2: the unnamed constructor is removed.
  test('the unnamed constructor pre-opens a lazy session while the person writes', () async {
    final (:router, :agents) = await _startRouter();
    // ignore: deprecated_member_use_from_same_package, the deprecated constructor is what this pins.
    final controller = AgentSessionController(agents: agents, lazy: true);
    addTearDown(() async {
      await controller.close();
      controller.dispose();
    });

    controller.composer.textEditingController.text = 'Draft message';
    await waitUntil(() => controller.session != null);

    expect(router.createdBodies, hasLength(1));
  });

  // Changes in S2: the unnamed constructor is removed.
  test(
    'the unnamed constructor attaches to a sessionId and detaches it on close with closeOnDispose false',
    () async {
      final (:router, :agents) = await _startRouter();
      final controller = await _openController(
        // ignore: deprecated_member_use_from_same_package, the deprecated constructor is what this pins.
        AgentSessionController(agents: agents, sessionId: 'persistent-1', closeOnDispose: false),
      );

      await controller.close();

      expect((router.createdBodies.length, _closeCommands(router).length), (0, 0));
    },
  );
}

Iterable<Object?> _closeCommands(FakeTestRouter router) =>
    router.commands.where((c) => c['type'] == 'close');

Future<({FakeTestRouter router, StreamAgents agents})> _startRouter() async {
  final router = await FakeTestRouter.start();
  addTearDown(router.close);
  final agents = StreamAgents(url: router.url, customerId: 'acme')
    ..setUser(const StreamUser(id: 'ada'), token: () async => 'token');
  addTearDown(agents.close);
  return (router: router, agents: agents);
}

Future<AgentSessionController> _openController(AgentSessionController controller) async {
  addTearDown(controller.dispose);
  await controller.open();
  return controller;
}
