import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/state/state.dart';

import '../support/live_engine.dart';
import '../support/session_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('fromSession has the session it is given at once', () async {
    final (router: _, :agents) = await startRouter();
    final session = await agents.chat();

    final controller = closedAtTheEnd(AgentSessionController.fromSession(session));

    expect(controller.session, same(session));
  });

  test('fromSession asks the session it is given', () async {
    final (:router, :agents) = await startRouter();
    final controller = closedAtTheEnd(AgentSessionController.fromSession(await agents.chat()));

    await controller.createResponse('Where is my order?');

    expect(questionsOf(router), ['Where is my order?']);
    expect(router.createdBodies, hasLength(1));
  });

  test('fromSession fails to open a session that has stopped', () async {
    final (router: _, :agents) = await startRouter();
    final session = await agents.chat();
    await session.close();
    final controller = closedAtTheEnd(AgentSessionController.fromSession(session));

    await expectLater(controller.open(), throwsA(isA<ConfigurationException>()));

    expect(controller.connection.value, isA<SessionConnectionFailed>());
  });

  test('Retry of a stopped session given to fromSession leaves it stopped', () async {
    final (:router, :agents) = await startRouter();
    final session = await agents.chat();
    final controller = closedAtTheEnd(AgentSessionController.fromSession(session));
    await controller.open();
    await stopSocketOf(controller, router);

    await controller.retry();

    expect(controller.session, same(session));
    expect(controller.connection.value, isA<SessionConnectionFailed>());
  });

  test('closing detaches the session given to fromSession', () async {
    final (:router, :agents) = await startRouter();
    final controller = closedAtTheEnd(AgentSessionController.fromSession(await agents.chat()));
    await controller.open();

    await controller.close();

    expect(controller.session, isNull);
    expect(commandsOf(router, 'close'), isEmpty);
  });

  test('closing ends the session given to fromSession with closeOnDispose true', () async {
    final (:router, :agents) = await startRouter();
    final controller = closedAtTheEnd(
      AgentSessionController.fromSession(await agents.chat(), closeOnDispose: true),
    );
    await controller.open();

    await controller.close();

    expect(commandsOf(router, 'close'), hasLength(1));
  });
}
