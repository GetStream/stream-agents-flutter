// Temporary: pins AgentSessionController's behaviour for its refactor, and is deleted at its end.
// ignore_for_file: deprecated_member_use_from_same_package, the deprecated members are what this pins.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/state/state.dart';

import '../../support/fake_router.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('a frame that changes nothing shown notifies no listener', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);
    var notified = 0;
    controller.addListener(() => notified += 1);

    router.latestSocket.sendRaw('{"type":"error","context":"stt","error":"provider 500"}');
    await _heard(controller, AgentEventKind.error);

    expect(notified, 0);
  });

  test('the open shows Ready in one update', () async {
    final (:router, :agents) = await _startRouter();
    final controller = _controller(agents);
    var readyUpdates = 0;
    controller.addListener(() {
      if (controller.connection.value is SessionConnectionReady) {
        readyUpdates += 1;
      }
    });

    await controller.open();

    expect(readyUpdates, 1);
  });

  test('the update that shows Ready already has the session', () async {
    final (:router, :agents) = await _startRouter();
    final controller = _controller(agents);
    final sessions = <AgentSession?>[];
    controller.addListener(() {
      if (controller.connection.value is SessionConnectionReady) {
        sessions.add(controller.session);
      }
    });

    final session = await controller.open();

    expect(sessions.first, same(session));
  });

  test('the update that shows Ready already has the session id', () async {
    final (:router, :agents) = await _startRouter();
    final controller = _controller(agents);
    final ids = <String?>[];
    controller.addListener(() {
      if (controller.connection.value is SessionConnectionReady) {
        ids.add(controller.activeSessionId.value);
      }
    });

    await controller.open();

    expect(ids.first, 's1');
  });

  test('what listens to connection reads the socket as connected once it is Ready', () async {
    final (:router, :agents) = await _startRouter();
    final controller = _controller(agents);
    final connected = <bool>[];
    controller.connection.addListener(() {
      if (controller.connection.value is SessionConnectionReady) {
        connected.add(controller.isConnected.value);
      }
    });

    await controller.open();

    expect(connected, [true]);
  });

  test('what listens to connection reads the status a question set before it opened', () async {
    final (:router, :agents) = await _startRouter();
    router.socketGate = Completer<void>();
    final controller = _controller(agents);
    final statuses = <ThinkingStatus>[];
    controller.connection.addListener(() {
      if (controller.connection.value is SessionConnectionReady) {
        statuses.add(controller.status.value);
      }
    });
    final asking = controller.createResponse('Where is my order?');

    router.socketGate!.complete();
    await asking;

    expect(statuses, [const ThinkingStatusThinking()]);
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

// Completes once the session has heard a frame of [kind] and the controller has had its turn.
Future<void> _heard(AgentSessionController controller, AgentEventKind kind) async {
  final heard = Completer<void>();
  final subscription = controller.session!.on(kind, (_) {
    if (!heard.isCompleted) heard.complete();
  });
  await heard.future;
  await subscription.cancel();
  await pumpEventQueue();
}
