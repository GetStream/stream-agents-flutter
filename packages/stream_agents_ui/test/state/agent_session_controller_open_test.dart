import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/state/state.dart';

import '../support/fake_router.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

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

  test('Retry after a failure to open opens the session in hand again', () async {
    final (:router, :agents) = await _startRouter();
    router.refuseSockets = true;
    final controller = _controller(createSession: () => agents.sessions.attach('s9', start: false));
    await waitUntil(() => controller.connection.value is SessionConnectionFailed);
    final failed = controller.session;
    router.refuseSockets = false;

    await controller.retry();

    expect(controller.session, same(failed));
  });

  test('Retry after a failure to open makes no new session', () async {
    final (:router, :agents) = await _startRouter();
    router.refuseSockets = true;
    var made = 0;
    final controller = _controller(
      createSession: () {
        made += 1;
        return agents.sessions.attach('s9', start: false);
      },
    );
    await waitUntil(() => controller.connection.value is SessionConnectionFailed);
    router.refuseSockets = false;

    await controller.retry();

    expect(made, 1);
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
